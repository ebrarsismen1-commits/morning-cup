import Foundation

/// Haftalık özet: pazartesiden bugüne bitirilen sayılar, okunan yazılar, öne çıkan konular ve seri.
/// Yalnızca cihazdaki okuma kayıtlarından hesaplanır; içerik havuzuna ya da sunucuya gerek yoktur.
struct WeeklyRecap: Equatable {
    /// Haftanın ilk günü (pazartesi), gün başı.
    let weekStart: Date
    let issuesCompleted: Int
    /// Sonuna kadar okunan yazılar.
    let storiesRead: Int
    /// En çok okunan konular, en çoktan aza; en fazla üç.
    let topInterests: [Interest]
    let streakDays: Int

    /// Bu hafta henüz okuma yok.
    var isEmpty: Bool { issuesCompleted == 0 && storiesRead == 0 }

    init(
        progress: [String: IssueProgress],
        signals: [InterestSignal],
        streak: ReadingStreak,
        now: Date,
        calendar: Calendar = IssueAccessStore.weekCalendar
    ) {
        let week = calendar.dateInterval(of: .weekOfYear, for: now) ?? DateInterval(start: calendar.startOfDay(for: now), duration: 7 * 86_400)
        weekStart = week.start
        issuesCompleted = progress.values.filter { $0.completedAt.map(week.contains) ?? false }.count

        let read = signals.filter { $0.kind == .readThrough && week.contains($0.at) }
        storiesRead = read.count

        // Derin okuma da ilgi gösterir; hızla geçilen yazılar sayılmaz.
        var counts: [Interest: Int] = [:]
        for signal in signals where signal.kind != .skipped && week.contains(signal.at) {
            for interest in signal.tags.compactMap(Interest.init(rawValue:)) {
                counts[interest, default: 0] += 1
            }
        }
        // Eşitlikte konuların sabit sırası korunur; özet her açılışta aynı görünür.
        let order = Dictionary(uniqueKeysWithValues: Interest.allCases.enumerated().map { ($1, $0) })
        topInterests = counts
            .sorted { $0.value != $1.value ? $0.value > $1.value : order[$0.key, default: 0] < order[$1.key, default: 0] }
            .prefix(3)
            .map(\.key)
        streakDays = streak.days
    }
}
