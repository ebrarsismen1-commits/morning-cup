import Foundation
import Testing
@testable import MorningCup

// MARK: - Test havuzu

private func entry(
    _ id: String,
    _ kind: StoryKind,
    tags: [String] = [],
    status: PublicationStatus = .approved,
    evergreen: Bool = true,
    series: StorySeriesRef? = nil
) -> PoolStory {
    var story = Story(
        id: id, kind: kind, title: id, whatHappened: "Ne oldu.", context: "Bağlam.", whyItMatters: "Neden önemli.", keyIdea: "Fikir.",
        sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
        tags: tags, readingSeconds: 90, imageName: nil, deepDive: nil
    )
    story.series = series
    return PoolStory(status: status, isEvergreen: evergreen, story: story)
}

private func episode(_ position: Int, of seriesID: String = "enflasyon", status: PublicationStatus = .approved) -> PoolStory {
    entry("\(seriesID)-\(position)", .interest, tags: ["economy"], status: status, series: StorySeriesRef(id: seriesID, position: position))
}

private let til = PoolTodayILearned(
    id: "til", status: .approved, isEvergreen: true,
    item: TodayILearned(title: "Kısa bilgi", text: "Metin.", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
)
private let question = QuestionTemplate(id: "q", status: .approved, prompt: "Soru?", detail: nil, readingSeconds: 40)

private let basePool: [PoolStory] = [
    entry("dev-a", .development, tags: ["world"]),
    entry("dev-b", .development, tags: ["economy"]),
    entry("int-econ", .interest, tags: ["economy"]),
    entry("int-health", .interest, tags: ["health"]),
    entry("cur-a", .curiosity, tags: ["science"]),
    entry("cul-a", .culture, tags: ["culture"]),
]

private let enflasyon = Series(id: "enflasyon", title: "Enflasyonu anlamak", summary: "Beş sabahta enflasyon.", tags: ["economy"])

private func makePool(_ episodes: [PoolStory] = (1...3).map { episode($0) }, series: [Series] = [enflasyon]) -> ContentPool {
    var pool = ContentPool(stories: basePool + episodes, todayILearned: [til], questions: [question])
    pool.series = series
    return pool
}

private let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

private func compose(_ pool: ContentPool, episodeID: String? = nil, interests: Set<Interest> = [.economy]) -> IssueRecord? {
    var context = SelectionContext(day: day, interests: interests)
    context.seriesEpisodeID = episodeID
    guard case .composed(let record) = IssueComposer().compose(from: pool, context: context) else { return nil }
    return record
}

// MARK: - Seçim

struct SeriesCompositionTests {
    @Test func episodesNeverFillNormalSlots() throws {
        // Ekonomi ilgisi olan okur bile seri bölümünü kendiliğinden almaz.
        let record = try #require(compose(makePool()))
        #expect(!record.storyIDs.contains { $0.hasPrefix("enflasyon-") })
    }

    @Test func runningSeriesReplacesTheForYouStory() throws {
        let record = try #require(compose(makePool(), episodeID: "enflasyon-2"))
        #expect(record.storyIDs.contains("enflasyon-2"))
        #expect(!record.storyIDs.contains("int-econ"))
        #expect(!record.storyIDs.contains("int-health"))
        #expect(record.storyIDs.count == 5)
        #expect(record.reasons?["enflasyon-2"]?.seriesID == "enflasyon")
        #expect(record.reasons?["enflasyon-2"]?.seriesPosition == 2)
    }

    @Test func missingOrUnpublishableEpisodeFallsBackToNormalSelection() throws {
        let withdrawn = makePool([episode(1), episode(2, status: .withdrawn)])
        let record = try #require(compose(withdrawn, episodeID: "enflasyon-2"))
        #expect(!record.storyIDs.contains("enflasyon-2"))
        #expect(record.storyIDs.contains("int-econ"))

        let unknown = try #require(compose(makePool(), episodeID: "yok-1"))
        #expect(unknown.storyIDs.contains("int-econ"))
    }

    @Test func aPlainStoryIsNeverForcedAsAnEpisode() throws {
        let record = try #require(compose(makePool(), episodeID: "cur-a", interests: [.health]))
        #expect(record.storyIDs.contains("int-health"))
    }

    @Test func issueWithEpisodeStaysAFullIssue() throws {
        let pool = makePool()
        let record = try #require(compose(pool, episodeID: "enflasyon-1"))
        let issue = try #require(IssueComposer().resolve(record, in: pool, day: day))
        // 5 × 90 sn + 20 + 40: normal bir sayıyla aynı uzunluk.
        #expect(issue.estimatedMinutes == 9)
        let episode = try #require(issue.stories.first { $0.id == "enflasyon-1" })
        #expect(episode.seriesTitle == "Enflasyonu anlamak")
        #expect(episode.isSeriesEpisode)
    }

    @Test func exploreLeavesEpisodesOut() {
        let catalog = ExploreCatalog(pool: makePool(), language: "tr")
        #expect(!catalog.stories(for: .economy).contains { $0.isSeriesEpisode })
        #expect(catalog.stories(for: .economy).contains { $0.id == "int-econ" })
    }
}

// MARK: - Seri kataloğu ve erişim

struct SeriesCatalogTests {
    @Test func seriesNeedsAtLeastTwoContiguousEpisodes() throws {
        #expect(makePool([episode(1)]).availableSeries.isEmpty)
        // 2. bölüm taslakta: seri 1. bölümde kalır ve tek bölümle sunulmaz.
        #expect(makePool([episode(1), episode(2, status: .draft), episode(3)]).availableSeries.isEmpty)
        let shortened = try #require(makePool([episode(1), episode(2), episode(4)]).seriesOverview(id: "enflasyon"))
        #expect(shortened.episodes.map(\.id) == ["enflasyon-1", "enflasyon-2"])
    }

    @Test func seriesWithoutTitleIsHidden() {
        let untitled = Series(id: "enflasyon", title: " ", summary: "x", tags: [])
        #expect(makePool(series: [untitled]).availableSeries.isEmpty)
    }

    @Test func freeReadersGetOnlyTheFirstEpisode() {
        let pool = makePool()
        #expect(SeriesPlan(seriesID: "enflasyon", nextPosition: 1, isPremium: false).episodeID(in: pool) == "enflasyon-1")
        #expect(SeriesPlan(seriesID: "enflasyon", nextPosition: 2, isPremium: false).episodeID(in: pool) == nil)
        #expect(SeriesPlan(seriesID: "enflasyon", nextPosition: 2, isPremium: true).episodeID(in: pool) == "enflasyon-2")
        #expect(SeriesPlan(seriesID: "enflasyon", nextPosition: 4, isPremium: true).episodeID(in: pool) == nil)
    }

    @Test func storyHeaderShowsSeriesAndEpisode() {
        var story = episode(2).story
        #expect(story.headerLabel == story.kindLabel)
        story.seriesTitle = "Enflasyonu anlamak"
        story.language = "tr"
        #expect(story.headerLabel == "Enflasyonu anlamak · Bölüm 2")
    }

    @Test func poolDecodesSeriesTolerantly() throws {
        let json = """
        {"stories": [{"status": "approved", "isEvergreen": true, "story": {
            "id": "e1", "kind": "interest", "title": "t", "whatHappened": "w", "context": "c", "whyItMatters": "y",
            "keyIdea": "k", "sources": [], "tags": [], "readingSeconds": 60, "series": {"id": "s"}}}],
         "todayILearned": [], "questions": [], "series": [{"id": "s", "title": "Seri"}]}
        """
        let pool = try JSONDecoder().decode(ContentPool.self, from: Data(json.utf8))
        #expect(pool.stories[0].story.series?.isValid == false)
        #expect(pool.series?.first?.summary == "")

        let old = try JSONDecoder().decode(ContentPool.self, from: Data(#"{"stories": [], "todayILearned": [], "questions": []}"#.utf8))
        #expect(old.series == nil)
        #expect(old.availableSeries.isEmpty)
    }
}

// MARK: - İlerleme

struct SeriesStoreTests {
    private func makeStore() -> SeriesStore {
        let defaults = UserDefaults(suiteName: "SeriesStoreTests-\(UUID().uuidString)")!
        return SeriesStore(defaults: defaults, now: { Date(timeIntervalSince1970: 1_790_000_000) })
    }

    @Test func startReadAndFinish() {
        let store = makeStore()
        #expect(store.nextPosition(for: "enflasyon") == 1)
        store.start("enflasyon")
        #expect(store.activeSeriesID == "enflasyon")
        store.markFinished(seriesID: "enflasyon", position: 1, episodeCount: 3)
        #expect(store.nextPosition(for: "enflasyon") == 2)
        // Yeniden okumak geri götürmez.
        store.markFinished(seriesID: "enflasyon", position: 1, episodeCount: 3)
        #expect(store.nextPosition(for: "enflasyon") == 2)
        store.markFinished(seriesID: "enflasyon", position: 3, episodeCount: 3)
        #expect(store.isFinished("enflasyon"))
        #expect(store.activeSeriesID == nil)
    }

    @Test func readingAnEpisodeOfAnUnstartedSeriesDoesNothing() {
        let store = makeStore()
        store.markFinished(seriesID: "enflasyon", position: 1, episodeCount: 3)
        #expect(store.progress(for: "enflasyon") == nil)
    }

    @Test func switchingSeriesKeepsProgress() {
        let store = makeStore()
        store.start("enflasyon")
        store.markFinished(seriesID: "enflasyon", position: 2, episodeCount: 5)
        store.start("uyku")
        #expect(store.activeSeriesID == "uyku")
        store.start("enflasyon")
        #expect(store.nextPosition(for: "enflasyon") == 3)
        store.leave()
        #expect(store.activeSeriesID == nil)
        #expect(store.nextPosition(for: "enflasyon") == 3)
    }

    @Test func persistsAcrossLaunches() {
        let defaults = UserDefaults(suiteName: "SeriesStoreTests-\(UUID().uuidString)")!
        let first = SeriesStore(defaults: defaults)
        first.start("enflasyon")
        first.markFinished(seriesID: "enflasyon", position: 1, episodeCount: 3)
        let second = SeriesStore(defaults: defaults)
        #expect(second.activeSeriesID == "enflasyon")
        #expect(second.nextPosition(for: "enflasyon") == 2)
    }

    @Test func mergeKeepsFurthestProgressAndNewestActiveSeries() {
        let early = Date(timeIntervalSince1970: 1_000)
        let late = Date(timeIntervalSince1970: 2_000)
        let phone = SeriesState(activeSeriesID: "uyku", progress: [
            "enflasyon": SeriesProgress(finishedPosition: 1, startedAt: early, finishedAt: nil),
            "uyku": SeriesProgress(finishedPosition: 0, startedAt: late, finishedAt: nil),
        ])
        let tablet = SeriesState(activeSeriesID: "enflasyon", progress: [
            "enflasyon": SeriesProgress(finishedPosition: 3, startedAt: late, finishedAt: nil),
        ])
        let merged = SeriesState.merged(newer: phone, older: tablet)
        #expect(merged.activeSeriesID == "uyku")
        #expect(merged.progress["enflasyon"]?.finishedPosition == 3)
        #expect(merged.progress["enflasyon"]?.startedAt == early)
        #expect(merged.progress["uyku"]?.finishedPosition == 0)
    }

    @Test func readerStateDocumentMergesSeries() {
        let early = Date(timeIntervalSince1970: 1_000)
        let late = Date(timeIntervalSince1970: 2_000)
        var device = ReaderStateDocument()
        device.series = .init(value: SeriesState(activeSeriesID: nil, progress: [
            "enflasyon": SeriesProgress(finishedPosition: 2, startedAt: early, finishedAt: nil),
        ]), updatedAt: late)
        var account = ReaderStateDocument()
        account.series = .init(value: SeriesState(activeSeriesID: "enflasyon", progress: [
            "enflasyon": SeriesProgress(finishedPosition: 4, startedAt: early, finishedAt: nil),
        ]), updatedAt: early)
        let merged = device.merged(with: account).series?.value
        // Cihazdaki "bıraktım" daha yeni; ilerleme ise en ileri olan.
        #expect(merged?.activeSeriesID == nil)
        #expect(merged?.progress["enflasyon"]?.finishedPosition == 4)
        #expect(account.merged(with: ReaderStateDocument()).series?.value.activeSeriesID == "enflasyon")
    }
}

// MARK: - Kalite

struct SeriesQualityTests {
    @Test func episodesMustBeOrderedAndEvergreen() {
        #expect(ContentQuality.isPublishable(episode(1)))
        #expect(!ContentQuality.isPublishable(entry("x", .interest, tags: ["economy"], series: StorySeriesRef(id: "enflasyon", position: 0))))
        #expect(!ContentQuality.isPublishable(entry("y", .interest, tags: ["economy"], evergreen: false, series: StorySeriesRef(id: "enflasyon", position: 1))))
        let wrongKind = ContentQuality.check(entry("z", .curiosity, tags: ["economy"], series: StorySeriesRef(id: "enflasyon", position: 1)))
        #expect(wrongKind.contains { $0.severity == .warning && $0.message.contains("Sana göre") })
    }
}
