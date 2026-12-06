import Foundation
import Testing
@testable import MorningCup

// Onboarding ölçümü, yayın gecikmesi olayı, "Bu yazı neden karşımda?" ve sabah hatırlatması.

private func makeDefaults() -> UserDefaults {
    let suite = "test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

private func entry(_ id: String, _ kind: StoryKind, tags: [String], evergreen: Bool = false) -> PoolStory {
    PoolStory(
        status: .approved,
        isEvergreen: evergreen,
        story: Story(
            id: id, kind: kind, title: id, whatHappened: "Ne oldu.", context: "Bağlam.", whyItMatters: "Neden önemli.", keyIdea: "Fikir.",
            sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
            tags: tags, readingSeconds: 90, imageName: nil, deepDive: nil
        )
    )
}

private let pool = ContentPool(
    stories: [
        entry("dev-a", .development, tags: ["world"]),
        entry("dev-b", .development, tags: ["health"], evergreen: true),
        entry("int-space", .interest, tags: ["space"]),
        entry("int-food", .interest, tags: ["food"]),
        entry("cur-science", .curiosity, tags: ["science"]),
        entry("cur-nature", .curiosity, tags: ["nature"]),
        entry("cul-books", .culture, tags: ["books"]),
    ],
    todayILearned: [PoolTodayILearned(
        id: "til", status: .approved, isEvergreen: true,
        item: TodayILearned(title: "Kısa bilgi", text: "Metin.", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
    )],
    questions: [QuestionTemplate(id: "q", status: .approved, prompt: "Soru?", detail: nil, readingSeconds: 40)]
)

private struct FixedPool: ContentPoolProvider {
    let pool: ContentPool
    func pool(for day: IssueDay, language: String) async throws -> ContentPool { pool }
}

/// Yerel saatle sabit tarih; 2026-10-21 çarşamba.
private func date(_ dayOfMonth: Int, hour: Int, minute: Int = 0) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: dayOfMonth, hour: hour, minute: minute))!
}

// MARK: - Onboarding ölçümü

struct OnboardingMeasurementTests {
    @Test func answersAreEncodedWithStableKeys() {
        let answers = OnboardingAnswers(
            interests: [.space, .ai],
            profile: ReaderProfile(motivation: .wonder, newsAppetite: .light, surprise: .adventurous)
        )
        #expect(answers.eventValue == #"{"interests":["ai","space"],"motivation":"wonder","motivations":["wonder"],"news_appetite":"light","surprise":"adventurous"}"#)
    }

    @Test func skippedMotivationIsSentAsNull() {
        let answers = OnboardingAnswers(interests: [], profile: ReaderProfile())
        #expect(answers.eventValue == #"{"interests":[],"motivation":null,"motivations":[],"news_appetite":"essentials","surprise":"balanced"}"#)
    }

    @Test func allInterestsFitInAnEventValue() {
        let answers = OnboardingAnswers(interests: Set(Interest.allCases), profile: ReaderProfile(motivations: Set(ReadingMotivation.allCases)))
        #expect(answers.eventValue.count <= 512)
    }

    @Test func completingOnboardingRecordsTheAnswersOnce() {
        let defaults = makeDefaults()
        let events = LocalEventLog(defaults: defaults)
        let model = AppModel(preferences: PreferencesStore(defaults: defaults), events: events, widget: NoWidget())
        model.preferences.interests = [.history]
        model.preferences.motivations = [.understand]

        model.completeOnboarding()
        model.completeOnboarding()

        #expect(model.preferences.hasCompletedOnboarding)
        let recorded = events.events.filter { $0.name == .onboardingCompleted }
        #expect(recorded.count == 1)
        #expect(recorded.first?.value?.contains(#""interests":["history"]"#) == true)
        #expect(recorded.first?.value?.contains(#""motivation":"understand""#) == true)
    }
}

// MARK: - Yayın gecikmesi

struct IssueDelayReportingTests {
    @Test func delayedIssueNamesTheEmptySlots() async throws {
        let thin = ContentPool(stories: pool.stories.filter { $0.story.kind != .culture }, todayILearned: pool.todayILearned, questions: [])
        let service = IssueService(poolProvider: FixedPool(pool: thin), store: DailyIssueStore(defaults: makeDefaults()))
        let result = try await service.todaysIssue(on: date(21, hour: 9), interests: [], tagAffinity: [:])
        #expect(result == .delayed(missing: [StoryKind.culture.reportName, "Günün sorusu"]))
    }

