import Foundation
import Testing
@testable import MorningCup

private func makeDefaults() -> UserDefaults {
    let suite = "test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

private func makeStory(id: String = "s1", tags: [String] = ["science"]) -> Story {
    Story(
        id: id, kind: .curiosity, title: "Başlık", whatHappened: "", context: "", whyItMatters: "",
        keyIdea: "", sources: [], tags: tags, readingSeconds: 60, imageName: nil, deepDive: nil
    )
}

struct SavedStoreTests {
    @Test func toggleSavesAndRemoves() {
        let store = SavedStore(defaults: makeDefaults())
        #expect(store.toggle(makeStory()) == true)
        #expect(store.isSaved("s1"))
        #expect(store.toggle(makeStory()) == false)
        #expect(!store.isSaved("s1"))
    }

    @Test func storyAndDeepDiveAreSavedSeparately() {
        let store = SavedStore(defaults: makeDefaults())
        store.toggle(makeStory(), kind: .deepDive)
        #expect(store.isSaved("s1", kind: .deepDive))
        #expect(!store.isSaved("s1", kind: .story))
        #expect(store.items(of: .story).isEmpty)
    }

    @Test func savedItemsSurviveRelaunchNewestFirst() {
        let defaults = makeDefaults()
        var clock = Date(timeIntervalSince1970: 0)
        let store = SavedStore(defaults: defaults, now: { clock })
        store.toggle(makeStory(id: "old"))
        clock = Date(timeIntervalSince1970: 100)
        store.toggle(makeStory(id: "new"))

        let reopened = SavedStore(defaults: defaults)
        #expect(reopened.items(of: .story).map(\.story.id) == ["new", "old"])
    }
}

struct FeedbackStoreTests {
    @Test func tappingSameSignalTwiceClearsIt() {
        let store = FeedbackStore(defaults: makeDefaults())
        store.toggle(.more, for: makeStory())
        #expect(store.signal(for: "s1") == .more)
        store.toggle(.more, for: makeStory())
        #expect(store.signal(for: "s1") == nil)
    }

    @Test func switchingSignalReplacesIt() {
        let store = FeedbackStore(defaults: makeDefaults())
        store.toggle(.more, for: makeStory())
        store.toggle(.less, for: makeStory())
        #expect(store.signal(for: "s1") == .less)
    }

    @Test func tagAffinityAggregatesAndPersists() {
        let defaults = makeDefaults()
        let store = FeedbackStore(defaults: defaults)
        store.toggle(.more, for: makeStory(id: "a", tags: ["space", "science"]))
        store.toggle(.more, for: makeStory(id: "b", tags: ["space"]))
        store.toggle(.less, for: makeStory(id: "c", tags: ["economy"]))

        let reopened = FeedbackStore(defaults: defaults)
        #expect(reopened.tagAffinity == ["space": 2, "science": 1, "economy": -1])
    }
}

struct EventLogTests {
    @Test func recordsEventsInOrder() {
        let log = LocalEventLog(defaults: makeDefaults())
        log.track(.issueStarted, issueID: "i1")
        log.track(.issueCompleted, issueID: "i1")
        #expect(log.events.map(\.name) == [.issueStarted, .issueCompleted])
    }

    @Test func dropsOldestBeyondCapacity() {
        let log = LocalEventLog(defaults: makeDefaults())
        for index in 0..<(LocalEventLog.capacity + 5) {
            log.track(.pageViewed, value: String(index))
        }
        #expect(log.events.count == LocalEventLog.capacity)
        #expect(log.events.first?.value == "5")
    }
}

struct SampleDeepDiveTests {
    @Test func deepDivesAreSourcedAndFitDuration() throws {
        let url = try #require(Bundle.main.url(forResource: "SampleIssue", withExtension: "json"))
        let issue = try BundledIssueProvider.decode(Data(contentsOf: url))
        let dives = issue.stories.compactMap(\.deepDive)
        #expect(!dives.isEmpty)
        for dive in dives {
            #expect((180...300).contains(dive.readingSeconds), "\(dive.title) 3–5 dk olmalı")
            #expect(!dive.sources.isEmpty)
            #expect(!dive.sections.isEmpty)
        }
    }
}
