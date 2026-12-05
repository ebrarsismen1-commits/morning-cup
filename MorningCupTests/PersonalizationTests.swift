import Foundation
import Testing
@testable import MorningCup

// MARK: - Test havuzu

private func story(_ id: String, _ kind: StoryKind, _ tags: [Interest], evergreen: Bool = true) -> PoolStory {
    PoolStory(
        status: .approved,
        isEvergreen: evergreen,
        story: Story(
            id: id, kind: kind, title: id, whatHappened: "Ne oldu.", context: "Bağlam.", whyItMatters: "Neden önemli.", keyIdea: "Fikir.",
            sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
            tags: tags.map(\.rawValue), readingSeconds: 90, imageName: nil, deepDive: nil
        )
    )
}

private let til = PoolTodayILearned(
    id: "til", status: .approved, isEvergreen: true,
    item: TodayILearned(title: "Kısa bilgi", text: "Metin.", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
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
    learned: [String: Double] = [:],
    recent: [String: Int] = [:]
) -> SelectionContext {
    SelectionContext(
        day: day,
        interests: interests,
        tagAffinity: learned,
        profile: ReaderProfile(motivation: motivation, newsAppetite: news, surprise: surprise),
        recentTagCounts: recent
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

    @Test func learnedTopicsComeForward() {
        let candidates = pool(interest: [story("int-food", .interest, [.food]), story("int-books", .interest, [.books])])
        #expect(selected(candidates, context(learned: ["food": 1.5])).contains("int-food"))
        #expect(selected(candidates, context(learned: ["food": -1.5])).contains("int-books"))
    }

    @Test func recentlyShownTopicsTireOut() {
        let candidates = pool(interest: [story("int-space", .interest, [.space]), story("int-science", .interest, [.science])])
        // İkisi de ilgi alanı; uzay son günlerde üç kez göründüyse bugün bilim öne geçer.
        let tired = context(interests: [.space, .science], recent: ["space": 3])
        #expect(selected(candidates, tired).contains("int-science"))
    }

    @Test func fatigueIsCapped() {
        let composer = IssueComposer()
        let slot = IssueComposer.slots.first { $0.kind == .interest }!
        let breakdown = composer.breakdown(
            story("int-x", .interest, [.space, .science]), slot: slot,
            context: context(recent: ["space": 9, "science": 9]), selectedTags: []
        )
        #expect(breakdown.fatigue == IssueComposer.Weights().fatigueLimit)
    }

    @Test func coldStartUsesTheMotivationsTopics() {
        let candidates = pool(interest: [story("int-space", .interest, [.space]), story("int-books", .interest, [.books])])
        #expect(selected(candidates, context(motivation: .understand)).contains("int-space"))
        let composer = IssueComposer()
        let slot = IssueComposer.slots.first { $0.kind == .interest }!
        let cold = composer.breakdown(story("int-space", .interest, [.space]), slot: slot, context: context(motivation: .understand), selectedTags: [])
        let chosen = composer.breakdown(story("int-space", .interest, [.space]), slot: slot, context: context(interests: [.space]), selectedTags: [])
        #expect(cold.interest == chosen.interest / 2)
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
        pool = try await BundledContentPoolProvider().pool(for: IssueDay(.now), language: "tr")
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
        store.motivations = [.wonder]
        store.newsAppetite = .light
        store.surprise = .adventurous

        let reopened = PreferencesStore(defaults: defaults)
        #expect(reopened.profile == ReaderProfile(motivation: .wonder, newsAppetite: .light, surprise: .adventurous))
    }
}

// MARK: - Öğrenilmiş ilgi

struct InterestModelTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func story(_ tags: [Interest]) -> Story {
        Story(
            id: UUID().uuidString, kind: .interest, title: "", whatHappened: "", context: "", whyItMatters: "", keyIdea: "",
            sources: [], tags: tags.map(\.rawValue), readingSeconds: 90, imageName: nil, deepDive: nil
        )
    }

    @Test func signalsAddUpWithTheirWeights() {
        let model = InterestModel()
        let affinity = model.affinity(
            feedback: [FeedbackStore.Entry(signal: .more, tags: ["space"], recordedAt: now)],
            saved: [SavedItem(kind: .story, story: story([.space]), savedAt: now)],
            signals: [
                InterestSignal(kind: .deepDive, tags: ["space"], at: now),
                InterestSignal(kind: .skipped, tags: ["economy"], at: now),
            ],
            now: now
        )
        #expect(abs((affinity["space"] ?? 0) - 2.0) < 0.0001)
        #expect(abs((affinity["economy"] ?? 0) - -0.3) < 0.0001)
    }

    @Test func lessLikeThisOutweighsMoreLikeThis() {
        let affinity = InterestModel().affinity(
            feedback: [
                FeedbackStore.Entry(signal: .more, tags: ["food"], recordedAt: now),
                FeedbackStore.Entry(signal: .less, tags: ["food"], recordedAt: now),
            ],
            saved: [], signals: [], now: now
        )
        #expect((affinity["food"] ?? 0) < 0)
    }

    @Test func oldSignalsFade() {
        let model = InterestModel()
        let threeWeeksAgo = now.addingTimeInterval(-21 * 86_400)
        let affinity = model.affinity(
            feedback: [FeedbackStore.Entry(signal: .more, tags: ["history"], recordedAt: threeWeeksAgo)],
            saved: [], signals: [], now: now
        )
        #expect(abs((affinity["history"] ?? 0) - 0.5) < 0.0001)
    }

    @Test func weightIsStableWithinADay() {
        let start = Calendar.current.startOfDay(for: now)
        #expect(InterestModel().decay(from: start, to: start.addingTimeInterval(86_399)) == 1)
    }

    @Test func savedStoriesAndDeepDivesCountAsWeakInterest() {
        let saved = story([.science])
        let affinity = InterestModel().affinity(
            feedback: [],
            saved: [
                SavedItem(kind: .story, story: saved, savedAt: now),
                SavedItem(kind: .deepDive, story: saved, savedAt: now),
            ],
            signals: [], now: now
        )
        #expect(affinity == ["science": 1])
    }

    @Test func suggestsStrongTopicsTheReaderHasNotChosen() {
        let model = InterestModel()
        let affinity = ["history": 2.0, "space": 3.0, "food": 0.5, "unknown-tag": 5.0]
        #expect(model.suggestions(from: affinity, excluding: [.space]) == [.history])
    }

    @Test func readingTimeBecomesASignal() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let model = AppModel(
            preferences: PreferencesStore(defaults: defaults),
            progress: ReadingProgressStore(defaults: defaults),
            saved: SavedStore(defaults: defaults),
            feedback: FeedbackStore(defaults: defaults),
            dailyIssues: DailyIssueStore(defaults: defaults),
            interestSignals: InterestSignalStore(defaults: defaults),
            access: IssueAccessStore(defaults: defaults),
            subscription: SubscriptionStore(defaults: defaults),
            events: LocalEventLog(defaults: defaults),
            widget: NoWidget()
        )
        let space = story([.space])
        model.recordReading(space, seconds: 80)
        model.recordReading(story([.economy]), seconds: 3)
        model.recordReading(story([.food]), seconds: 30)

        #expect(model.interestSignals.signals.map(\.kind) == [.readThrough, .skipped])
        #expect((model.learnedAffinity["space"] ?? 0) > 0)
        #expect((model.learnedAffinity["economy"] ?? 0) < 0)
    }
}
