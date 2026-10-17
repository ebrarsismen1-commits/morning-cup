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

    @Test func oldFeedbackFadesWithHalfLife() {
        var clock = Date(timeIntervalSince1970: 1_790_000_000)
        let store = FeedbackStore(defaults: makeDefaults(), now: { clock })
        store.toggle(.more, for: makeStory(id: "a", tags: ["space"]))
        clock = clock.addingTimeInterval(FeedbackStore.halfLifeDays * 86_400)
        store.toggle(.less, for: makeStory(id: "b", tags: ["economy"]))

        let affinity = store.tagAffinity
        #expect(abs((affinity["space"] ?? 0) - 0.5) < 0.000_1)
        #expect(affinity["economy"] == -1)
    }

    @Test func feedbackWeightIsStableWithinADay() {
        let morning = Date(timeIntervalSince1970: 1_790_000_000)
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: morning)
        #expect(FeedbackStore.decay(since: start, now: start.addingTimeInterval(86_399)) == 1)
    }
}

struct SavedAffinityTests {
    @Test func savedStoriesCountAsWeakInterest() {
        let store = SavedStore(defaults: makeDefaults())
        store.toggle(makeStory(id: "a", tags: ["science"]))
        store.toggle(makeStory(id: "a", tags: ["science"]), kind: .deepDive)
        #expect(store.tagAffinity == ["science": 1])
    }

    @Test func appModelCombinesFeedbackAndSaved() {
        let model = AppModel(
            saved: SavedStore(defaults: makeDefaults()),
            feedback: FeedbackStore(defaults: makeDefaults()),
            widget: NoWidget()
        )
        model.feedback.toggle(.less, for: makeStory(id: "a", tags: ["economy"]))
        model.saved.toggle(makeStory(id: "b", tags: ["economy", "science"]))
        #expect(model.tagAffinity == ["economy": -0.5, "science": 0.5])
    }
}

struct NoWidget: WidgetPublishing {
    func publish(_ snapshot: WidgetSnapshot) {}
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
