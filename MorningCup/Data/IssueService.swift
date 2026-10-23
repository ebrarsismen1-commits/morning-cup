import Foundation

enum IssueAvailability: Equatable {
    case ready(Issue)
    /// Bugünün sayısı için yeterli onaylı içerik yok.
    case delayed
}

/// Günün sayısını getirir: bugün için kayıt varsa onu güncel havuzla açar, yoksa havuzdan seçip kaydeder.
struct IssueService {
    let poolProvider: any ContentPoolProvider
    let store: DailyIssueStore
    var composer = IssueComposer()

    func todaysIssue(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Int],
        profile: ReaderProfile = ReaderProfile(),
        savedTagCounts: [String: Int] = [:]
    ) async throws -> IssueAvailability {
        try await availability(on: date, interests: interests, tagAffinity: tagAffinity, profile: profile, savedTagCounts: savedTagCounts, persist: true)
    }

    /// Onboarding'in sonunda gösterilen ilk sayı. Kaydetmez; aynı girdilerle seçim belirlenimci olduğu için
    /// okur Bugün ekranına geçtiğinde aynı sayıyı görür, geri dönüp cevabını değiştirirse sayı da değişir.
    func preview(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Int],
        profile: ReaderProfile,
        savedTagCounts: [String: Int]
    ) async throws -> IssueAvailability {
        try await availability(on: date, interests: interests, tagAffinity: tagAffinity, profile: profile, savedTagCounts: savedTagCounts, persist: false)
    }

    private func availability(
        on date: Date,
        interests: Set<Interest>,
        tagAffinity: [String: Int],
        profile: ReaderProfile,
        savedTagCounts: [String: Int],
        persist: Bool
    ) async throws -> IssueAvailability {
        let day = IssueDay(date)
        let pool = try await poolProvider.pool(for: day)

        if let record = store.record(for: day) {
            // Aynı gün sayı değişmez. Kayıttaki her şey yayından kaldırıldıysa gecikme gösterilir.
            return composer.resolve(record, in: pool, day: day).map(IssueAvailability.ready) ?? .delayed
        }

        let context = SelectionContext(
            day: day,
            interests: interests,
            tagAffinity: tagAffinity,
            readStoryIDs: store.readStoryIDs,
            profile: profile,
            savedTagCounts: savedTagCounts
        )
        switch composer.compose(from: pool, context: context) {
        case .composed(let record):
            guard let issue = composer.resolve(record, in: pool, day: day) else { return .delayed }
            if persist { store.save(record) }
            return .ready(issue)
        case .insufficient:
            // Kaydedilmez; içerik onaylandığında tekrar denenir.
            return .delayed
        }
    }
}
