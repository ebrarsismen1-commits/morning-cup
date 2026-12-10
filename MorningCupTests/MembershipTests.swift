import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import MorningCup

private func makeDefaults() -> UserDefaults {
    let suite = "test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

/// İstanbul saatine göre sabit tarih: 2026-10-19 pazartesi, 2026-10-25 pazar.
private func day(_ dayOfMonth: Int, month: Int = 10) -> Date {
    var components = DateComponents(year: 2026, month: month, day: dayOfMonth, hour: 8)
    components.timeZone = TimeZone(identifier: "Europe/Istanbul")
    return Calendar(identifier: .gregorian).date(from: components)!
}

private func makeAccessStore(_ defaults: UserDefaults = makeDefaults()) -> IssueAccessStore {
    var calendar = IssueAccessStore.weekCalendar
    calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
    return IssueAccessStore(defaults: defaults, calendar: calendar)
}

struct IssueAccessStoreTests {
    @Test func freePlanOpensThreeNewIssuesPerWeek() {
        let store = makeAccessStore()
        #expect(store.access(toIssue: "mon", on: day(19), isPremium: false) == .freeAvailable(remaining: 3))
        #expect(store.unlock("mon", on: day(19), isPremium: false))
        #expect(store.unlock("tue", on: day(20), isPremium: false))
        #expect(store.unlock("wed", on: day(21), isPremium: false))

        #expect(store.remainingFreeIssues(on: day(22)) == 0)
        #expect(!store.unlock("thu", on: day(22), isPremium: false))
        guard case .locked(let renewsOn) = store.access(toIssue: "thu", on: day(22), isPremium: false) else {
            Testing.Issue.record("Dördüncü sayı kilitli olmalı")
            return
        }
        // Haklar sonraki pazartesi yenilenir.
        #expect(renewsOn == IssueDay(day(26), calendar: IssueAccessStore.istanbulWeekCalendar).date)
    }

    @Test func reopeningAnIssueDoesNotSpendAnotherCredit() {
        let store = makeAccessStore()
        store.unlock("mon", on: day(19), isPremium: false)
        store.unlock("mon", on: day(19), isPremium: false)
        #expect(store.access(toIssue: "mon", on: day(19), isPremium: false) == .open)
        #expect(store.remainingFreeIssues(on: day(19)) == 2)
    }

    @Test func openedIssueStaysOpenAfterCreditsRunOut() {
        let store = makeAccessStore()
        for (id, date) in [("mon", 19), ("tue", 20), ("wed", 21)] {
            store.unlock(id, on: day(date), isPremium: false)
        }
        #expect(store.access(toIssue: "mon", on: day(19), isPremium: false) == .open)
    }

    @Test func unusedCreditsDoNotRollOver() {
        let store = makeAccessStore()
        store.unlock("sun", on: day(25), isPremium: false)
        #expect(store.remainingFreeIssues(on: day(25)) == 2)
        // Yeni hafta yine üç hakla başlar; önceki haftadan kalan iki hak eklenmez.
        #expect(store.remainingFreeIssues(on: day(26)) == 3)
    }

    @Test func premiumOpensEverythingWithoutSpendingCredits() {
        let store = makeAccessStore()
        for date in 19...25 {
            #expect(store.unlock("d\(date)", on: day(date), isPremium: true))
        }
        #expect(store.remainingFreeIssues(on: day(25)) == 3)
    }

    @Test func issueOpenedWithPremiumStaysOpenAfterSubscriptionEnds() {
        let store = makeAccessStore()
        store.unlock("mon", on: day(19), isPremium: true)
        #expect(store.access(toIssue: "mon", on: day(19), isPremium: false) == .open)
    }

    @Test func creditsSurviveRelaunch() {
        let defaults = makeDefaults()
        makeAccessStore(defaults).unlock("mon", on: day(19), isPremium: false)
        #expect(makeAccessStore(defaults).remainingFreeIssues(on: day(20)) == 2)
    }
}

extension IssueAccessStore {
    fileprivate static var istanbulWeekCalendar: Calendar {
        var calendar = weekCalendar
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }
}

struct IssueGatingTests {
    private func makeModel(defaults: UserDefaults, date: Date) async throws -> (AppModel, MorningCup.Issue) {
        let dailyIssues = DailyIssueStore(defaults: defaults)
        let service = IssueService(poolProvider: BundledContentPoolProvider(), store: dailyIssues)
        guard case .ready(let issue) = try await service.todaysIssue(on: date, interests: [.science], tagAffinity: [:]) else {
            throw CancellationError()
        }
        let model = AppModel(
            preferences: PreferencesStore(defaults: defaults),
            progress: ReadingProgressStore(defaults: defaults),
            saved: SavedStore(defaults: defaults),
            feedback: FeedbackStore(defaults: defaults),
            dailyIssues: dailyIssues,
            access: makeAccessStore(defaults),
            subscription: SubscriptionStore(defaults: defaults),
            events: LocalEventLog(defaults: defaults),
            widget: NoWidget(),
            now: { date }
        )
        return (model, issue)
    }

    @Test func startingSpendsOneCreditAndRecordsThePlan() async throws {
        let defaults = makeDefaults()
        let (model, issue) = try await makeModel(defaults: defaults, date: day(21))
        #expect(model.access(to: issue) == .freeAvailable(remaining: 3))

        #expect(model.beginReading(issue))
        #expect(model.beginReading(issue))
        #expect(model.progress.progress(for: issue.id).isStarted)
        #expect(model.remainingFreeIssuesThisWeek == 2)
        #expect(model.access(to: issue) == .open)
    }

    @Test func lockedIssueIsNotStarted() async throws {
        let defaults = makeDefaults()
        let access = makeAccessStore(defaults)
        for id in ["a", "b", "c"] { access.unlock(id, on: day(21), isPremium: false) }
        let (model, issue) = try await makeModel(defaults: defaults, date: day(21))

        #expect(!model.beginReading(issue))
        #expect(!model.progress.progress(for: issue.id).isStarted)
    }

    @Test func issueStartedBeforeQuotaExistedStaysOpen() async throws {
        let defaults = makeDefaults()
        let access = makeAccessStore(defaults)
        for id in ["a", "b", "c"] { access.unlock(id, on: day(21), isPremium: false) }
        let (model, issue) = try await makeModel(defaults: defaults, date: day(21))
        model.progress.start(issue.id)

        #expect(model.access(to: issue) == .open)
        #expect(model.beginReading(issue))
    }
}

/// Paywall metinleri StoreKit'e gerek duymadan hesaplanır.
struct PaywallTextTests {
    @Test func yearlySavingsAgainstTwelveMonths() {
        #expect(SubscriptionStore.savingsPercent(monthly: Decimal(string: "99.99")!, yearly: Decimal(string: "799.99")!) == 33)
        #expect(SubscriptionStore.savingsPercent(monthly: 10, yearly: 120) == 0)
        #expect(SubscriptionStore.savingsPercent(monthly: 10, yearly: 150) == 0)
        #expect(SubscriptionStore.savingsPercent(monthly: 0, yearly: 100) == 0)
    }

    @Test func trialLengthIsSaidInDays() {
        #expect(SubscriptionStore.durationText(value: 1, unit: .week) == "7 gün")
        #expect(SubscriptionStore.durationText(value: 3, unit: .day) == "3 gün")
        #expect(SubscriptionStore.durationText(value: 1, unit: .month) == "1 ay")
    }
}

/// `MorningCup.storekit` ile App Store'a gitmeden satın alma, süre bitimi ve geri yükleme.
/// StoreKit test oturumu simülatörün StoreKit servisine erişebildiğinde (Xcode'dan çalıştırma) çalışır;
/// komut satırında `TEST_RUNNER_RUN_STOREKIT_TESTS=1` ile açılır.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["RUN_STOREKIT_TESTS"] == "1"))
struct SubscriptionStoreTests {
    private func makeSession() throws -> SKTestSession {
        let session = try SKTestSession(configurationFileNamed: "MorningCup")
        session.disableDialogs = true
        session.clearTransactions()
        return session
    }

    @Test func loadsMonthlyAndYearlyPlansWithTrial() async throws {
        let session = try makeSession()
        defer { withExtendedLifetime(session) {} }
        let store = SubscriptionStore(defaults: makeDefaults())
        await store.loadProducts()
        let plans = try #require(store.plans)
        #expect(plans.monthly.subscription?.subscriptionPeriod.unit == .month)
        #expect(plans.yearly?.subscription?.subscriptionPeriod.unit == .year)
        #expect(plans.all.first?.id == SubscriptionStore.yearlyProductID)
        #expect(plans.isEligibleForTrial)
        #expect(plans.trial(for: plans.monthly)?.period.unit == .week)
        #expect(plans.yearlySavingsPercent == 33)
    }

    @Test func weeklyPlanIsOfferedLastWithoutTrial() async throws {
        let session = try makeSession()
        defer { withExtendedLifetime(session) {} }
        let store = SubscriptionStore(defaults: makeDefaults())
        await store.loadProducts()
        let plans = try #require(store.plans)
        let weekly = try #require(plans.weekly)
        #expect(weekly.subscription?.subscriptionPeriod.unit == .week)
        #expect(plans.all.map(\.id) == [SubscriptionStore.yearlyProductID, SubscriptionStore.monthlyProductID, SubscriptionStore.weeklyProductID])
        #expect(plans.isEligibleForTrial)
        #expect(plans.trial(for: weekly) == nil)
        #expect(try await store.handle(weekly.purchase()) == .purchased)
        #expect(store.isPremium)
    }

    @Test func trialIsOfferedOnlyOnce() async throws {
        let session = try makeSession()
        try await session.buyProduct(identifier: SubscriptionStore.yearlyProductID)
        try session.expireSubscription(productIdentifier: SubscriptionStore.yearlyProductID)

        let store = SubscriptionStore(defaults: makeDefaults())
        await store.loadProducts()
        let plans = try #require(store.plans)
        #expect(!plans.isEligibleForTrial)
        #expect(plans.trial(for: plans.monthly) == nil)
    }

    @Test func yearlyPurchaseUnlocksPremium() async throws {
        let session = try makeSession()
        defer { withExtendedLifetime(session) {} }
        let store = SubscriptionStore(defaults: makeDefaults())
        await store.loadProducts()
        let yearly = try #require(store.plans?.yearly)
        #expect(try await store.handle(yearly.purchase()) == .purchased)
        #expect(store.isPremium)
    }

    @Test func purchaseUnlocksPremiumAndExpiryEndsIt() async throws {
        let session = try makeSession()
        let store = SubscriptionStore(defaults: makeDefaults())
        await store.loadProducts()
        let product = try #require(store.plans?.monthly)

        #expect(try await store.handle(product.purchase()) == .purchased)
        #expect(store.isPremium)

        try session.expireSubscription(productIdentifier: SubscriptionStore.monthlyProductID)
        await store.refreshEntitlements()
        #expect(!store.isPremium)
    }

    @Test func restoreFindsExistingSubscription() async throws {
        let session = try makeSession()
        try await session.buyProduct(identifier: SubscriptionStore.monthlyProductID)

        // Yeni kurulum: cihazda önbellek yok.
        let store = SubscriptionStore(defaults: makeDefaults())
        #expect(!store.isPremium)
        await store.refreshEntitlements()
        #expect(store.isPremium)
    }

    @Test func cachedStatusSurvivesRelaunch() async throws {
        let session = try makeSession()
        defer { withExtendedLifetime(session) {} }
        let defaults = makeDefaults()
        let store = SubscriptionStore(defaults: defaults)
        await store.loadProducts()
        let product = try #require(store.plans?.monthly)
        _ = try await store.handle(product.purchase())

        #expect(SubscriptionStore(defaults: defaults).isPremium)
    }
}
