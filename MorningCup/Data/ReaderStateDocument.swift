import Foundation

/// Okurun hesabında saklanan durumu: tercihler, kayıtlar, geri bildirimler, okuma ilerlemesi,
/// günün sayı kayıtları, okunanlar, ücretsiz hak kullanımı ve okuma sinyalleri.
/// Sunucuda `reader_state.state` olarak tek bir belge halinde durur.
///
/// Birleştirme kuralları (`merged(with:)`):
/// - Tercihler, kayıtlar ve geri bildirimler: en son değiştirilen taraf kazanır (silmeler de korunur).
/// - Okunanlar, ücretsiz hak açılışları ve okuma sinyalleri: birleşim; hiçbir şey kaybolmaz,
///   böylece başka cihaza geçmek ücretsiz hakları geri getirmez.
/// - Okuma ilerlemesi: sayı başına en ileri sayfa, en erken başlangıç ve bitiş.
/// - Mini seriler: süren seri en son değişen tarafınki; her seride en ileri bölüm.
/// - Günün sayı kaydı: ilk oluşturulan kalır; aynı gün iki cihazda aynı sayı okunur.
struct ReaderStateDocument: Codable, Equatable {
    struct Preferences: Codable, Equatable {
        var interests: [String]
        /// Seçilen amaçların ilki; yalnızca tek amaç bilen eski sürümler için yazılır.
        var motivation: String?
        var newsAppetite: String
        var surprise: String
        var hasCompletedOnboarding: Bool
        var updatedAt: Date
        /// Okurun seçtiği okuma dili; bu alan eklenmeden önce eşitlenen belgelerde yoktur.
        var contentLanguage: String? = nil
        /// Bütün okuma amaçları; bu alan eklenmeden önce eşitlenen belgelerde yoktur (`motivation` okunur).
        var motivations: [String]? = nil
        /// "Diğer" ile yazılan kendi ilgi alanları; bu alan eklenmeden önce eşitlenen belgelerde yoktur.
        var customInterests: [String]? = nil
    }

    /// Bir bütün olarak değişen, en yenisi kazanan koleksiyon.
    struct Stamped<Value: Codable & Equatable>: Codable, Equatable {
        var value: Value
        var updatedAt: Date
    }

    var preferences: Preferences?
    var saved: Stamped<[SavedItem]>?
    var feedback: Stamped<[String: FeedbackStore.Entry]>?
    /// Vurgulanan cümleler ve notlar; bu alan eklenmeden önce eşitlenen belgelerde yoktur.
    var highlights: Stamped<[Highlight]>?
    /// Mini seri ilerlemesi; bu alan eklenmeden önce eşitlenen belgelerde yoktur.
    var series: Stamped<SeriesState>?
    var progress: [String: IssueProgress] = [:]
    var issues: [String: IssueRecord] = [:]
    var readStoryIDs: [String] = []
    var unlocks: [String: IssueAccessStore.Unlock] = [:]
    var signals: [InterestSignal] = []

    func merged(with other: ReaderStateDocument) -> ReaderStateDocument {
        var result = ReaderStateDocument()
        result.preferences = Self.newer(preferences, other.preferences) { $0.updatedAt }
        result.saved = Self.newer(saved, other.saved) { $0.updatedAt }
        result.feedback = Self.newer(feedback, other.feedback) { $0.updatedAt }
        result.highlights = Self.newer(highlights, other.highlights) { $0.updatedAt }
        result.series = Self.mergedSeries(series, other.series)

        result.progress = progress.merging(other.progress) { mine, theirs in
            var merged = mine
            merged.currentPageIndex = max(mine.currentPageIndex, theirs.currentPageIndex)
            merged.startedAt = Self.earliest(mine.startedAt, theirs.startedAt)
            merged.completedAt = Self.earliest(mine.completedAt, theirs.completedAt)
            merged.learnedSomethingNew = mine.learnedSomethingNew ?? theirs.learnedSomethingNew
            merged.questionAnswerIndex = mine.questionAnswerIndex ?? theirs.questionAnswerIndex
            merged.quizCorrectCount = mine.quizCorrectCount ?? theirs.quizCorrectCount
            return merged
        }
        result.issues = issues.merging(other.issues) { mine, theirs in
            mine.composedAt <= theirs.composedAt ? mine : theirs
        }
        result.readStoryIDs = Array(Set(readStoryIDs).union(other.readStoryIDs)).sorted()
        // Aynı sayı bir cihazda ücretsiz hakla açıldıysa hak harcanmış sayılır.
        result.unlocks = unlocks.merging(other.unlocks) { mine, theirs in
            mine.usedFreeCredit ? mine : theirs
        }
        result.signals = Self.union(signals, other.signals)
        return result
    }

    private static func newer<T>(_ lhs: T?, _ rhs: T?, date: (T) -> Date) -> T? {
        guard let lhs else { return rhs }
        guard let rhs else { return lhs }
        return date(rhs) > date(lhs) ? rhs : lhs
    }

    /// Süren seri en son değişen tarafınkidir; her serideki ilerleme en ileri olan kalır.
    private static func mergedSeries(_ lhs: Stamped<SeriesState>?, _ rhs: Stamped<SeriesState>?) -> Stamped<SeriesState>? {
        guard let lhs else { return rhs }
        guard let rhs else { return lhs }
        let (newer, older) = rhs.updatedAt > lhs.updatedAt ? (rhs, lhs) : (lhs, rhs)
        return Stamped(value: SeriesState.merged(newer: newer.value, older: older.value), updatedAt: newer.updatedAt)
    }

    private static func earliest(_ lhs: Date?, _ rhs: Date?) -> Date? {
        switch (lhs, rhs) {
        case let (lhs?, rhs?): min(lhs, rhs)
        default: lhs ?? rhs
        }
    }

    private static func union(_ lhs: [InterestSignal], _ rhs: [InterestSignal]) -> [InterestSignal] {
        var seen = Set<String>()
        // Aynı sinyalin iki kopyasından yer bilgisi (`slot`) olan kalır; eski sürümler bu alanı yazmaz.
        let all = (lhs + rhs).sorted { $0.at != $1.at ? $0.at < $1.at : ($0.slot != nil && $1.slot == nil) }.filter { signal in
            seen.insert("\(signal.kind.rawValue)|\(signal.tags.joined(separator: ","))|\(signal.at.timeIntervalSince1970)").inserted
        }
        return Array(all.suffix(InterestSignalStore.retainedSignals))
    }
}
