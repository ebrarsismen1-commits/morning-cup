import Foundation
import Testing
@testable import MorningCup

// MARK: - Test havuzu

private func story(_ id: String, _ kind: StoryKind, _ tags: [Interest], evergreen: Bool = true) -> PoolStory {
    PoolStory(
        status: .approved,
        isEvergreen: evergreen,
        story: Story(
            id: id, kind: kind, title: id, whatHappened: "", context: "", whyItMatters: "", keyIdea: "",
            sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
            tags: tags.map(\.rawValue), readingSeconds: 90, imageName: nil, deepDive: nil
        )
    )
}

private let til = PoolTodayILearned(
    id: "til", status: .approved, isEvergreen: true,
    item: TodayILearned(title: "Kısa bilgi", text: "", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
)
private let question = QuestionTemplate(id: "q", status: .approved, prompt: "Soru?", detail: nil, readingSeconds: 40)
private let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

/// Yalnızca bir yeri test edilen, öteki yerleri sabit tek adayla dolu havuz.
private func pool(
    development: [PoolStory] = [story("dev-1", .development, [.health]), story("dev-2", .development, [.environment])],
    interest: [PoolStory] = [story("int", .interest, [.books])],
    curiosity: [PoolStory] = [story("cur", .curiosity, [.food])],
    culture: [PoolStory] = [story("cul", .culture, [.arts])]
) -> ContentPool {
    ContentPool(stories: development + interest + curiosity + culture, todayILearned: [til], questions: [question])
}

private func selected(_ pool: ContentPool, _ context: SelectionContext) -> [String] {
    guard case .composed(let record) = IssueComposer().compose(from: pool, context: context) else { return [] }
    return record.storyIDs
}

private func context(
    interests: Set<Interest> = [],
    motivation: ReadingMotivation? = nil,
    news: NewsAppetite = .essentials,
    surprise: SurpriseLevel = .balanced,
    saved: [String: Int] = [:]
) -> SelectionContext {
    SelectionContext(
        day: day,
        interests: interests,
        profile: ReaderProfile(motivation: motivation, newsAppetite: news, surprise: surprise),
        savedTagCounts: saved
    )
}

// MARK: - Sinyaller

struct PersonalizationSignalTests {
    @Test func neighbouringTopicBeatsAnUnrelatedOne() {
        let candidates = pool(interest: [story("int-space", .interest, [.space]), story("int-food", .interest, [.food])])
        #expect(selected(candidates, context(interests: [.science])).contains("int-space"))
    }

    @Test func directInterestBeatsANeighbour() {
        let candidates = pool(interest: [story("int-space", .interest, [.space]), story("int-science", .interest, [.science])])
        #expect(selected(candidates, context(interests: [.science])).contains("int-science"))
    }

    @Test func motivationTiltsTheChoice() {
        let candidates = pool(interest: [story("int-space", .interest, [.space]), story("int-psych", .interest, [.psychology])])
        #expect(selected(candidates, context(motivation: .understand)).contains("int-space"))
        #expect(selected(candidates, context(motivation: .everyday)).contains("int-psych"))
    }

    @Test func lightNewsAppetiteKeepsHardNewsOut() {
        let developments = [
            story("dev-world", .development, [.world]),
            story("dev-economy", .development, [.economy]),
            story("dev-health", .development, [.health]),
            story("dev-climate", .development, [.environment]),
        ]
        let light = selected(pool(development: developments), context(news: .light))
        #expect(light.contains("dev-health") && light.contains("dev-climate"))

        let everything = selected(pool(development: developments), context(news: .everything))
        #expect(everything.contains("dev-world") && everything.contains("dev-economy"))
    }

    @Test func savedTopicsComeForward() {
        let candidates = pool(interest: [story("int-food", .interest, [.food]), story("int-books", .interest, [.books])])
        #expect(selected(candidates, context(saved: ["food": 3])).contains("int-food"))
    }

    @Test func surpriseLevelSetsTheDiscoveryWeight() {
        let composer = IssueComposer()
        let slot = IssueComposer.slots.first { $0.kind == .curiosity }!
        let farAway = story("cur-history", .curiosity, [.history])

        let familiar = composer.breakdown(farAway, slot: slot, context: context(interests: [.technology], surprise: .familiar), selectedTags: [])
        let adventurous = composer.breakdown(farAway, slot: slot, context: context(interests: [.technology], surprise: .adventurous), selectedTags: [])
        #expect(familiar.discovery < 0)
        #expect(adventurous.discovery > 0)
    }

    @Test func familiarReadersStayNearTheirInterests() {
        let candidates = pool(curiosity: [story("cur-space", .curiosity, [.space]), story("cur-history", .curiosity, [.history])])
        #expect(selected(candidates, context(interests: [.technology], surprise: .familiar)).contains("cur-space"))
    }

    @Test func discoveryOnlyAppliesInDiscoverySlots() {
        let composer = IssueComposer()
        let slot = IssueComposer.slots.first { $0.kind == .interest }!
        let breakdown = composer.breakdown(
            story("int-history", .interest, [.history]), slot: slot,
            context: context(interests: [.technology], surprise: .adventurous), selectedTags: []
        )
        #expect(breakdown.discovery == 0)
    }

    @Test func sameFamilyIsDilutedWithinAnIssue() {
        let composer = IssueComposer()
        let slot = IssueComposer.slots.first { $0.kind == .curiosity }!
        let breakdown = composer.breakdown(
            story("cur-space", .curiosity, [.space]), slot: slot,
            context: context(), selectedTags: ["science"]
        )
        #expect(breakdown.diversity < 0)
    }
}

// MARK: - Okur senaryoları (paketteki havuz)

/// docs/personalization.md'deki örnek okurlar: aynı havuzdan farklı sayılar.
struct ReaderScenarioTests {
    private let pool: ContentPool
    private let issueDay = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

    init() async throws {
        pool = try await BundledContentPoolProvider().pool(for: IssueDay(.now))
    }

    private func issue(_ interests: Set<Interest>, _ profile: ReaderProfile) throws -> MorningCup.Issue {
        let composer = IssueComposer()
        let context = SelectionContext(day: issueDay, interests: interests, profile: profile)
        guard case .composed(let record) = composer.compose(from: pool, context: context) else {
            throw CancellationError()
        }
        return try #require(composer.resolve(record, in: pool, day: issueDay))
    }

    @Test func spaceFanGetsVoyagerAsTheirStory() throws {
        let issue = try issue([.space, .science], ReaderProfile(motivation: .understand, newsAppetite: .light, surprise: .familiar))
        #expect(issue.stories.first { $0.kind == .interest }?.id == "voyager-1")
    }

    @Test func newsFollowerGetsTheEuroStory() throws {
        let issue = try issue([.economy, .world], ReaderProfile(motivation: .stayInformed, newsAppetite: .everything, surprise: .balanced))
        #expect(issue.stories.contains { $0.id == "bulgaria-euro" })
    }

    /// Sıtma aşısı sayıya sağlık ve bilimi getirdiği için "sana göre" yerinde çeşitlilik cezası
    /// uyku yazısını geri iter; okurun kendi konusundan erteleme yazısı gelir.
    @Test func everydayReaderGetsHealthNewsAndAPsychologyStory() throws {
        let issue = try issue([.health, .psychology], ReaderProfile(motivation: .everyday, newsAppetite: .light, surprise: .balanced))
        #expect(issue.stories.contains { $0.id == "malaria-vaccine" })
        #expect(issue.stories.first { $0.kind == .interest }?.id == "procrastination")
    }

    @Test func differentReadersGetDifferentIssues() throws {
        let space = try issue([.space, .science], ReaderProfile(motivation: .understand, newsAppetite: .light, surprise: .familiar))
        let news = try issue([.economy, .world], ReaderProfile(motivation: .stayInformed, newsAppetite: .everything, surprise: .balanced))
        #expect(space.stories.map(\.id) != news.stories.map(\.id))
    }
}

// MARK: - Kalıcılık

struct ReaderProfilePersistenceTests {
    @Test func profileSurvivesRelaunch() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        let store = PreferencesStore(defaults: defaults)
        #expect(store.profile == ReaderProfile())
        store.motivation = .wonder
        store.newsAppetite = .light
        store.surprise = .adventurous

        let reopened = PreferencesStore(defaults: defaults)
        #expect(reopened.profile == ReaderProfile(motivation: .wonder, newsAppetite: .light, surprise: .adventurous))
    }
}
