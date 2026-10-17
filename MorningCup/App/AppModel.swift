import Foundation
import Observation
import UIKit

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
    private let widget: any WidgetPublishing
    private let poolProvider: any ContentPoolProvider
    private let now: () -> Date

    private(set) var issueState: IssueState = .loading {
        didSet { updateWidget() }
    }
    /// Widget'a dokunulunca Today's Cup okumayı açar; açılınca sıfırlanır.
    var isContinueReadingRequested = false
    private var loadedDay: IssueDay?
    private var loadTask: Task<Void, Never>?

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
        widget: any WidgetPublishing = WidgetCenterPublisher(),
        poolProvider: any ContentPoolProvider = BundledContentPoolProvider(),
        now: @escaping () -> Date = Date.init
    ) {
        self.preferences = preferences
        self.progress = progress
        self.saved = saved
        self.feedback = feedback
        self.dailyIssues = dailyIssues
        self.events = events
        self.widget = widget
        self.poolProvider = poolProvider
        self.now = now
    }

    /// Sunucu ayarı (`Backend.plist`) varsa havuz Supabase'den gelir ve olaylar oraya gönderilir;
    /// yoksa paketteki örnek havuz ve cihazdaki ölçüm kaydı kullanılır.
    static func live() -> AppModel {
        // Birim testleri uygulamanın içinde çalışır; testler sırasında sunucuya bağlanılmaz.
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        guard !isRunningTests, let config = BackendConfig.load() else { return AppModel() }
        let client = SupabaseClient(config: config)
        return AppModel(
            events: SyncingEventTracker(local: LocalEventLog(), uploader: client),
            poolProvider: RemoteContentPoolProvider(client: client)
        )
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
        guard loadTask == nil else { return }
        if issue == nil { issueState = .loading }
        loadTask = Task {
            defer { loadTask = nil }
            let service = IssueService(poolProvider: poolProvider, store: dailyIssues)
            do {
                let availability = try await service.todaysIssue(on: day.date, interests: preferences.interests, tagAffinity: tagAffinity)
                // Widget özeti yeni günün anahtarıyla yazılsın diye gün, durumdan önce güncellenir.
                loadedDay = day
                switch availability {
                case .ready(let issue): issueState = .ready(issue)
                case .delayed: issueState = .delayed
                }
            } catch {
                // Aynı günün sayısı zaten açıksa okumayı bölmeden onu korur.
                if loadedDay != day || issue == nil {
                    issueState = .failed(error.localizedDescription)
                }
            }
        }
    }

    /// Seçimde kullanılan okur eğilimi: açık geri bildirim ve kaydedilen içerikler.
    var tagAffinity: [String: Double] {
        feedback.tagAffinity.merging(saved.tagAffinity, uniquingKeysWith: +)
    }

    /// Widget'taki özeti sayının ve okuma ilerlemesinin son haline getirir.
    func updateWidget() {
        let progress = issue.map { self.progress.progress(for: $0.id) } ?? IssueProgress()
        guard let snapshot = WidgetSnapshot(state: issueState, progress: progress, day: loadedDay ?? IssueDay(now())) else { return }
        widget.publish(snapshot)
    }

    /// Widget'tan gelen bağlantı: okumaya kaldığı yerden devam edilir.
    func handle(_ url: URL) {
        guard url.scheme == WidgetSnapshot.continueReadingURL.scheme else { return }
        isContinueReadingRequested = true
        loadTodaysIssueIfNeeded()
    }

    /// Bekleyen ölçüm olaylarını gönderir. Uygulama arka plana geçerken iOS'tan kısa bir süre istenir;
    /// yoksa uygulama askıya alınır ve olaylar bir sonraki açılışa kalır.
    func flushEvents(inBackground: Bool = false) {
        guard let syncing = events as? SyncingEventTracker else { return }
        var backgroundTask = UIBackgroundTaskIdentifier.invalid
        if inBackground {
            backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Olay gönderimi") {
                UIApplication.shared.endBackgroundTask(backgroundTask)
            }
        }
        Task {
            await syncing.flush()
            if backgroundTask != .invalid { UIApplication.shared.endBackgroundTask(backgroundTask) }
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
