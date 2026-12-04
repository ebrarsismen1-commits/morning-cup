import Foundation
import Testing
@testable import MorningCup

private let source = Source(title: "Kaynak", url: URL(string: "https://example.org")!)

private func makeIssue() -> MorningCup.Issue {
    let stories = (1...5).map { index in
        Story(
            id: "s\(index)", kind: .development, title: "Story \(index)", whatHappened: "", context: "", whyItMatters: "",
            keyIdea: "", sources: [source], tags: [], readingSeconds: 90, imageName: nil, deepDive: nil
        )
    }
    return MorningCup.Issue(
        id: "issue-2026-10-18", date: .now, title: "Today’s Cup", stories: stories,
        todayILearned: TodayILearned(title: "Kısa bilgi", text: "", source: source, readingSeconds: 30),
        question: DailyQuestion(prompt: "Soru?", detail: nil, options: [], readingSeconds: 30)
    )
}

private let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

/// Widget'a yazılan özet, uygulamadaki sayı ve okuma ilerlemesiyle aynı şeyi söylemeli.
struct WidgetSnapshotTests {
    @Test func dayKeyMatchesIssueDay() {
        #expect(WidgetSnapshot.dayKey(for: day.date) == day.key)
    }

    @Test func notStartedIssuePointsToFirstStory() throws {
        let snapshot = try #require(WidgetSnapshot(state: .ready(makeIssue()), progress: IssueProgress(), day: day))
        #expect(snapshot.status == .ready)
        #expect(snapshot.pageCount == 7)
        #expect(!snapshot.isStarted)
        #expect(snapshot.nextTitle == "Story 1")
        #expect(snapshot.fractionRead == 0)
    }

    @Test func inProgressIssuePointsToCurrentPage() throws {
        var progress = IssueProgress()
        progress.startedAt = .now
        progress.currentPageIndex = 5
        let snapshot = try #require(WidgetSnapshot(state: .ready(makeIssue()), progress: progress, day: day))
        #expect(snapshot.isStarted)
        #expect(snapshot.currentPage == 5)
        #expect(snapshot.nextKicker == "Bugün ne öğrendim")
    }

    @Test func completedIssueIsFullyRead() throws {
        var progress = IssueProgress()
        progress.startedAt = .now
        progress.completedAt = .now
        progress.currentPageIndex = 6
        let snapshot = try #require(WidgetSnapshot(state: .ready(makeIssue()), progress: progress, day: day))
        #expect(snapshot.isCompleted)
        #expect(snapshot.fractionRead == 1)
        #expect(snapshot.nextTitle == "Story 1")
    }

    @Test func delayedAndTransientStates() {
        #expect(WidgetSnapshot(state: .delayed, progress: IssueProgress(), day: day)?.status == .delayed)
        #expect(WidgetSnapshot(state: .loading, progress: IssueProgress(), day: day) == nil)
        #expect(WidgetSnapshot(state: .failed("x"), progress: IssueProgress(), day: day) == nil)
    }

    @Test func storeSkipsUnchangedSnapshots() throws {
        let suite = "test.\(UUID().uuidString)"
        let store = WidgetSnapshotStore(suiteName: suite)
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        let snapshot = WidgetSnapshot(dayKey: day.key, status: .delayed)
        #expect(store.save(snapshot))
        #expect(!store.save(snapshot))
        #expect(store.load() == snapshot)
    }

    @Test func widgetLinkRequestsContinueReading() {
        let model = AppModel(widget: NoWidget())
        model.handle(URL(string: "https://example.org")!)
        #expect(!model.isContinueReadingRequested)
        model.handle(WidgetSnapshot.continueReadingURL)
        #expect(model.isContinueReadingRequested)
    }
}