    @Test func delayIsReportedOncePerDay() async throws {
        let defaults = makeDefaults()
        let events = LocalEventLog(defaults: defaults)
        let thin = ContentPool(stories: pool.stories.filter { $0.story.kind != .culture }, todayILearned: pool.todayILearned, questions: pool.questions)
        let model = AppModel(
            preferences: PreferencesStore(defaults: defaults),
            dailyIssues: DailyIssueStore(defaults: defaults),
            events: events,
            widget: NoWidget(),
            poolProvider: FixedPool(pool: thin),
            now: { date(21, hour: 9) }
        )

        for _ in 0..<2 {
            model.retryLoading()
            try await waitUntil { model.issueState == .delayed }
        }

        let delays = events.events.filter { $0.name == .issueDelayed }
        #expect(delays.count == 1)
        #expect(delays.first?.value == StoryKind.culture.reportName)
        #expect(delays.first?.issueID == "issue-\(IssueDay(date(21, hour: 9)).key)")
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<200 where !condition() {
            try await Task.sleep(for: .milliseconds(10))
        }
        // Yükleme bitip sonraki deneme serbest kalsın.
        try await Task.sleep(for: .milliseconds(50))
    }
}

// MARK: - "Bu yazı neden karşımda?"

struct SelectionReasonsTests {
    private let day = IssueDay(date(21, hour: 9))

    private func compose(_ context: SelectionContext) throws -> IssueRecord {
        guard case .composed(let record) = IssueComposer().compose(from: pool, context: context) else {
            throw CancellationError()
        }
        return record
    }

    @Test func everySelectedStoryHasReasons() throws {
        let record = try compose(SelectionContext(day: day, interests: [.space]))
        #expect(Set(record.reasons?.keys.map { $0 } ?? []) == Set(record.storyIDs))
    }

    @Test func interestMatchIsNamed() throws {
        let record = try compose(SelectionContext(day: day, interests: [.space]))
        let reasons = try #require(record.reasons?["int-space"])
        #expect(reasons.interests == ["space"])
        #expect(!reasons.isColdStart)
        #expect(reasons.explanation.first == "Seçtiğin ilgi alanlarından: Uzay.")
    }

    @Test func neighbourMatchIsNamedWhenThereIsNoDirectMatch() throws {
        // Uzay seçen okur için bilim, aynı ailedendir (komşu).
        let record = try compose(SelectionContext(day: day, interests: [.space]))
        let curiosity = try #require(record.storyIDs.first { $0.hasPrefix("cur-") })
        let reasons = try #require(record.reasons?[curiosity])
        #expect(curiosity == "cur-science")
        #expect(reasons.interests.isEmpty)
        #expect(reasons.adjacent == ["science"])
    }

    @Test func coldStartIsExplainedThroughMotivation() throws {
        let profile = ReaderProfile(motivation: .understand)
        let record = try compose(SelectionContext(day: day, profile: profile))
        let reasons = try #require(record.reasons?["int-space"])
        #expect(reasons.isColdStart)
        #expect(reasons.motivation == ReadingMotivation.understand.rawValue)
        #expect(reasons.explanation.first?.hasPrefix("Henüz ilgi alanı seçmedin") == true)
    }

    @Test func learnedTopicsComeFromPositiveAffinityOnly() throws {
        let record = try compose(SelectionContext(day: day, tagAffinity: ["food": 2, "space": -1]))
        let reasons = try #require(record.reasons?["int-food"])
        #expect(reasons.learned == ["food"])
        #expect(record.reasons?["int-space"] == nil)
    }

    @Test func dayBoundAndEvergreenDevelopmentsAreTold() throws {
        let record = try compose(SelectionContext(day: day))
        #expect(record.reasons?["dev-a"]?.isDayBound == true)
        #expect(record.reasons?["dev-b"]?.isDayBound == false)
    }

