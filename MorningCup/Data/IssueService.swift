import Foundation

enum IssueAvailability: Equatable {
    case ready(Issue)
    /// Bugünün sayısı için yeterli onaylı içerik yok. `missing`: boş kalan yerler (ör. "Kültür molası").
    case delayed(missing: [String])

    static let allWithdrawn = "Sayıdaki içerik yayından kaldırıldı"
}

/// Günün sayısını getirir: bugün için kayıt varsa onu güncel havuzla açar, yoksa havuzdan seçip kaydeder.
///
/// Okuma dili: yeni sayı okurun seçtiği dilin havuzundan seçilir (`language`). Günün kaydı ise her
/// zaman oluşturulduğu dilde açılır; okur gün içinde dili değiştirirse bugünkü sayı ve yarım kalan
/// okuma bozulmaz, yeni dil ertesi günün sayısından itibaren geçerli olur.
struct IssueService {
    let poolProvider: any ContentPoolProvider
    let store: DailyIssueStore
    var composer = IssueComposer()

    func todaysIssue(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile = ReaderProfile(),
        language: String = AppLocale.sourceLanguage
    ) async throws -> IssueAvailability {
        try await availability(on: date, interests: interests, tagAffinity: tagAffinity, profile: profile, language: language, persist: true)
    }

    /// Onboarding'in sonunda gösterilen ilk sayı. Kaydetmez; aynı girdilerle seçim belirlenimci olduğu için
    /// okur Bugün ekranına geçtiğinde aynı sayıyı görür, geri dönüp cevabını değiştirirse sayı da değişir.
    func preview(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile,
        language: String = AppLocale.sourceLanguage
    ) async throws -> IssueAvailability {
        try await availability(on: date, interests: interests, tagAffinity: tagAffinity, profile: profile, language: language, persist: false)
    }

    private func availability(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Double],
        profile: ReaderProfile,
        language: String,
        persist: Bool
    ) async throws -> IssueAvailability {
        let day = IssueDay(date)

        if let record = store.record(for: day) {
            // Aynı gün sayı değişmez; okur dili değiştirdiyse bile kayıt kendi dilinin havuzunda açılır.
            // Kayıttaki her şey yayından kaldırıldıysa gecikme gösterilir.
            let pool = try await poolProvider.pool(for: day, language: record.contentLanguage)
            return composer.resolve(record, in: pool, day: day).map(IssueAvailability.ready) ?? .delayed(missing: [IssueAvailability.allWithdrawn])
        }

        let pool = try await poolProvider.pool(for: day, language: language)

        let context = SelectionContext(
            day: day,
            interests: interests,
            tagAffinity: tagAffinity,
            readStoryIDs: store.readStoryIDs,
            profile: profile,
            recentTagCounts: recentTagCounts(before: day, in: pool)
        )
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

    /// Son üç günün sayılarındaki etiketler ve kaç kez geçtikleri.
    private func recentTagCounts(before day: IssueDay, in pool: ContentPool) -> [String: Int] {
        store.records(before: day, days: 3)
            .flatMap(\.storyIDs)
            .compactMap { pool.story(id: $0)?.story.tags }
            .reduce(into: [:]) { counts, tags in
                for tag in tags { counts[tag, default: 0] += 1 }
            }
    }
}
