import Foundation
import Observation

struct IssueProgress: Codable, Equatable {
    var currentPageIndex = 0
    var startedAt: Date?
    var completedAt: Date?
    /// "Yeni bir şey öğrendin mi?" yanıtı; isteğe bağlıdır.
    var learnedSomethingNew: Bool?
    /// Günün sorusunda seçilen seçeneğin sırası.
    var questionAnswerIndex: Int?
    /// Mini sınavda doğru bilinen soru sayısı; sınav çözülmediyse boş.
    var quizCorrectCount: Int?

    var isStarted: Bool { startedAt != nil }
    var isCompleted: Bool { completedAt != nil }
}

/// Sayı başına okuma konumunu saklar; uygulama kapatılıp açıldığında okuma kaldığı yerden sürer.
@Observable
final class ReadingProgressStore {
    private static let key = "readingProgress.v1"

    private let defaults: UserDefaults
    private let now: () -> Date
    private var entries: [String: IssueProgress] {
        didSet { persist() }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([String: IssueProgress].self, from: data) {
            entries = decoded
        } else {
            entries = [:]
        }
    }

    /// Sayı kimliğine göre tüm ilerleme; hesapla eşitlenir.
    var allEntries: [String: IssueProgress] { entries }

    func replaceAll(_ entries: [String: IssueProgress]) {
        self.entries = entries
    }

    /// Bitirilen sayıların sayısı; profilde gösterilir.
    var completedCount: Int {
        entries.values.filter(\.isCompleted).count
    }

    func progress(for issueID: String) -> IssueProgress {
        entries[issueID] ?? IssueProgress()
    }

    /// Sayıya ilk kez başlandığını kaydeder; tekrar çağrılması bir şeyi değiştirmez.
    func start(_ issueID: String) {
        guard entries[issueID]?.startedAt == nil else { return }
        var progress = progress(for: issueID)
        progress.startedAt = now()
        entries[issueID] = progress
    }

    func setPage(_ index: Int, of pageCount: Int, for issueID: String) {
        guard pageCount > 0 else { return }
        var progress = progress(for: issueID)
        progress.currentPageIndex = min(max(index, 0), pageCount - 1)
        entries[issueID] = progress
    }

    func complete(_ issueID: String) {
        var progress = progress(for: issueID)
        guard progress.completedAt == nil else { return }
        progress.completedAt = now()
        entries[issueID] = progress
    }

    func recordLearned(_ learned: Bool, for issueID: String) {
        var progress = progress(for: issueID)
        progress.learnedSomethingNew = learned
        entries[issueID] = progress
    }

    func recordQuiz(correct: Int, for issueID: String) {
        var progress = progress(for: issueID)
        progress.quizCorrectCount = correct
        entries[issueID] = progress
    }

    func recordAnswer(_ optionIndex: Int, for issueID: String) {
        var progress = progress(for: issueID)
        progress.questionAnswerIndex = optionIndex
        entries[issueID] = progress
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
