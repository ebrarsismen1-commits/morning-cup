import Foundation

enum IssueAvailability: Equatable {
    case ready(Issue)
    /// Bugünün sayısı için yeterli onaylı içerik yok. `missing`: boş kalan yerler (ör. "Kültür molası").
    case delayed(missing: [String])

    static let allWithdrawn = "Sayıdaki içerik yayından kaldırıldı"
}

/// Günün sayısını getirir: bugün için kayıt varsa onu güncel havuzla açar, yoksa havuzdan seçip kaydeder.
///
/// Okuma dili: sayı okurun seçtiği dilin havuzundan seçilir (`language`). Okur gün içinde dili
/// değiştirirse bugünün sayısı hemen yeni dilde yeniden hazırlanır; kayıt aynı gün kimliğini ve ilk
/// oluşturulma zamanını korur, böylece ücretsiz hak yeniden harcanmaz ve hesap eşitlemesinde yeni
/// dildeki kayıt kalır. Yeni dilde o gün için tam sayı çıkmıyorsa eski dildeki sayı açık kalır.
///
/// `seriesPlan`: okurun süren mini serisi; sıradaki bölüm "Sana göre" yerine girer (ilk bölümden
/// sonrası yalnızca Premium'da). Günün kaydı saklandığı için seri o gün değişse de sayı değişmez.
///
/// `discoveryAdjustment` ve `highlightedTags`: okurun davranışından gelen değerler (`InterestModel`);
/// seçime yalnızca sayı ilk kez oluşturulurken girer.
///
/// `readerSeed`: okura özgü, cihazda saklanan rastgele değer. Puanları eşit adaylar arasındaki seçimi
/// okura göre çeşitlendirir; aynı cevapları veren iki okur aynı sayıyı görmez.
struct IssueService {
    let poolProvider: any ContentPoolProvider
    let store: DailyIssueStore
    var composer = IssueComposer()

    func todaysIssue(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile = ReaderProfile(),
        language: String = AppLocale.sourceLanguage,
        readerSeed: String = "",
        seriesPlan: SeriesPlan? = nil,
        discoveryAdjustment: Double = 0,
        highlightedTags: Set<String> = []
    ) async throws -> IssueAvailability {
        try await availability(on: date, interests: interests, tagAffinity: tagAffinity, profile: profile, language: language, readerSeed: readerSeed, seriesPlan: seriesPlan, behaviour: Behaviour(discoveryAdjustment: discoveryAdjustment, highlightedTags: highlightedTags), persist: true)
    }

    /// Onboarding'in sonunda gösterilen ilk sayı. Kaydetmez; aynı girdilerle seçim belirlenimci olduğu için
    /// okur Bugün ekranına geçtiğinde aynı sayıyı görür, geri dönüp cevabını değiştirirse sayı da değişir.
    func preview(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile,
        language: String = AppLocale.sourceLanguage,
        readerSeed: String = "",
        seriesPlan: SeriesPlan? = nil,
        discoveryAdjustment: Double = 0,
        highlightedTags: Set<String> = []
    ) async throws -> IssueAvailability {
        try await availability(on: date, interests: interests, tagAffinity: tagAffinity, profile: profile, language: language, readerSeed: readerSeed, seriesPlan: seriesPlan, behaviour: Behaviour(discoveryAdjustment: discoveryAdjustment, highlightedTags: highlightedTags), persist: false)
    }

    /// Geçmiş bir günün sayısını (arşiv) kaydından açar: yazılar o günün havuzundan, kaydın dilinde
    /// gelir. Yeniden seçim yapılmaz. Kayıttaki her şey yayından kaldırıldıysa `nil` döner.
    func pastIssue(for record: IssueRecord) async throws -> Issue? {
        guard let day = IssueDay(key: record.dayKey) else { return nil }
        let pool = try await poolProvider.pool(for: day, language: record.contentLanguage)
        return composer.resolve(record, in: pool, day: day)
    }

