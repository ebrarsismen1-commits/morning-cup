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

    enum AccountState: Equatable {
        /// Sunucu ayarı yok; hesap özelliği kullanılamaz.
        case unavailable
        /// Anonim okur; veriler yalnızca bu cihazda.
        case signedOut
        /// Apple ile giriş yapıldı; veriler hesapla eşitlenir.
        case signedIn
    }

    let preferences: PreferencesStore
    let progress: ReadingProgressStore
    let saved: SavedStore
    let highlights: HighlightStore
    let series: SeriesStore
    let feedback: FeedbackStore
    let dailyIssues: DailyIssueStore
    let interestSignals: InterestSignalStore
    let access: IssueAccessStore
    let subscription: SubscriptionStore
    let reminders: ReminderSettings
    let events: any EventTracking
    private let reminderScheduler: any ReminderScheduling
    private let widget: any WidgetPublishing
    private let poolProvider: any ContentPoolProvider
    private let accountBackend: (any AccountBackend)?
    private let openLanguagesSource: (any OpenLanguagesSource)?
    private let customInterestsUploader: (any CustomInterestsUploading)?
    private let now: () -> Date

    private(set) var account: AccountState
    private(set) var lastSyncedAt: Date?
    private(set) var isSyncing = false

    private(set) var issueState: IssueState = .loading {
        didSet { updateWidget() }
    }
    /// Widget'a dokunulunca Today's Cup okumayı açar; açılınca sıfırlanır.
    var isContinueReadingRequested = false
    /// Sabah hatırlatmasına dokunulunca Bugün sekmesi açılır; açılınca sıfırlanır.
    var isTodayRequested = false
    private var loadedDay: IssueDay?
    /// Gecikme olayı her gün bir kez gönderilir; sayı yeniden denendikçe tekrarlanmaz.
    private var reportedDelayDay: IssueDay?
    private var loadTask: Task<Void, Never>?

    var issue: Issue? {
        if case .ready(let issue) = issueState { return issue }
        return nil
    }

    init(
        preferences: PreferencesStore = PreferencesStore(),
        progress: ReadingProgressStore = ReadingProgressStore(),
        saved: SavedStore = SavedStore(),
        highlights: HighlightStore = HighlightStore(),
        series: SeriesStore = SeriesStore(),
        feedback: FeedbackStore = FeedbackStore(),
        dailyIssues: DailyIssueStore = DailyIssueStore(),
        interestSignals: InterestSignalStore = InterestSignalStore(),
        access: IssueAccessStore = IssueAccessStore(),
        subscription: SubscriptionStore = SubscriptionStore(),
        reminders: ReminderSettings = ReminderSettings(),
        reminderScheduler: any ReminderScheduling = UserNotificationScheduler(),
        events: any EventTracking = LocalEventLog(),
        widget: any WidgetPublishing = WidgetCenterPublisher(),
        poolProvider: any ContentPoolProvider = BundledContentPoolProvider(),
        accountBackend: (any AccountBackend)? = nil,
        openLanguagesSource: (any OpenLanguagesSource)? = nil,
        customInterestsUploader: (any CustomInterestsUploading)? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        self.preferences = preferences
        self.progress = progress
        self.saved = saved
        self.highlights = highlights
        self.series = series
        self.feedback = feedback
        self.dailyIssues = dailyIssues
        self.interestSignals = interestSignals
        self.access = access
        self.subscription = subscription
        self.reminders = reminders
        self.reminderScheduler = reminderScheduler
        self.events = events
        self.widget = widget
        self.poolProvider = poolProvider
        self.accountBackend = accountBackend
        self.openLanguagesSource = openLanguagesSource
        self.customInterestsUploader = customInterestsUploader
        self.now = now
        account = Self.accountState(for: accountBackend)
    }

    /// Sunucu ayarı (`Backend.plist`) varsa havuz Supabase'den gelir ve olaylar oraya gönderilir;
    /// yoksa paketteki örnek havuz ve cihazdaki ölçüm kaydı kullanılır.
    static func live() -> AppModel {
        // Birim testleri uygulamanın içinde çalışır; testler sırasında sunucuya bağlanılmaz.
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        guard !isRunningTests else { return AppModel() }
        let model: AppModel
        if let config = BackendConfig.load() {
            let client = SupabaseClient(config: config)
            model = AppModel(
                events: SyncingEventTracker(local: LocalEventLog(), uploader: client),
                poolProvider: RemoteContentPoolProvider(client: client),
                accountBackend: client,
                openLanguagesSource: client,
                customInterestsUploader: client
            )
        } else {
            model = AppModel()
        }
        model.subscription.start()
        return model
    }

    /// "Diğer" ile yazılan ilgi alanlarını kaydeder (premium özelliği) ve sunucuya gönderir.
    /// Değişiklik yarınki sayıdan itibaren seçime yansır; bugünün sayısı aynı kalır.
    func saveCustomInterests(_ labels: [String]) {
        preferences.customInterests = labels
        Task { await uploadCustomInterestsIfNeeded() }
    }

    /// Premium okurun kendi ilgi alanları sunucudakinden farklıysa gönderir (kayıtta ve öne gelince).
    /// Çevrimdışıyken gönderilemeyen liste bir sonraki denemede gider. Editörler haftanın en çok
    /// istenen konularını `custom_interest_requests` ile görür.
    func uploadCustomInterestsIfNeeded() async {
        guard let customInterestsUploader, subscription.isPremium else { return }
        let labels = preferences.customInterests
        let language = preferences.readingLanguage
        let signature = ([language] + labels).joined(separator: "\u{1F}")
        guard preferences.uploadedCustomInterests != signature else { return }
        do {
            try await customInterestsUploader.setCustomInterests(labels, language: language)
            preferences.uploadedCustomInterests = signature
        } catch {
            // Bir sonraki açılışta yeniden denenir.
        }
    }

    /// Okurlara açık dilleri sunucudan alıp cihazda saklar (açılışta ve öne gelince). Sunucuya
    /// ulaşılamazsa son bilinen liste kalır; hiç alınamadıysa yalnızca Türkçe.
    func refreshOpenLanguages() async {
        guard let openLanguagesSource, let languages = try? await openLanguagesSource.openLanguages() else { return }
        AppLocale.storeOpenLanguages(languages)
    }

    /// Okur okuma dilini değiştirdi: bugünün sayısı hemen yeni dilde hazırlanır ve okuma baştan
    /// başlar (yazılar değiştiği için kalınan sayfa anlamını yitirir). Sayı zaten açıldıysa ücretsiz
    /// hak yeniden harcanmaz; gün kimliği aynı kalır.
    func changeReadingLanguage(to language: String) {
        guard preferences.contentLanguage != language else { return }
        let previous = preferences.readingLanguage
        preferences.contentLanguage = language
        guard preferences.readingLanguage != previous else { return }
        let today = IssueDay(now())
        progress.setPage(0, of: 1, for: "issue-\(today.key)")
        loadedDay = nil
        loadTodaysIssue(for: today)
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
                let availability = try await service.todaysIssue(
                    on: day.date,
                    interests: preferences.interests,
                    tagAffinity: learnedAffinity,
                    profile: preferences.profile(isPremium: subscription.isPremium),
                    language: preferences.readingLanguage,
                    readerSeed: preferences.readerSeed,
                    seriesPlan: seriesPlan,
                    discoveryAdjustment: discoveryAdjustment,
                    highlightedTags: InterestModel().highlightedTags(highlights.items, now: now())
                )
                // Widget özeti yeni günün anahtarıyla yazılsın diye gün, durumdan önce güncellenir.
                loadedDay = day
                switch availability {
                case .ready(let issue): issueState = .ready(issue)
                case .delayed(let missing):
                    issueState = .delayed
                    reportDelay(on: day, missing: missing)
                }
            } catch {
                // Aynı günün sayısı zaten açıksa okumayı bölmeden onu korur.
                if loadedDay != day || issue == nil {
                    issueState = .failed(error.localizedDescription)
                }
            }
        }
    }

    /// Editörün görmesi için: o gün hangi yerlerin boş kaldığı `analytics.daily_delays`'te toplanır.
    private func reportDelay(on day: IssueDay, missing: [String]) {
        guard reportedDelayDay != day else { return }
        reportedDelayDay = day
        events.track(.issueDelayed, issueID: "issue-\(day.key)", value: String(missing.joined(separator: ", ").prefix(512)))
    }

    /// Onboarding'in son adımında gösterilen, okurun cevaplarına göre seçilmiş ilk sayı.
    func previewFirstIssue() async -> Issue? {
        let service = IssueService(poolProvider: poolProvider, store: dailyIssues)
        let result = try? await service.preview(
            on: now(),
            interests: preferences.interests,
            tagAffinity: learnedAffinity,
            profile: preferences.profile(isPremium: subscription.isPremium),
            language: preferences.readingLanguage,
            readerSeed: preferences.readerSeed,
            seriesPlan: seriesPlan,
            discoveryAdjustment: discoveryAdjustment,
            highlightedTags: InterestModel().highlightedTags(highlights.items, now: now())
        )
        if case .ready(let issue) = result { return issue }
        return nil
    }

    /// Bu haftanın özeti: bitirilen sayılar, okunan yazılar, öne çıkan konular.
    var weeklyRecap: WeeklyRecap {
        WeeklyRecap(progress: progress.allEntries, signals: interestSignals.signals, streak: readingStreak, now: now())
    }

    /// Pazar günü, okunacak bir özet varsa Bugün ekranı özeti öne çıkarır.
    var isWeeklyRecapFeatured: Bool {
        IssueAccessStore.weekCalendar.component(.weekday, from: now()) == 1 && !weeklyRecap.isEmpty
    }

    // MARK: - Geçmiş sayılar

    /// Bugünden önceki sayıların kayıtları, en yenisi başta (en çok `DailyIssueStore.retainedDays` gün).
    var pastIssueRecords: [IssueRecord] {
        let today = IssueDay(now()).key
        return dailyIssues.allRecords.values
            .filter { $0.dayKey < today }
            .sorted { $0.dayKey > $1.dayKey }
    }

    /// Arşivden bir sayıyı okumaya açar (Premium). Ücretsiz hak harcanmaz; sayı açılamazsa `nil`.
    func openPastIssue(_ record: IssueRecord) async -> Issue? {
        let service = IssueService(poolProvider: poolProvider, store: dailyIssues)
        guard let issue = try? await service.pastIssue(for: record) else { return nil }
        progress.start(issue.id)
        return issue
    }

    /// Onboarding'in sonunda deneme teklifi sunulsun mu: Premium olmayan okura, cihazda bir kez.
    var shouldOfferTrialAfterOnboarding: Bool {
        !subscription.isPremium && !preferences.hasSeenTrialOffer
    }

    /// Onboarding'in son adımı: cevaplar ölçüme yazılır, Bugün ekranı açılır.
    func completeOnboarding() {
        guard !preferences.hasCompletedOnboarding else { return }
        let answers = OnboardingAnswers(interests: preferences.interests, profile: preferences.profile)
        events.track(.onboardingCompleted, value: answers.eventValue)
        preferences.hasCompletedOnboarding = true
    }

    /// Art arda okunan gün sayısı; Bugün ekranında ve widget'ta gösterilir.
    var readingStreak: ReadingStreak {
        progress.streak(on: now())
    }

    /// Widget'taki özeti sayının ve okuma ilerlemesinin son haline getirir.
    func updateWidget() {
        let progress = issue.map { self.progress.progress(for: $0.id) } ?? IssueProgress()
        let snapshot = WidgetSnapshot(
            state: issueState,
            progress: progress,
            day: loadedDay ?? IssueDay(now()),
            streakDays: readingStreak.days
        )
        guard let snapshot else { return }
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

    // MARK: - Hesap

    private static func accountState(for backend: (any AccountBackend)?) -> AccountState {
        guard let backend else { return .unavailable }
        guard let session = backend.currentSession, !session.isAnonymous else { return .signedOut }
        return .signedIn
    }

    /// Apple ile giriş: oturum hesaba geçer, cihazdaki veriler hesaptakilerle birleştirilir.
    func signInWithApple(idToken: String, nonce: String) async throws {
        guard let accountBackend else { return }
        try await accountBackend.signInWithApple(idToken: idToken, nonce: nonce)
        account = Self.accountState(for: accountBackend)
        await syncAccount()
    }

    /// Cihazdaki durumu hesaptakiyle birleştirir ve her iki tarafa yazar. Bağlantı yoksa sessizce
    /// bir sonraki fırsata bırakır; okuma hiç beklemez.
    func syncAccount() async {
        guard let accountBackend else { return }
        // Yenileme anahtarı geçersiz kaldıysa oturum anonime düşmüş olabilir.
        account = Self.accountState(for: accountBackend)
        guard account == .signedIn, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            let local = readerStateDocument()
            let merged = try await accountBackend.fetchReaderState().map { local.merged(with: $0) } ?? local
            apply(merged)
            try await accountBackend.saveReaderState(merged)
            lastSyncedAt = now()
        } catch {
            backendLog.notice("Hesap eşitlemesi ertelendi: \(error.localizedDescription)")
        }
    }

    /// Önce son değişiklikler hesaba yazılır, sonra çıkılır ve cihazdaki okur verisi silinir.
    func signOut() async {
        guard let accountBackend else { return }
        await syncAccount()
        await accountBackend.signOut()
        resetLocalData()
        account = Self.accountState(for: accountBackend)
    }

    /// Hesabı ve sunucudaki tüm okur verisini kalıcı olarak siler; cihazdaki veriler de silinir.
    /// `appleAuthorizationCode`: silmeden hemen önce Apple ile yeniden doğrulamadan alınan kod;
    /// sunucu onunla Apple bağlantısını iptal eder.
    func deleteAccount(appleAuthorizationCode: String?) async throws {
        guard let accountBackend else { return }
        try await accountBackend.deleteAccount(appleAuthorizationCode: appleAuthorizationCode)
        resetLocalData()
        account = Self.accountState(for: accountBackend)
    }

    func readerStateDocument() -> ReaderStateDocument {
        var document = ReaderStateDocument()
        if let updatedAt = preferences.updatedAt {
            document.preferences = ReaderStateDocument.Preferences(
                interests: preferences.interests.map(\.rawValue).sorted(),
                motivation: preferences.motivation?.rawValue,
                newsAppetite: preferences.newsAppetite.rawValue,
                surprise: preferences.surprise.rawValue,
                hasCompletedOnboarding: preferences.hasCompletedOnboarding,
                updatedAt: updatedAt,
                contentLanguage: preferences.contentLanguage,
                motivations: ReadingMotivation.sorted(preferences.motivations).map(\.rawValue),
                customInterests: preferences.customInterests
            )
        }
        if let updatedAt = saved.updatedAt {
            document.saved = .init(value: saved.items, updatedAt: updatedAt)
        }
        if let updatedAt = highlights.updatedAt {
            document.highlights = .init(value: highlights.items, updatedAt: updatedAt)
        }
        if let updatedAt = series.updatedAt {
            document.series = .init(value: series.state, updatedAt: updatedAt)
        }
        if let updatedAt = feedback.updatedAt {
            document.feedback = .init(value: feedback.entriesByStory, updatedAt: updatedAt)
        }
        document.progress = progress.allEntries
        document.issues = dailyIssues.allRecords
        document.readStoryIDs = dailyIssues.readStoryIDs.sorted()
        document.unlocks = access.allUnlocks
        document.signals = interestSignals.signals
        return document
    }

    private func apply(_ document: ReaderStateDocument) {
        let today = IssueDay(now())
        let todaysRecord = dailyIssues.record(for: today)
        if let preferences = document.preferences, preferences != readerStateDocument().preferences {
            self.preferences.applySynced(preferences)
        }
        if let saved = document.saved { self.saved.applySynced(saved.value, updatedAt: saved.updatedAt) }
        if let highlights = document.highlights { self.highlights.applySynced(highlights.value, updatedAt: highlights.updatedAt) }
        if let series = document.series { self.series.applySynced(series.value, updatedAt: series.updatedAt) }
        if let feedback = document.feedback { self.feedback.applySynced(feedback.value, updatedAt: feedback.updatedAt) }
        progress.replaceAll(document.progress)
        dailyIssues.replaceAll(records: document.issues, readStoryIDs: Set(document.readStoryIDs))
        access.replaceAll(document.unlocks)
        interestSignals.replaceAll(document.signals)
        // Başka cihazda bugün için başka bir sayı oluşturulduysa o açılır.
        if dailyIssues.record(for: today) != todaysRecord {
            loadedDay = nil
            loadTodaysIssueIfNeeded()
        }
    }

    private func resetLocalData() {
        preferences.reset()
        saved.reset()
        highlights.reset()
        series.reset()
        feedback.clear()
        progress.replaceAll([:])
        dailyIssues.replaceAll(records: [:], readStoryIDs: [])
        access.replaceAll([:])
        interestSignals.reset()
        reminders.reset()
        Task { await scheduleReminders() }
        loadedDay = nil
        issueState = .loading
        lastSyncedAt = nil
    }

    // MARK: - Sabah hatırlatması

    static let reminderTitle = String(localized: "Günaydın")
    static let reminderBody = String(localized: "Bugünün sayısı hazır. 7–10 dakikada okunur.")

    /// Uygulama öne geldiğinde ve sayı bitince: izin durumu okunur, önümüzdeki sabahlar yeniden kurulur.
    func refreshReminders() async {
        reminders.authorization = await reminderScheduler.authorization()
        await scheduleReminders()
    }

    /// Gerekirse izin ister ve hatırlatmayı açar. İzin verilmezse kapalı kalır ve `false` döner.
    @discardableResult
    func enableReminder() async -> Bool {
        var status = await reminderScheduler.authorization()
        if status == .notDetermined {
            status = await reminderScheduler.requestAuthorization() ? .allowed : .denied
        }
        reminders.authorization = status
        reminders.wasOffered = true
        guard status == .allowed else { return false }
        if !reminders.isEnabled {
            reminders.isEnabled = true
            events.track(.reminderChanged, value: reminders.timeText)
        }
        await scheduleReminders()
        return true
    }

    func disableReminder() async {
        reminders.wasOffered = true
        if reminders.isEnabled {
            reminders.isEnabled = false
            events.track(.reminderChanged, value: "off")
        }
        await scheduleReminders()
    }

    func setReminderTime(_ date: Date) async {
        let before = reminders.minutesAfterMidnight
        reminders.setTime(from: date)
        guard reminders.minutesAfterMidnight != before else { return }
        if reminders.isEnabled { events.track(.reminderChanged, value: reminders.timeText) }
        await scheduleReminders()
    }

    /// Hatırlatmaya dokunuldu: Bugün ekranı açılır. Sayı kendiliğinden başlatılmaz, ücretsiz hak harcanmaz.
    func openTodayFromReminder() {
        events.track(.reminderOpened, issueID: "issue-\(IssueDay(now()).key)")
        isTodayRequested = true
        loadTodaysIssueIfNeeded()
    }

    /// Hatırlatma kurulacak sabahlar: bugünün sayısı bittiyse bugün, ücretsiz hakkı bitmiş haftaların
    /// sabahları atlanır (o sabah okunacak yeni sayı yoktur).
    func reminderDates() -> [Date] {
        let today = IssueDay(now())
        let todaysProgress = progress.progress(for: "issue-\(today.key)")
        let isPremium = subscription.isPremium
        return MorningReminderPlanner().fireDates(after: now(), hour: reminders.hour, minute: reminders.minute) { day in
            let isToday = IssueDay(day) == today
            if isToday, todaysProgress.isCompleted { return true }
            if isPremium { return false }
            // Bugünün sayısına başlandıysa hakkı zaten harcandı; okumaya devam edebilir.
            if isToday, todaysProgress.isStarted { return false }
            return access.remainingFreeIssues(on: day) == 0
        }
    }

    private func scheduleReminders() async {
        let planner = MorningReminderPlanner()
        let dates = reminders.isEnabled && reminders.authorization == .allowed ? reminderDates() : []
        await reminderScheduler.replaceReminders(
            at: dates,
            identifiers: dates.map(planner.identifier(for:)),
            title: Self.reminderTitle,
            body: Self.reminderBody
        )
    }

    // MARK: - Öğrenilmiş ilgi

    /// Geri bildirim, kayıtlar, vurgular ve okuma davranışından gelen, zamanla sönen etiket eğilimi.
    var learnedAffinity: [String: Double] {
        InterestModel().affinity(
            feedback: feedback.allEntries,
            saved: saved.items,
            signals: interestSignals.signals,
            highlights: highlights.items,
            now: now()
        )
    }

    /// Keşif yazılarını bitirme ya da hızla geçme alışkanlığından gelen sürpriz ayarı. İlgi alanı
    /// seçilmediyse seçimdeki gibi okuma amacının konuları esas alınır.
    var discoveryAdjustment: Double {
        let interests = preferences.interests.isEmpty
            ? preferences.profile(isPremium: subscription.isPremium).favoredTopics
            : preferences.interests
        return InterestModel().discoveryAdjustment(signals: interestSignals.signals, interests: interests, now: now())
    }

    /// Okurun seçmediği ama okurken ilgilendiği konular; Profil'de eklenmesi önerilir.
    var suggestedInterests: [Interest] {
        InterestModel().suggestions(from: learnedAffinity, excluding: preferences.interests)
    }

    func addInterest(_ interest: Interest) {
        preferences.interests.insert(interest)
    }

    /// Story sayfasından ayrılırken: okuma süresinin %60'ı kadar kalındıysa okunmuş, 8 saniyeden az kalındıysa geçilmiş sayılır.
    func recordReading(_ story: Story, seconds: TimeInterval) {
        if seconds >= max(20, Double(story.readingSeconds) * 0.6) {
            interestSignals.record(.readThrough, for: story)
        } else if seconds < 8 {
            interestSignals.record(.skipped, for: story)
        }
    }

    func recordDeepDive(_ story: Story) {
        interestSignals.record(.deepDive, for: story)
    }

    // MARK: - Mini seriler

    /// Seri sayfasından açılan bölümden çıkılırken: sonuna kadar okunduysa okundu sayılır ve ilgi sinyali olur.
    /// Kısa bakışlar olumsuz sinyal sayılmaz; okur yalnızca göz atıyor olabilir.
    func finishEpisode(_ story: Story, seconds: TimeInterval) {
        guard seconds >= max(20, Double(story.readingSeconds) * 0.6) else { return }
        interestSignals.record(.readThrough, for: story)
        markRead(story)
    }

    /// Sayı hazırlanırken süren seri; yoksa `nil`.
    var seriesPlan: SeriesPlan? {
        guard let id = series.activeSeriesID else { return nil }
        return SeriesPlan(seriesID: id, nextPosition: series.nextPosition(for: id), isPremium: subscription.isPremium)
    }

    /// Okurun okuma dilinde sunulabilen seriler.
    func seriesCatalog() async throws -> [SeriesOverview] {
        let language = preferences.readingLanguage
        return try await poolProvider.pool(for: IssueDay(now()), language: language).availableSeries.map { $0.stamped(language: language) }
    }

    func seriesOverview(id: String) async throws -> SeriesOverview? {
        let language = preferences.readingLanguage
        return try await poolProvider.pool(for: IssueDay(now()), language: language).seriesOverview(id: id)?.stamped(language: language)
    }

    /// Bölümü okuyabilir mi: ilk bölüm herkese açık, devamı Premium. Okur ancak sıradaki bölüme kadar okur.
    func canRead(episode position: Int, of seriesID: String) -> Bool {
        position <= series.nextPosition(for: seriesID) && (subscription.isPremium || position <= Series.freeEpisodes)
    }

    /// Seriye başlar. Bölümler yarından itibaren "Sana göre" yerine sayıya girer; ilk bölüm seri
    /// sayfasından hemen okunabilir. Bugünün sayısı değişmez.
    func startSeries(_ id: String) {
        series.start(id)
    }

    func leaveSeries() {
        series.leave()
    }

    // MARK: - Ücretsiz haklar

    /// Başlanmış bir sayı her zaman açılır; böylece güncellemeden önce başlanan sayılar da kilitlenmez.
    func access(to issue: Issue) -> IssueAccess {
        if progress.progress(for: issue.id).isStarted { return .open }
        return access.access(toIssue: issue.id, on: issue.date, isPremium: subscription.isPremium)
    }

    var remainingFreeIssuesThisWeek: Int {
        access.remainingFreeIssues(on: now())
    }

    /// Sayıyı okumaya açar. İlk başlangıçta gerekiyorsa ücretsiz hak harcanır;
    /// hak kalmadıysa `false` döner ve sayı başlatılmaz.
    func beginReading(_ issue: Issue) -> Bool {
        if progress.progress(for: issue.id).isStarted { return true }
        let isPremium = subscription.isPremium
        guard access.unlock(issue.id, on: issue.date, isPremium: isPremium) else { return false }
        progress.start(issue.id)
        events.track(.issueStarted, issueID: issue.id, value: isPremium ? "premium" : "free")
        return true
    }

    // MARK: - Ölçüm kaydeden eylemler

    /// Yazı okundu; seri bölümüyse serideki ilerleme de ilerler.
    func markRead(_ story: Story) {
        dailyIssues.markRead(story.id)
        guard let ref = story.series, ref.isValid, series.progress(for: ref.id) != nil else { return }
        Task {
            guard let overview = try? await seriesOverview(id: ref.id) else { return }
            series.markFinished(seriesID: ref.id, position: ref.position, episodeCount: overview.episodeCount)
        }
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
