import Foundation
import Testing
@testable import MorningCup

struct ReadingProgressStoreTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func newIssueStartsAtFirstPage() {
        let store = ReadingProgressStore(defaults: makeDefaults())
        let progress = store.progress(for: "issue")
        #expect(progress.currentPageIndex == 0)
        #expect(!progress.isStarted)
        #expect(!progress.isCompleted)
    }

    @Test func positionSurvivesRelaunch() {
        let defaults = makeDefaults()
        let store = ReadingProgressStore(defaults: defaults)
        store.start("issue")
        store.setPage(4, of: 7, for: "issue")

        let reopened = ReadingProgressStore(defaults: defaults)
        #expect(reopened.progress(for: "issue").currentPageIndex == 4)
        #expect(reopened.progress(for: "issue").isStarted)
    }

    @Test func startIsRecordedOnlyOnce() {
        var clock = Date(timeIntervalSince1970: 0)
        let store = ReadingProgressStore(defaults: makeDefaults(), now: { clock })
        store.start("issue")
        clock = Date(timeIntervalSince1970: 100)
        store.start("issue")
        #expect(store.progress(for: "issue").startedAt == Date(timeIntervalSince1970: 0))
    }

    @Test func pageIndexIsClamped() {
        let store = ReadingProgressStore(defaults: makeDefaults())
        store.setPage(99, of: 7, for: "issue")
        #expect(store.progress(for: "issue").currentPageIndex == 6)
        store.setPage(-3, of: 7, for: "issue")
        #expect(store.progress(for: "issue").currentPageIndex == 0)
    }

    @Test func completionAndLearnedAnswerPersist() {
        let defaults = makeDefaults()
        let store = ReadingProgressStore(defaults: defaults)
        store.complete("issue")
        store.recordLearned(true, for: "issue")

        let reopened = ReadingProgressStore(defaults: defaults)
        #expect(reopened.progress(for: "issue").isCompleted)
        #expect(reopened.progress(for: "issue").learnedSomethingNew == true)
    }

    @Test func questionAnswerPersists() {
        let defaults = makeDefaults()
        let store = ReadingProgressStore(defaults: defaults)
        store.recordAnswer(2, for: "issue")

        let reopened = ReadingProgressStore(defaults: defaults)
        #expect(reopened.progress(for: "issue").questionAnswerIndex == 2)
    }
}
