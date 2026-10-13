import Foundation
import Observation

@Observable
final class AppModel {
    enum IssueState: Equatable {
        case loading
        case ready(Issue)
        /// Yeterli onaylı içerik olmadığı için bugünün sayısı henüz yayımlanamadı.
        case delayed
        case failed(String)
    }

    let preferences: PreferencesStore
    let progress: ReadingProgressStore
    let saved: SavedStore
    let feedback: FeedbackStore
    let dailyIssues: DailyIssueStore
    let events: any EventTracking
    private let poolProvider: any ContentPoolProvider
    private let now: () -> Date

    private(set) var issueState: IssueState = .loading
    private var loadedDay: IssueDay?

    var issue: Issue? {
        if case .ready(let issue) = issueState { return issue }
        return nil
    }

    init(
        preferences: PreferencesStore = PreferencesStore(),
        progress: ReadingProgressStore = ReadingProgressStore(),
        saved: SavedStore = SavedStore(),
        feedback: FeedbackStore = FeedbackStore(),
        dailyIssues: DailyIssueStore = DailyIssueStore(),
        events: any EventTracking = LocalEventLog(),
        poolProvider: any ContentPoolProvider = BundledContentPoolProvider(),
        now: @escaping () -> Date = Date.init
    ) {
        self.preferences = preferences
        self.progress = progress
        self.saved = saved
        self.feedback = feedback
        self.dailyIssues = dailyIssues
        self.events = events
        self.poolProvider = poolProvider
        self.now = now
    }

    /// Bugünün sayısı yüklüyse bir şey yapmaz; gün değiştiyse ya da sayı gecikmişse yeniden dener.
    func loadTodaysIssueIfNeeded() {
        let today = IssueDay(now())
        if loadedDay == today, case .ready = issueState { return }
        loadTodaysIssue(for: today)
    }

    func retryLoading() {
        loadTodaysIssue(for: IssueDay(now()))
    }

    private func loadTodaysIssue(for day: IssueDay) {
        let service = IssueService(poolProvider: poolProvider, store: dailyIssues)
        do {
            switch try service.todaysIssue(on: day.date, interests: preferences.interests, tagAffinity: feedback.tagAffinity) {
            case .ready(let issue): issueState = .ready(issue)
            case .delayed: issueState = .delayed
            }
            loadedDay = day
        } catch {
            issueState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Ölçüm kaydeden eylemler

    func markRead(_ storyID: String) {
        dailyIssues.markRead(storyID)
    }

    func toggleSaved(_ story: Story, kind: SavedItem.Kind = .story) {
        let isSaved = saved.toggle(story, kind: kind)
        events.track(isSaved ? .storySaved : .storyUnsaved, issueID: issue?.id, storyID: story.id, value: kind.rawValue)
    }

    func toggleFeedback(_ signal: FeedbackStore.Signal, for story: Story) {
        feedback.toggle(signal, for: story)
        events.track(.feedbackGiven, issueID: issue?.id, storyID: story.id, value: feedback.signal(for: story.id)?.rawValue ?? "cleared")
    }
}