    @Test func storyWithoutPersonalReasonSaysSo() {
        let reasons = SelectionReasons(kind: .culture)
        #expect(!reasons.isPersonal)
        #expect(reasons.explanation.last == "Bugünün havuzunda bu yere senin için en uygun aday buydu.")
    }

    @Test func resolvedIssueCarriesTheRecordedReasons() throws {
        let record = try compose(SelectionContext(day: day, interests: [.space]))
        let issue = try #require(IssueComposer().resolve(record, in: pool, day: day))
        #expect(issue.reasons == record.reasons)
    }

    @Test func recordsFromBeforeReasonsStillDecode() throws {
        let json = #"{"dayKey":"2026-10-21","storyIDs":["a"],"tilID":"t","questionID":"q","composedAt":0}"#
        let record = try JSONDecoder().decode(IssueRecord.self, from: Data(json.utf8))
        #expect(record.reasons == nil)
    }

    @Test func reasonsWithUnknownOrMissingFieldsDecode() throws {
        let json = #"{"kind":"curiosity","interests":["someday-topic"],"newField":true}"#
        let reasons = try JSONDecoder().decode(SelectionReasons.self, from: Data(json.utf8))
        #expect(reasons.kind == .curiosity)
        #expect(!reasons.isDayBound)
        // Bilinmeyen konu cümleye girmez.
        #expect(!reasons.explanation.contains { $0.contains("someday-topic") })
    }

    @Test func listsReadNaturally() {
        #expect(SelectionReasons.list(["Uzay"]) == "Uzay")
        #expect(SelectionReasons.list(["Uzay", "Bilim"]) == "Uzay ve Bilim")
        #expect(SelectionReasons.list(["Uzay", "Bilim", "Tarih"]) == "Uzay, Bilim ve Tarih")
    }
}

// MARK: - Sabah hatırlatması

private final class FakeScheduler: ReminderScheduling {
    var status: ReminderAuthorization
    var grants: Bool
    private(set) var scheduled: [Date] = []
    private(set) var identifiers: [String] = []
    private(set) var requestCount = 0

    init(status: ReminderAuthorization = .notDetermined, grants: Bool = true) {
        self.status = status
        self.grants = grants
    }

    func authorization() async -> ReminderAuthorization { status }

    func requestAuthorization() async -> Bool {
        requestCount += 1
        status = grants ? .allowed : .denied
        return grants
    }

    func replaceReminders(at dates: [Date], identifiers: [String], title: String, body: String) async {
        scheduled = dates
        self.identifiers = identifiers
    }
}

struct MorningReminderTests {
    private func makeModel(
        now: Date,
        scheduler: FakeScheduler = FakeScheduler(),
        defaults: UserDefaults = makeDefaults()
    ) -> (AppModel, LocalEventLog) {
        let events = LocalEventLog(defaults: defaults)
        let model = AppModel(
            progress: ReadingProgressStore(defaults: defaults),
            access: IssueAccessStore(defaults: defaults),
            subscription: SubscriptionStore(defaults: defaults),
            reminders: ReminderSettings(defaults: defaults),
            reminderScheduler: scheduler,
            events: events,
            widget: NoWidget(),
            now: { now }
        )
        return (model, events)
    }

    @Test func plannerSkipsAPassedMorningAndCoversAWeek() {
        let planner = MorningReminderPlanner()
        let dates = planner.fireDates(after: date(21, hour: 9), hour: 8, minute: 30) { _ in false }
        #expect(dates.count == 6)
        #expect(dates.first == date(22, hour: 8, minute: 30))
        #expect(planner.identifier(for: dates[0]) == "morning-reminder-2026-10-22")
    }

    @Test func plannerKeepsTodayBeforeTheTime() {
        let dates = MorningReminderPlanner().fireDates(after: date(21, hour: 7), hour: 8, minute: 0) { _ in false }
        #expect(dates.count == 7)
        #expect(dates.first == date(21, hour: 8))
    }