    private func availability(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile,
        language: String,
        readerSeed: String,
        seriesPlan: SeriesPlan?,
        behaviour: Behaviour,
        persist: Bool
    ) async throws -> IssueAvailability {
        let day = IssueDay(date)

        if let record = store.record(for: day) {
            // Okur dili değiştirdiyse bugünün sayısı yeni dilde yeniden hazırlanır.
            if record.contentLanguage != language,
               let switched = try await recompose(record, on: day, interests: interests, tagAffinity: tagAffinity, profile: profile, language: language, readerSeed: readerSeed, seriesPlan: seriesPlan, behaviour: behaviour) {
                if persist { store.save(switched.record) }
                return .ready(switched.issue)
            }
            // Kayıttaki her şey yayından kaldırıldıysa gecikme gösterilir.
            let pool = try await poolProvider.pool(for: day, language: record.contentLanguage)
            return composer.resolve(record, in: pool, day: day).map(IssueAvailability.ready) ?? .delayed(missing: [IssueAvailability.allWithdrawn])
        }

        let pool = try await poolProvider.pool(for: day, language: language)
        let context = selectionContext(on: day, interests: interests, tagAffinity: tagAffinity, profile: profile, readerSeed: readerSeed, seriesPlan: seriesPlan, behaviour: behaviour, pool: pool)
        switch composer.compose(from: pool, context: context) {
        case .composed(var record):
            record.language = language
            guard let issue = composer.resolve(record, in: pool, day: day) else { return .delayed(missing: [IssueAvailability.allWithdrawn]) }
            if persist { store.save(record) }
            return .ready(issue)
        case .insufficient(let missing):
            // Kaydedilmez; içerik onaylandığında tekrar denenir.
            return .delayed(missing: missing)
        }
    }

    /// Günün kaydını başka dilde yeniden seçer. Gün anahtarı ve ilk oluşturulma zamanı korunur. Bugünün
    /// eski dildeki yazıları "okundu" sayılmaz; aynı yazıların çevirisi yeniden seçilebilir. Yeni dilde
    /// tam sayı çıkmazsa `nil` döner.
    private func recompose(
        _ record: IssueRecord,
        on day: IssueDay,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile,
        language: String,
        readerSeed: String,
        seriesPlan: SeriesPlan?,
        behaviour: Behaviour
    ) async throws -> (record: IssueRecord, issue: Issue)? {
        let pool = try await poolProvider.pool(for: day, language: language)
        var context = selectionContext(on: day, interests: interests, tagAffinity: tagAffinity, profile: profile, readerSeed: readerSeed, seriesPlan: seriesPlan, behaviour: behaviour, pool: pool)
        context.readStoryIDs.subtract(record.storyIDs)
        guard case .composed(let composed) = composer.compose(from: pool, context: context) else { return nil }
        let switched = IssueRecord(
            dayKey: record.dayKey,
            storyIDs: composed.storyIDs,
            tilID: composed.tilID,
            questionID: composed.questionID,
            composedAt: record.composedAt,
            reasons: composed.reasons,
            language: language,
            tags: composed.tags
        )
        guard let issue = composer.resolve(switched, in: pool, day: day) else { return nil }
        return (switched, issue)
    }

    private func selectionContext(
        on day: IssueDay,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile,
        readerSeed: String,
        seriesPlan: SeriesPlan?,
        behaviour: Behaviour,
        pool: ContentPool
    ) -> SelectionContext {
        SelectionContext(
            day: day,
            interests: interests,
            tagAffinity: tagAffinity,
            readStoryIDs: store.readStoryIDs,
            profile: profile,
            recentTagCounts: recentTagCounts(before: day, in: pool),
            readerSeed: readerSeed,
            seriesEpisodeID: seriesPlan?.episodeID(in: pool),
            seenTags: seenTags(before: day, in: pool),
            discoveryAdjustment: behaviour.discoveryAdjustment,
            highlightedTags: behaviour.highlightedTags
        )
    }

    /// Okurun davranışından türetilen, seçime dışarıdan verilen değerler (`InterestModel`).
    struct Behaviour {
        var discoveryAdjustment = 0.0
        var highlightedTags: Set<String> = []
    }

    /// "Daha önce gösterilmedi" denebilmesi için gereken en az geçmiş sayı; yeni okura her konu yenidir.
    static let noveltyMinimumIssues = 7

    /// Son üç günün sayılarındaki etiketler ve kaç kez geçtikleri.
    private func recentTagCounts(before day: IssueDay, in pool: ContentPool) -> [String: Int] {
        store.records(before: day, days: 3)
            .flatMap { storyTags(in: $0, pool: pool) }
            .reduce(into: [:]) { counts, tags in
                for tag in tags { counts[tag, default: 0] += 1 }
            }
    }

    /// Saklanan bütün geçmiş sayılarda (en çok `DailyIssueStore.retainedDays` gün) gösterilmiş etiketler.
    private func seenTags(before day: IssueDay, in pool: ContentPool) -> Set<String>? {
        let records = store.records(before: day, days: DailyIssueStore.retainedDays)
        guard records.count >= Self.noveltyMinimumIssues else { return nil }
        return Set(records.flatMap { storyTags(in: $0, pool: pool) }.joined())
    }

    /// Kayıttaki yazıların etiketleri: kayıtta saklıysa oradan, eski kayıtlarda günün havuzundan.
    private func storyTags(in record: IssueRecord, pool: ContentPool) -> [[String]] {
        record.storyIDs.compactMap { record.tags?[$0] ?? pool.story(id: $0)?.story.tags }
    }
}
