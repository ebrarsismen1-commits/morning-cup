import Foundation
import Observation

/// Bir sayının açılıp açılamayacağı.
enum IssueAccess: Equatable {
    /// Daha önce açılmış ya da Premium; hak harcamadan açılır.
    case open
    /// Başlanınca bu haftanın ücretsiz haklarından biri harcanır.
    case freeAvailable(remaining: Int)
    /// Bu haftanın ücretsiz hakları bitti; `renewsOn` tarihinde yenilenir.
    case locked(renewsOn: Date)
}

/// Ücretsiz plan: haftada 3 yeni sayı. Hak, yeni bir sayıya ilk kez başlandığında harcanır;
/// tekrar açılış hak harcamaz, açılan sayı sonradan kilitlenmez, kullanılmayan haklar devretmez.
@Observable
final class IssueAccessStore {
    static let weeklyFreeIssues = 3
    /// Bu kadar açılış kaydı saklanır; haftalık sayım için birkaç hafta yeterlidir.
    static let retainedUnlocks = 120

    struct Unlock: Codable, Equatable {
        /// Sayının ait olduğu haftanın ilk günü (`IssueDay.key`).
        let weekKey: String
        /// Ücretsiz hakla mı, Premium ile mi açıldı.
        let usedFreeCredit: Bool
    }

    private static let key = "issueAccess.v1"

    private let defaults: UserDefaults
    private let calendar: Calendar
    /// Sayı kimliği → açılış kaydı.
    private var unlocks: [String: Unlock] {
        didSet { persist() }
    }

    init(defaults: UserDefaults = .standard, calendar: Calendar = IssueAccessStore.weekCalendar) {
        self.defaults = defaults
        self.calendar = calendar
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([String: Unlock].self, from: data) {
            unlocks = decoded
        } else {
            unlocks = [:]
        }
    }

    /// Haftalar pazartesi başlar.
    static var weekCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    func access(toIssue issueID: String, on date: Date, isPremium: Bool) -> IssueAccess {
        if isPremium || unlocks[issueID] != nil { return .open }
        let remaining = remainingFreeIssues(on: date)
        return remaining > 0 ? .freeAvailable(remaining: remaining) : .locked(renewsOn: week(of: date).end)
    }

    func remainingFreeIssues(on date: Date) -> Int {
        let weekKey = week(of: date).key
        let used = unlocks.values.filter { $0.usedFreeCredit && $0.weekKey == weekKey }.count
        return max(Self.weeklyFreeIssues - used, 0)
    }

    /// Sayıyı açar ve gerekiyorsa bir ücretsiz hak harcar. Daha önce açılmış bir sayı için
    /// tekrar hak harcanmaz. Hak kalmadıysa `false` döner ve hiçbir şey kaydedilmez.
    @discardableResult
    func unlock(_ issueID: String, on date: Date, isPremium: Bool) -> Bool {
        if unlocks[issueID] != nil { return true }
        if case .locked = access(toIssue: issueID, on: date, isPremium: isPremium) { return false }

        var updated = unlocks
        updated[issueID] = Unlock(weekKey: week(of: date).key, usedFreeCredit: !isPremium)
        if updated.count > Self.retainedUnlocks {
            let newest = updated.sorted { $0.value.weekKey > $1.value.weekKey }.prefix(Self.retainedUnlocks).map(\.key)
            let keep = Set(newest)
            updated = updated.filter { keep.contains($0.key) }
        }
        unlocks = updated
        return true
    }

    /// Sayı kimliğine göre açılış kayıtları; hesapla eşitlenir, böylece haklar cihaz değişince geri gelmez.
    var allUnlocks: [String: Unlock] { unlocks }

    func replaceAll(_ unlocks: [String: Unlock]) {
        self.unlocks = unlocks
    }

    private func week(of date: Date) -> (key: String, end: Date) {
        let interval = calendar.dateInterval(of: .weekOfYear, for: date) ?? DateInterval(start: date, duration: 7 * 86_400)
        return (IssueDay(interval.start, calendar: calendar).key, interval.end)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(unlocks) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
