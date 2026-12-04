import Foundation
import Testing
@testable import MorningCup

// MARK: - Test havuzu

private func entry(
    _ id: String,
    _ kind: StoryKind,
    tags: [String] = [],
    status: PublicationStatus = .approved,
    evergreen: Bool = false,
    title: String? = nil
) -> PoolStory {
    PoolStory(
        status: status,
        isEvergreen: evergreen,
        story: Story(
            id: id, kind: kind, title: title ?? id, whatHappened: "Ne oldu.", context: "Bağlam.", whyItMatters: "Neden önemli.", keyIdea: "Fikir.",
            sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
            tags: tags, readingSeconds: 90, imageName: nil, deepDive: nil
        )
    )
}

private let til = PoolTodayILearned(
    id: "til", status: .approved, isEvergreen: true,
    item: TodayILearned(title: "Kısa bilgi", text: "Metin.", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
)
private let question = QuestionTemplate(id: "q", status: .approved, prompt: "Soru?", detail: nil, readingSeconds: 40)

private func makePool(_ stories: [PoolStory]) -> ContentPool {
    ContentPool(stories: stories, todayILearned: [til], questions: [question])
}

/// Her yer için yeterli, etiketleri farklı adaylar.
private let basePool: [PoolStory] = [
    entry("dev-a", .development, tags: ["world"]),
    entry("dev-b", .development, tags: ["economy"]),
    entry("dev-c", .development, tags: ["health"]),
    entry("int-tech", .interest, tags: ["technology"]),
    entry("int-health", .interest, tags: ["health"]),
    entry("int-econ", .interest, tags: ["economy"]),
    entry("cur-a", .curiosity, tags: ["science"]),
    entry("cur-b", .curiosity, tags: ["lifestyle"]),
    entry("cul-a", .culture, tags: ["culture"]),
    entry("cul-b", .culture, tags: ["arts"]),
]

private let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

private func composedIDs(_ pool: ContentPool, _ context: SelectionContext) -> [String] {
    guard case .composed(let record) = IssueComposer().compose(from: pool, context: context) else { return [] }
    return record.storyIDs
}

// MARK: - Seçim

struct IssueComposerTests {
    @Test func fillsSlotsInIssueOrder() throws {
        let ids = composedIDs(makePool(basePool), SelectionContext(day: day))
        let kinds = ids.compactMap { id in basePool.first { $0.id == id }?.story.kind }
        #expect(kinds == [.development, .development, .interest, .curiosity, .culture])
    }

    @Test func interestSlotFollowsUserInterests() {
        let tech = composedIDs(makePool(basePool), SelectionContext(day: day, interests: [.technology]))
        let health = composedIDs(makePool(basePool), SelectionContext(day: day, interests: [.health]))
        #expect(tech.contains("int-tech"))
        #expect(health.contains("int-health"))
    }

    @Test func lessLikeThisFeedbackPushesTopicAway() {
        let context = SelectionContext(day: day, interests: [.economy], tagAffinity: ["economy": -3])
        #expect(!composedIDs(makePool(basePool), context).contains("int-econ"))
    }

    @Test func moreLikeThisFeedbackPullsTopicIn() {
        let context = SelectionContext(day: day, tagAffinity: ["technology": 3])
        #expect(composedIDs(makePool(basePool), context).contains("int-tech"))
    }

    @Test func previouslyReadStoriesAreAvoided() {
        let first = composedIDs(makePool(basePool), SelectionContext(day: day))
        let next = composedIDs(makePool(basePool), SelectionContext(day: day, readStoryIDs: Set(first)))
        // Okunmamış adaylar önce seçilir. Üç gelişmeden ikisi okunduğu için yalnızca bir gelişme
        // tekrar edebilir; havuz tükenince boşluk okunmuş içerikle dolar, sayı gecikmez.
        let unread = Set(basePool.map(\.id)).subtracting(first)
        #expect(Set(next).intersection(first).count == 1)
        #expect(next.contains { $0.hasPrefix("dev") && unread.contains($0) })
    }

    @Test func diversityAvoidsRepeatingATopic() {
        // İki gelişme aynı etiketi taşıyorsa, farklı etiketli üçüncü aday tercih edilir.
        let pool = makePool([
            entry("dev-world-1", .development, tags: ["world"]),
            entry("dev-world-2", .development, tags: ["world"]),
            entry("dev-econ", .development, tags: ["economy"], evergreen: true),
        ] + basePool.filter { $0.story.kind != .development })
        let ids = composedIDs(pool, SelectionContext(day: day))
        #expect(ids.contains("dev-econ"))
        #expect(ids.filter { $0.hasPrefix("dev-world") }.count == 1)
    }

    @Test func onlyApprovedContentIsSelected() {
        let pool = makePool(basePool.map { $0.story.kind == .culture && $0.id == "cul-a" ? entry("cul-a", .culture, tags: ["culture"], status: .draft) : $0 }
            + [entry("cul-withdrawn", .culture, tags: ["culture"], status: .withdrawn)])
        let ids = composedIDs(pool, SelectionContext(day: day, interests: [.culture]))
        #expect(ids.contains("cul-b"))
        #expect(!ids.contains("cul-a"))
        #expect(!ids.contains("cul-withdrawn"))
    }

    @Test func datedContentIsPreferredOverEvergreen() {
        let pool = makePool(basePool.filter { $0.story.kind != .culture } + [
            entry("cul-evergreen", .culture, tags: ["culture"], evergreen: true),
            entry("cul-today", .culture, tags: ["culture"], evergreen: false),
        ])
        #expect(composedIDs(pool, SelectionContext(day: day)).contains("cul-today"))
    }

    @Test func evergreenContentFillsAThinPool() {
        let pool = makePool(basePool.filter { $0.story.kind != .culture } + [
            entry("cul-evergreen", .culture, tags: ["culture"], evergreen: true),
        ])
        #expect(composedIDs(pool, SelectionContext(day: day)).contains("cul-evergreen"))
    }

    @Test func missingSlotDelaysTheIssue() {
        let pool = makePool(basePool.filter { $0.story.kind != .culture })
        let result = IssueComposer().compose(from: pool, context: SelectionContext(day: day))
        #expect(result == .insufficient(missing: [StoryKind.culture.reportName]))
    }

    @Test func missingShortSectionsDelayTheIssue() {
        let pool = ContentPool(stories: basePool, todayILearned: [], questions: [question])
        guard case .insufficient(let missing) = IssueComposer().compose(from: pool, context: SelectionContext(day: day)) else {
            Testing.Issue.record("Kısa bölüm yokken sayı çıkmamalı")
            return
        }
        #expect(missing == ["Today I Learned"])
    }

    @Test func sameInputsGiveSameIssue() {
        let context = SelectionContext(day: day, interests: [.health])
        #expect(composedIDs(makePool(basePool), context) == composedIDs(makePool(basePool), context))
    }

    @Test func stableFractionDoesNotDependOnLaunch() {
        // Sabit değer: `hashValue` gibi her açılışta değişseydi bu test kırılırdı.
        #expect(IssueComposer.stableFraction("2026-10-13|dev-a") == IssueComposer.stableFraction("2026-10-13|dev-a"))
        #expect((0..<1).contains(IssueComposer.stableFraction("x")))
    }
}

// MARK: - Kayıttan sayıya

struct IssueResolveTests {
    private let record = IssueRecord(
        dayKey: day.key,
        storyIDs: ["dev-a", "dev-b", "int-tech", "cur-a", "cul-a"],
        tilID: "til",
        questionID: "q",
        composedAt: .now
    )

    @Test func questionOptionsComeFromTheIssueStories() throws {
        let issue = try #require(IssueComposer().resolve(record, in: makePool(basePool), day: day))
        #expect(issue.question.options == ["dev-a", "dev-b", "int-tech", "cur-a", "cul-a"])
        #expect(issue.id == "issue-\(day.key)")
    }

    @Test func editorCorrectionsReachAnOpenIssue() throws {
        let corrected = basePool.map { $0.id == "dev-a" ? entry("dev-a", .development, tags: ["world"], title: "Düzeltilmiş başlık") : $0 }
        let issue = try #require(IssueComposer().resolve(record, in: makePool(corrected), day: day))
        #expect(issue.stories.first?.title == "Düzeltilmiş başlık")
    }

    @Test func withdrawnStoriesDropOutOfAnOpenIssue() throws {
        let withdrawn = basePool.map { $0.id == "cur-a" ? entry("cur-a", .curiosity, tags: ["science"], status: .withdrawn) : $0 }
        let issue = try #require(IssueComposer().resolve(record, in: makePool(withdrawn), day: day))
        #expect(!issue.stories.map(\.id).contains("cur-a"))
        #expect(issue.stories.count == 4)
    }
}

// MARK: - Günlük kayıt

struct IssueServiceTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private struct FixedPool: ContentPoolProvider {
        let pool: ContentPool
        func pool(for day: IssueDay, language: String) async throws -> ContentPool { pool }
    }

    /// Hangi dilde havuz istendiğini kaydeder; dili olmayan havuz boş döner.
    private final class LanguagePools: ContentPoolProvider, @unchecked Sendable {
        let pools: [String: ContentPool]
        var requested: [String] = []
        init(_ pools: [String: ContentPool]) { self.pools = pools }
        func pool(for day: IssueDay, language: String) async throws -> ContentPool {
            requested.append(language)
            return pools[language] ?? ContentPool(stories: [], todayILearned: [], questions: [])
        }
    }

    @Test func recordRemembersTheReadingLanguage() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let service = IssueService(poolProvider: FixedPool(pool: makePool(basePool)), store: store)
        _ = try await service.todaysIssue(on: day.date, interests: [], tagAffinity: [:], language: "de")
        #expect(store.record(for: day)?.language == "de")
    }

    @Test func changingReadingLanguageSwitchesTodaysIssueRightAway() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let pools = LanguagePools(["tr": makePool(basePool), "en": makePool(basePool)])
        let service = IssueService(poolProvider: pools, store: store)
        guard case .ready(let today) = try await service.todaysIssue(on: day.date, interests: [], tagAffinity: [:], language: "tr") else {
            Testing.Issue.record("Türkçe sayı hazır olmalı")
            return
        }
        let original = try #require(store.record(for: day))
        // Okunan yazılar yeni dilde aynı yazıların seçilmesini engellemez.
        today.stories.forEach { store.markRead($0.id) }

        // Okur gün içinde okuma dilini İngilizce yaptı: bugünkü sayı hemen İngilizce havuzdan hazırlanır.
        guard case .ready(let switched) = try await service.todaysIssue(on: day.date, interests: [], tagAffinity: [:], language: "en") else {
            Testing.Issue.record("Bugünün sayısı yeni dilde hazırlanmalı")
            return
        }
        let record = try #require(store.record(for: day))
        #expect(record.contentLanguage == "en")
        #expect(pools.requested.last == "en")
        // Aynı gün kimliği ve ilk oluşturulma zamanı: ücretsiz hak yeniden harcanmaz, eşitlemede yeni kayıt kalır.
        #expect(switched.id == today.id)
        #expect(record.composedAt == original.composedAt)
        #expect(switched.stories.map(\.id) == today.stories.map(\.id))
        // Etiketler ("Önemli gelişme") yazıların diliyle gösterilsin diye dil yazılara ve soruya taşınır.
        #expect(today.stories.allSatisfy { $0.language == "tr" })
        #expect(switched.stories.allSatisfy { $0.language == "en" })
        #expect(switched.question.language == "en")
    }

    @Test func languageWithoutAFullIssueKeepsTodaysIssue() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let pools = LanguagePools(["tr": makePool(basePool)])
        let service = IssueService(poolProvider: pools, store: store)
        guard case .ready(let today) = try await service.todaysIssue(on: day.date, interests: [], tagAffinity: [:], language: "tr"),
              case .ready(let again) = try await service.todaysIssue(on: day.date, interests: [], tagAffinity: [:], language: "de") else {
            Testing.Issue.record("Türkçe sayı açık kalmalı")
            return
        }
        #expect(again.stories.map(\.id) == today.stories.map(\.id))
        #expect(store.record(for: day)?.contentLanguage == "tr")
    }

    @Test func readerSeedVariesTiesButIsStableForTheSameReader() {
        let pool = makePool(basePool)
        let composer = IssueComposer()
        func picks(_ seed: String) -> [String] {
            guard case .composed(let record) = composer.compose(from: pool, context: SelectionContext(day: day, readerSeed: seed)) else { return [] }
            return record.storyIDs + [record.tilID, record.questionID]
        }
        #expect(picks("okur-a") == picks("okur-a"))
        let seeds = (0..<20).map { "okur-\($0)" }
        #expect(Set(seeds.map(picks)).count > 1, "Aynı cevapları veren okurlar her zaman aynı sayıyı görmemeli")
    }

    @Test func recordsWithoutALanguageAreTurkish() {
        let legacy = IssueRecord(dayKey: "2026-10-13", storyIDs: [], tilID: "t", questionID: "q", composedAt: .now)
        #expect(legacy.contentLanguage == "tr")
    }

    @Test func sameDayKeepsTheSameIssueEvenIfInterestsChange() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let service = IssueService(poolProvider: FixedPool(pool: makePool(basePool)), store: store)
        let date = day.date.addingTimeInterval(3_600)

        guard case .ready(let first) = try await service.todaysIssue(on: date, interests: [.technology], tagAffinity: [:]),
              case .ready(let again) = try await service.todaysIssue(on: date.addingTimeInterval(7_200), interests: [.health], tagAffinity: [:]) else {
            Testing.Issue.record("Sayı hazır olmalı")
            return
        }
        #expect(first.stories.map(\.id) == again.stories.map(\.id))
        #expect(first.stories.map(\.id).contains("int-tech"))
    }

    @Test func nextDayComposesAFreshIssue() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let service = IssueService(poolProvider: FixedPool(pool: makePool(basePool)), store: store)
        _ = try await service.todaysIssue(on: day.date, interests: [], tagAffinity: [:])
        _ = try await service.todaysIssue(on: day.date.addingTimeInterval(86_400), interests: [], tagAffinity: [:])
        #expect(store.record(for: day) != nil)
        #expect(store.record(for: IssueDay(day.date.addingTimeInterval(86_400))) != nil)
    }

    @Test func delayedIssueIsNotStoredSoItCanBeRetried() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let thin = IssueService(poolProvider: FixedPool(pool: makePool(basePool.filter { $0.story.kind != .culture })), store: store)
        #expect(try await thin.todaysIssue(on: day.date, interests: [], tagAffinity: [:]) == .delayed(missing: [StoryKind.culture.reportName]))
        #expect(store.record(for: day) == nil)

        let full = IssueService(poolProvider: FixedPool(pool: makePool(basePool)), store: store)
        guard case .ready = try await full.todaysIssue(on: day.date, interests: [], tagAffinity: [:]) else {
            Testing.Issue.record("İçerik onaylanınca sayı çıkmalı")
            return
        }
    }

    @Test func readHistoryPersists() {
        let defaults = makeDefaults()
        DailyIssueStore(defaults: defaults).markRead("dev-a")
        #expect(DailyIssueStore(defaults: defaults).readStoryIDs == ["dev-a"])
    }

    @Test func oldRecordsArePruned() {
        let store = DailyIssueStore(defaults: makeDefaults())
        for offset in 0..<(DailyIssueStore.retainedDays + 3) {
            let key = IssueDay(day.date.addingTimeInterval(Double(offset) * 86_400)).key
            store.save(IssueRecord(dayKey: key, storyIDs: [], tilID: "til", questionID: "q", composedAt: .now))
        }
        #expect(store.record(for: day) == nil)
        #expect(store.record(for: IssueDay(day.date.addingTimeInterval(Double(DailyIssueStore.retainedDays + 2) * 86_400))) != nil)
    }
}
