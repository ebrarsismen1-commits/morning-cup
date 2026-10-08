import Foundation
import Observation

@Observable
final class AppModel {
    let preferences: PreferencesStore
    let progress: ReadingProgressStore
    private let issueProvider: any IssueProvider

    private(set) var issue: Issue?
    private(set) var loadError: String?

    init(
        preferences: PreferencesStore = PreferencesStore(),
        progress: ReadingProgressStore = ReadingProgressStore(),
        issueProvider: any IssueProvider = BundledIssueProvider()
    ) {
        self.preferences = preferences
        self.progress = progress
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
}
