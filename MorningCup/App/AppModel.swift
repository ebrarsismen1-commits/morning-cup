import Foundation
import Observation

@Observable
final class AppModel {
    let preferences: PreferencesStore
    let progress: ReadingProgressStore
    let saved: SavedStore
    let feedback: FeedbackStore
    let events: any EventTracking
    private let issueProvider: any IssueProvider

    private(set) var issue: Issue?
    private(set) var loadError: String?

    init(
        preferences: PreferencesStore = PreferencesStore(),
        progress: ReadingProgressStore = ReadingProgressStore(),
        saved: SavedStore = SavedStore(),
        feedback: FeedbackStore = FeedbackStore(),
        events: any EventTracking = LocalEventLog(),
        issueProvider: any IssueProvider = BundledIssueProvider()
    ) {
        self.preferences = preferences
        self.progress = progress
        self.saved = saved
        self.feedback = feedback
        self.events = events
        self.issueProvider = issueProvider
    }

    /// Aynı gün tekrar çağrıldığında sayı değişmez; yalnızca henüz yüklenmemişse yükler.
    func loadTodaysIssueIfNeeded() {
        guard issue == nil else { return }
        do {
            issue = try issueProvider.todaysIssue(for: preferences.interests)
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    func retryLoading() {
        issue = nil
        loadTodaysIssueIfNeeded()
    }

    // MARK: - Ölçüm kaydeden eylemler

    func toggleSaved(_ story: Story, kind: SavedItem.Kind = .story) {
        let isSaved = saved.toggle(story, kind: kind)
        events.track(isSaved ? .storySaved : .storyUnsaved, issueID: issue?.id, storyID: story.id, value: kind.rawValue)
    }

    func toggleFeedback(_ signal: FeedbackStore.Signal, for story: Story) {
        feedback.toggle(signal, for: story)
        events.track(.feedbackGiven, issueID: issue?.id, storyID: story.id, value: feedback.signal(for: story.id)?.rawValue ?? "cleared")
    }
}
