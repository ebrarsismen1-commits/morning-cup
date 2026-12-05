import Foundation
import Testing
@testable import MorningCup

struct ReadingProgressStoreTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func newIssueStartsAtFirstPage() {
        let store = ReadingProgressStore(defaults: makeDefaults())
        let progress = store.progress(for: "issue")
        #expect(progress.currentPageIndex == 0)
        #expect(!progress.isStarted)
        #expect(!progress.isCompleted)
    }

    @Test func positionSurvivesRelaunch() {
        let defaults = makeDefaults()
        let store = ReadingProgressStore(defaults: defaults)
        store.start("issue")
        store.setPage(4, of: 7, for: "issue")

        let reopened = ReadingProgressStore(defaults: defaults)
        #expect(reopened.progress(for: "issue").currentPageIndex == 4)
        #expect(reopened.progress(for: "issue").isStarted)
    }

    @Test func startIsRecordedOnlyOnce() {
        var clock = Date(timeIntervalSince1970: 0)
        let store = ReadingProgressStore(defaults: makeDefaults(), now: { clock })
        store.start("issue")
        clock = Date(timeIntervalSince1970: 100)
        store.start("issue")
        #expect(store.progress(for: "issue").startedAt == Date(timeIntervalSince1970: 0))
    }

    @Test func pageIndexIsClamped() {
        let store = ReadingProgressStore(defaults: makeDefaults())
        store.setPage(99, of: 7, for: "issue")
        #expect(store.progress(for: "issue").currentPageIndex == 6)
        store.setPage(-3, of: 7, for: "issue")
        #expect(store.progress(for: "issue").currentPageIndex == 0)
    }

    @Test func completionAndLearnedAnswerPersist() {
        let defaults = makeDefaults()
        let store = ReadingProgressStore(defaults: defaults)
        store.complete("issue")
        store.recordLearned(true, for: "issue")

        let reopened = ReadingProgressStore(defaults: defaults)
        #expect(reopened.progress(for: "issue").isCompleted)
        #expect(reopened.progress(for: "issue").learnedSomethingNew == true)
    }

    @Test func questionAnswerPersists() {
        let defaults = makeDefaults()
        let store = ReadingProgressStore(defaults: defaults)
        store.recordAnswer(2, for: "issue")

        let reopened = ReadingProgressStore(defaults: defaults)
        #expect(reopened.progress(for: "issue").questionAnswerIndex == 2)
    }
}

struct ReadingStreakTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    /// Ayın verilen günü, öğlen.
    private func day(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func noCompletedIssuesMeansNoStreak() {
        #expect(ReadingStreak(completionDates: [], today: day(5), calendar: calendar) == .none)
    }

    @Test func consecutiveDaysEndingTodayAreCounted() {
        let streak = ReadingStreak(completionDates: [day(3), day(4), day(5)], today: day(5), calendar: calendar)
        #expect(streak == ReadingStreak(days: 3, includesToday: true))
    }

    @Test func streakSurvivesUntilTodayIsRead() {
        // Bugün henüz okunmadı: dünkü seri korunur, ama bugünü içermez.
        let streak = ReadingStreak(completionDates: [day(3), day(4)], today: day(5, hour: 7), calendar: calendar)
        #expect(streak == ReadingStreak(days: 2, includesToday: false))
    }

    @Test func aMissedDayResetsTheStreak() {
        #expect(ReadingStreak(completionDates: [day(1), day(2), day(3)], today: day(5), calendar: calendar) == .none)
        let restarted = ReadingStreak(completionDates: [day(1), day(2), day(4), day(5)], today: day(5), calendar: calendar)
        #expect(restarted.days == 2)
    }

    @Test func twoIssuesOnTheSameDayCountOnce() {
        let streak = ReadingStreak(completionDates: [day(5, hour: 8), day(5, hour: 22)], today: day(5, hour: 23), calendar: calendar)
        #expect(streak.days == 1)
    }

    @Test func storeDerivesStreakFromCompletedIssues() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        var clock = day(4)
        let store = ReadingProgressStore(defaults: defaults, now: { clock })
        store.complete("issue-2026-12-04")
        clock = day(5)
        store.complete("issue-2026-12-05")
        store.start("issue-2026-12-06")
        #expect(store.streak(on: day(5), calendar: calendar) == ReadingStreak(days: 2, includesToday: true))
        defaults.removePersistentDomain(forName: suite)
    }
}
