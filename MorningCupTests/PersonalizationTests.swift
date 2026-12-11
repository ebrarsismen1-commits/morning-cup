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

// MARK: - Keşif: vurgular, aile yayılımı, yeni konu, kendini ayarlayan sürpriz

struct DiscoveryPersonalizationTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let composer = IssueComposer()
    private let curiositySlot = IssueComposer.slots.first { $0.kind == .curiosity }!
    private let interestSlot = IssueComposer.slots.first { $0.kind == .interest }!

    private func highlight(_ storyID: String, _ text: String, tags: [String]?, note: String? = nil, daysAgo: Double = 0) -> Highlight {
        Highlight(storyID: storyID, storyTitle: storyID, text: text, note: note, createdAt: now.addingTimeInterval(-daysAgo * 86_400), language: "tr", tags: tags)
    }

    private func signal(_ kind: InterestSignal.Kind, _ tags: [Interest], slot: StoryKind? = .curiosity, daysAgo: Double = 0) -> InterestSignal {
        InterestSignal(kind: kind, tags: tags.map(\.rawValue), at: now.addingTimeInterval(-daysAgo * 86_400), slot: slot?.rawValue)
    }

    // Vurgular

    @Test func highlightsCountOncePerStoryAndDay() {
        let affinity = InterestModel().affinity(
            feedback: [], saved: [], signals: [],
            highlights: [
                highlight("honey", "Bir.", tags: ["food"]),
                highlight("honey", "İki.", tags: ["food"]),
                highlight("honey", "Üç.", tags: ["food"]),
            ],
            now: now
        )
        #expect(affinity == ["food": 0.75])
    }

    @Test func aNoteAddsToTheHighlight() {
        let affinity = InterestModel().affinity(
            feedback: [], saved: [], signals: [],
            highlights: [highlight("honey", "Bir.", tags: ["food"]), highlight("honey", "İki.", tags: ["food"], note: "Not")],
            now: now
        )
        #expect(affinity == ["food": 1.0])
    }

    @Test func highlightsOnDifferentDaysOrStoriesAddUpAndFade() {
        let model = InterestModel()
        let affinity = model.affinity(
            feedback: [], saved: [], signals: [],
            highlights: [
                highlight("honey", "Bir.", tags: ["food"]),
                highlight("bread", "İki.", tags: ["food"]),
                highlight("honey", "Üç.", tags: ["food"], daysAgo: 21),
            ],
            now: now
        )
        #expect(abs((affinity["food"] ?? 0) - (0.75 + 0.75 + 0.375)) < 0.0001)
    }

    @Test func highlightsFromBeforeTagsWereStoredAreIgnored() {
        let legacy = highlight("honey", "Bir.", tags: nil)
        #expect(InterestModel().affinity(feedback: [], saved: [], signals: [], highlights: [legacy], now: now).isEmpty)
        #expect(InterestModel().highlightedTags([legacy], now: now).isEmpty)
    }

    @Test func highlightKeepsTheStorysTagsAndOldHighlightsStillDecode() throws {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = HighlightStore(defaults: defaults)
        store.save("Bal bozulmaz.", note: nil, storyID: "honey", storyTitle: "Bal", language: "tr", tags: ["food", "science"])
        #expect(HighlightStore(defaults: defaults).items.first?.tags == ["food", "science"])

        let legacy = #"{"storyID":"honey","storyTitle":"Bal","text":"Bal bozulmaz.","createdAt":0}"#
        #expect(try JSONDecoder().decode(Highlight.self, from: Data(legacy.utf8)).tags == nil)
    }

    @Test func onlyRecentHighlightsExplainAStory() {
        let tags = InterestModel().highlightedTags(
            [highlight("honey", "Bir.", tags: ["food"], daysAgo: 3), highlight("moon", "İki.", tags: ["space"], daysAgo: 40)],
            now: now
        )
        #expect(tags == ["food"])
    }

    // Aile yayılımı

    @Test func learnedInterestSpillsOverToTheSameFamily() {
        let science = story("int-science", .interest, [.science])
        let weights = IssueComposer.Weights()
        let breakdown = composer.breakdown(science, slot: interestSlot, context: context(learned: ["space": 2]), selectedTags: [])
        #expect(breakdown.learned == 0)
        #expect(breakdown.learnedAdjacent == 2 * weights.learnedSpill)

        // Başka aileye yansımaz; yazının kendi konusu ayrıca sayılmaz.
        #expect(composer.breakdown(story("int-books", .interest, [.books]), slot: interestSlot, context: context(learned: ["space": 2]), selectedTags: []).learnedAdjacent == 0)
        #expect(composer.breakdown(story("int-space", .interest, [.space]), slot: interestSlot, context: context(learned: ["space": 2]), selectedTags: []).learnedAdjacent == 0)
    }

    @Test func dislikeDoesNotSpillAndSpillIsCapped() {
        let science = story("int-science", .interest, [.science])
        #expect(composer.breakdown(science, slot: interestSlot, context: context(learned: ["space": -3]), selectedTags: []).learnedAdjacent == 0)
        let strong = composer.breakdown(science, slot: interestSlot, context: context(learned: ["space": 9, "technology": 9]), selectedTags: [])
        #expect(strong.learnedAdjacent == IssueComposer.Weights().learnedSpillLimit)
    }

    @Test func aNeighbourOfALikedTopicBeatsAnUnrelatedOne() {
        let candidates = pool(interest: [story("int-science", .interest, [.science]), story("int-books", .interest, [.books])])
        #expect(selected(candidates, context(learned: ["space": 2])).contains("int-science"))
    }

    // Yeni konu

    private func novelty(_ surprise: SurpriseLevel, seen: Set<String>?, slot: IssueComposer.Slot? = nil, tags: [Interest] = [.history]) -> Double {
        var selection = context(interests: [.technology], surprise: surprise)
        selection.seenTags = seen
        let slot = slot ?? curiositySlot
        return composer.breakdown(story("x", slot.kind, tags), slot: slot, context: selection, selectedTags: []).novelty
    }

    @Test func aTopicNotShownLatelyGetsANoveltyScoreBySurpriseLevel() {
        #expect(novelty(.familiar, seen: ["space"]) == 0)
        #expect(novelty(.balanced, seen: ["space"]) == 0.5)
        #expect(novelty(.adventurous, seen: ["space"]) == 1)
    }

    @Test func noveltyNeedsHistoryAnUnseenTopicAndADiscoverySlot() {
        #expect(novelty(.adventurous, seen: nil) == 0, "Yeni okura her konu yenidir; puan verilmez")
        #expect(novelty(.adventurous, seen: ["history"]) == 0)
        #expect(novelty(.adventurous, seen: ["space"], slot: interestSlot) == 0)
        #expect(novelty(.adventurous, seen: ["history"], tags: [.history, .arts]) == 1, "Konulardan biri yeniyse yeter")
    }

    @Test func anUnseenTopicWinsTheCuriositySlot() {
        let candidates = pool(curiosity: [story("cur-history", .curiosity, [.history]), story("cur-music", .curiosity, [.music])])
        var selection = context(interests: [.technology], surprise: .adventurous)
        selection.seenTags = ["history", "technology"]
        #expect(selected(candidates, selection).contains("cur-music"))
        selection.seenTags = ["music", "technology"]
        #expect(selected(candidates, selection).contains("cur-history"))
    }

    // Kendini ayarlayan sürpriz

    @Test func finishedDiscoveriesRaiseAndSkippedOnesLowerTheSurpriseLevel() {
        let model = InterestModel()
        func adjustment(_ signals: [InterestSignal]) -> Double {
            model.discoveryAdjustment(signals: signals, interests: [.technology], now: now)
        }
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history]), count: 3)) == 1)
        #expect(adjustment(Array(repeating: signal(.skipped, [.history]), count: 3)) == -1)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history]), count: 3) + [signal(.skipped, [.food])]) == 0.5)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history]), count: 2)) == 0, "Üçten az sonuçla ayar yapılmaz")
    }

    @Test func onlyRecentOutOfComfortReadsInDiscoverySlotsCount() {
        let model = InterestModel()
        func adjustment(_ signals: [InterestSignal], interests: Set<Interest> = [.technology]) -> Double {
            model.discoveryAdjustment(signals: signals, interests: interests, now: now)
        }
        // Gelişme yerindeki yazı, komşu konu, eski sinyal, yeri bilinmeyen sinyal ve derin okuma sayılmaz.
        #expect(adjustment(Array(repeating: signal(.skipped, [.world], slot: .development), count: 3)) == 0)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.space]), count: 3)) == 0)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history], daysAgo: 30), count: 3)) == 0)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history], slot: nil), count: 3)) == 0)
        #expect(adjustment(Array(repeating: signal(.deepDive, [.history]), count: 3)) == 0)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history]), count: 3), interests: []) == 0)
        #expect(adjustment(Array(repeating: signal(.readThrough, [.history], daysAgo: 29), count: 3)) == 1)
    }

    @Test func discoverySlotsMatchTheComposer() {
        #expect(InterestModel.discoverySlots == Set(IssueComposer.slots.filter { $0.discoveryWeight > 0 }.map(\.kind)))
    }

    @Test func theAdjustmentOnlyMovesDiscoveryCandidatesInDiscoverySlots() {
        var selection = context(interests: [.technology], surprise: .familiar)
        selection.discoveryAdjustment = 1
        let farAway = composer.breakdown(story("cur-history", .curiosity, [.history]), slot: curiositySlot, context: selection, selectedTags: [])
        #expect(farAway.discovery == SurpriseLevel.familiar.discoveryWeight)
        #expect(farAway.discoveryLearned == 1)
        #expect(composer.breakdown(story("cur-space", .curiosity, [.space]), slot: curiositySlot, context: selection, selectedTags: []).discoveryLearned == 0)
        #expect(composer.breakdown(story("int-history", .interest, [.history]), slot: interestSlot, context: selection, selectedTags: []).discoveryLearned == 0)
    }

    @Test func aReaderWhoSkipsDiscoveriesGetsFewerOfThem() {
        let candidates = pool(curiosity: [story("cur-space", .curiosity, [.space]), story("cur-history", .curiosity, [.history])])
        var selection = context(interests: [.technology], surprise: .adventurous)
        selection.discoveryAdjustment = 1
        #expect(selected(candidates, selection).contains("cur-history"))
        selection.discoveryAdjustment = -1
        #expect(selected(candidates, selection).contains("cur-space"))
    }

    @Test func signalsRememberTheStorysSlot() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = InterestSignalStore(defaults: defaults)
        store.record(.readThrough, for: story("cur-history", .curiosity, [.history]).story)
        #expect(InterestSignalStore(defaults: defaults).signals.first?.slot == "curiosity")
    }

    @Test func mergingKeepsTheCopyOfASignalThatKnowsItsSlot() {
        var mine = ReaderStateDocument()
        mine.signals = [InterestSignal(kind: .readThrough, tags: ["history"], at: now)]
        var theirs = ReaderStateDocument()
        theirs.signals = [signal(.readThrough, [.history])]
        #expect(mine.merged(with: theirs).signals.map(\.slot) == ["curiosity"])
        #expect(theirs.merged(with: mine).signals.map(\.slot) == ["curiosity"])
    }

    // Gerekçeler

    @Test func everyNewComponentExplainsItself() {
        var selection = context(interests: [.technology], surprise: .adventurous, learned: ["history": 1, "arts": 1])
        selection.seenTags = ["technology"]
        selection.discoveryAdjustment = 0.5
        selection.highlightedTags = ["history"]
        let reasons = composer.reasons(for: story("cul-history", .culture, [.history]), slot: IssueComposer.slots.first { $0.kind == .culture }!, context: selection, selectedTags: [])
        #expect(reasons.highlighted == ["history"])
        #expect(reasons.learnedAdjacent == ["arts"])
        #expect(reasons.novel == ["history"])
        #expect(reasons.discoveryEarned)
        #expect(reasons.isPersonal)

        let plain = composer.reasons(for: story("cul-history", .culture, [.history]), slot: IssueComposer.slots.first { $0.kind == .culture }!, context: context(interests: [.technology]), selectedTags: [])
        #expect(plain.highlighted.isEmpty && plain.learnedAdjacent.isEmpty && plain.novel.isEmpty && !plain.discoveryEarned)
        #expect(reasons.explanation.count == plain.explanation.count + 5, "Öğrenilmiş ilgi, vurgu, yakın konu, keşif ayarı ve yeni konu birer satır ekler")
    }

    @Test func reasonsFromBeforeTheseComponentsStillDecode() throws {
        let legacy = #"{"kind":"curiosity","isDiscovery":true}"#
        let reasons = try JSONDecoder().decode(SelectionReasons.self, from: Data(legacy.utf8))
        #expect(reasons.novel.isEmpty && reasons.highlighted.isEmpty && reasons.learnedAdjacent.isEmpty && !reasons.discoveryEarned)
    }

    // Geçmiş: kayıt etiketleri

    private struct DailyPools: ContentPoolProvider {
        let pools: [String: ContentPool]
        func pool(for day: IssueDay, language: String) async throws -> ContentPool { pools[day.key]! }
    }

    @Test func recordsKeepTagsSoPastDayBoundStoriesCountAsSeen() async throws {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = DailyIssueStore(defaults: defaults)

        // Yedi gün boyunca kültür yerinde yalnızca tarih; yazılar güne bağlı, ertesi günün havuzunda yok.
        var pools: [String: ContentPool] = [:]
        let days = (0..<8).map { IssueDay(day.date.addingTimeInterval(Double($0) * 86_400)) }
        for (index, issueDay) in days.dropLast().enumerated() {
            pools[issueDay.key] = pool(
                development: [story("dev-a-\(index)", .development, [.health]), story("dev-b-\(index)", .development, [.environment])],
                interest: [story("int-\(index)", .interest, [.books])],
                curiosity: [story("cur-\(index)", .curiosity, [.food])],
                culture: [story("cul-\(index)", .culture, [.history], evergreen: false)]
            )
        }
        pools[days[7].key] = pool(culture: [story("cul-history", .culture, [.history]), story("cul-music", .culture, [.music])])
        let service = IssueService(poolProvider: DailyPools(pools: pools), store: store)
        let profile = ReaderProfile(motivation: nil, newsAppetite: .essentials, surprise: .adventurous)

        for issueDay in days.dropLast() {
            _ = try await service.todaysIssue(on: issueDay.date, interests: [.technology], tagAffinity: [:], profile: profile)
        }
        #expect(store.record(for: days[0])?.tags?["cul-0"] == ["history"])

        guard case .ready(let issue) = try await service.todaysIssue(on: days[7].date, interests: [.technology], tagAffinity: [:], profile: profile) else {
            Testing.Issue.record("Sayı hazır olmalı")
            return
        }
        #expect(issue.stories.contains { $0.id == "cul-music" }, "Tarih bir haftadır gösterildi; hiç gösterilmeyen müzik öne geçer")
        #expect(issue.reasons?["cul-music"]?.novel == ["music"])
    }

    @Test func aNewReaderGetsNoNoveltyReason() async throws {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let service = IssueService(poolProvider: DailyPools(pools: [day.key: pool()]), store: DailyIssueStore(defaults: defaults))
        guard case .ready(let issue) = try await service.todaysIssue(
            on: day.date, interests: [.technology], tagAffinity: [:],
            profile: ReaderProfile(motivation: nil, newsAppetite: .essentials, surprise: .adventurous)
        ) else {
            Testing.Issue.record("Sayı hazır olmalı")
            return
        }
        #expect(issue.reasons?.values.allSatisfy { $0.novel.isEmpty } == true)
    }
}
