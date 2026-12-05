import Foundation

/// Okuma serisi: art arda kaç gün bir sayı bitirildi. Bugün henüz okunmadıysa seri dünden sayılır;
/// bugün de okunmazsa yarın sıfırlanır.
struct ReadingStreak: Equatable {
    /// Art arda okunan gün sayısı; seri yoksa 0.
    let days: Int
    /// Bugünün sayısı bitirildi mi. `false` ise seri bugün okunarak sürdürülebilir.
    let includesToday: Bool

    static let none = ReadingStreak(days: 0, includesToday: false)

    init(days: Int, includesToday: Bool) {
        self.days = days
        self.includesToday = includesToday
    }

    /// `completionDates`: sayıların bitirildiği anlar. Gün, okurun takvimine göre sayılır.
    init(completionDates: some Sequence<Date>, today: Date, calendar: Calendar = .current) {
        let readDays = Set(completionDates.map { calendar.startOfDay(for: $0) })
        let todayStart = calendar.startOfDay(for: today)
        let includesToday = readDays.contains(todayStart)
        var day = includesToday ? todayStart : calendar.date(byAdding: .day, value: -1, to: todayStart)
        var count = 0
        while let current = day, readDays.contains(current) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: current)
        }
        self.init(days: count, includesToday: includesToday)
    }
}

extension ReadingProgressStore {
    /// Bitirilen sayılardan hesaplanan okuma serisi. Yalnızca kendi gününde bitirilen sayılar sayılır;
    /// arşivden eski bir sayıyı bugün okumak seriyi uzatmaz.
    func streak(on date: Date, calendar: Calendar = .current) -> ReadingStreak {
        let dates = allEntries.compactMap { issueID, progress -> Date? in
            guard let completedAt = progress.completedAt,
                  issueID == "issue-\(IssueDay(completedAt, calendar: calendar).key)" else { return nil }
            return completedAt
        }
        return ReadingStreak(completionDates: dates, today: date, calendar: calendar)
    }
}