    @Test func enablingAsksOnceAndSchedulesTheWeek() async {
        let scheduler = FakeScheduler()
        let (model, events) = makeModel(now: date(21, hour: 7), scheduler: scheduler)

        #expect(await model.enableReminder())
        #expect(await model.enableReminder())

        #expect(scheduler.requestCount == 1)
        #expect(model.reminders.isEnabled)
        #expect(scheduler.scheduled.count == 7)
        #expect(scheduler.identifiers.first == "morning-reminder-2026-10-21")
        #expect(events.events.filter { $0.name == .reminderChanged }.map(\.value) == ["08:00"])
    }

    @Test func deniedPermissionKeepsTheReminderOff() async {
        let scheduler = FakeScheduler(grants: false)
        let (model, events) = makeModel(now: date(21, hour: 7), scheduler: scheduler)

        #expect(await model.enableReminder() == false)

        #expect(!model.reminders.isEnabled)
        #expect(model.reminders.authorization == .denied)
        #expect(model.reminders.wasOffered)
        #expect(scheduler.scheduled.isEmpty)
        #expect(events.events.filter { $0.name == .reminderChanged }.isEmpty)
    }

    @Test func disablingRemovesEveryReminder() async {
        let scheduler = FakeScheduler(status: .allowed)
        let (model, events) = makeModel(now: date(21, hour: 7), scheduler: scheduler)
        await model.enableReminder()
        await model.disableReminder()

        #expect(scheduler.scheduled.isEmpty)
        #expect(events.events.filter { $0.name == .reminderChanged }.map(\.value) == ["08:00", "off"])
    }

    @Test func changingTheTimeReschedules() async {
        let scheduler = FakeScheduler(status: .allowed)
        let (model, events) = makeModel(now: date(21, hour: 7), scheduler: scheduler)
        await model.enableReminder()
        await model.setReminderTime(date(1, hour: 6, minute: 45))

        #expect(model.reminders.timeText == "06:45")
        #expect(scheduler.scheduled.first == date(22, hour: 6, minute: 45))
        #expect(events.events.filter { $0.name == .reminderChanged }.map(\.value) == ["08:00", "06:45"])
    }

    @Test func finishedTodaySkipsThisMorning() async {
        let scheduler = FakeScheduler(status: .allowed)
        let (model, _) = makeModel(now: date(21, hour: 7), scheduler: scheduler)
        let todayID = "issue-\(IssueDay(date(21, hour: 7)).key)"
        model.progress.start(todayID)
        model.progress.complete(todayID)
        await model.enableReminder()

        #expect(scheduler.scheduled.first == date(22, hour: 8))
    }

    @Test func freeReaderWithoutCreditsIsNotRemindedUntilTheyRenew() async {
        let scheduler = FakeScheduler(status: .allowed)
        let (model, _) = makeModel(now: date(21, hour: 7), scheduler: scheduler)
        for id in ["a", "b", "c"] { model.access.unlock(id, on: date(21, hour: 7), isPremium: false) }
        await model.enableReminder()

        // Çarşamba–pazar atlanır; haklar pazartesi yenilenir.
        #expect(scheduler.scheduled == [date(26, hour: 8), date(27, hour: 8)])
    }

    @Test func premiumReaderIsRemindedEveryMorning() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: "subscription.isPremium")
        let scheduler = FakeScheduler(status: .allowed)
        let (model, _) = makeModel(now: date(21, hour: 7), scheduler: scheduler, defaults: defaults)
        for id in ["a", "b", "c"] { model.access.unlock(id, on: date(21, hour: 7), isPremium: false) }
        await model.enableReminder()

        #expect(scheduler.scheduled.count == 7)
    }

    @Test func revokedPermissionStopsReminders() async {
        let scheduler = FakeScheduler(status: .allowed)
        let (model, _) = makeModel(now: date(21, hour: 7), scheduler: scheduler)
        await model.enableReminder()
        scheduler.status = .denied
        await model.refreshReminders()

        #expect(model.reminders.authorization == .denied)
        #expect(scheduler.scheduled.isEmpty)
    }

    @Test func openingFromAReminderShowsTodayWithoutSpendingACredit() {
        let (model, events) = makeModel(now: date(21, hour: 8))
        model.openTodayFromReminder()

        #expect(model.isTodayRequested)
        #expect(model.remainingFreeIssuesThisWeek == IssueAccessStore.weeklyFreeIssues)
        #expect(events.events.contains { $0.name == .reminderOpened })
    }
}
