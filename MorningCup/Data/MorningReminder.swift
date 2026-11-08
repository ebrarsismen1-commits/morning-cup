import Foundation
import Observation
import UserNotifications

/// Sabah hatırlatmasının ayarı. Yalnızca bu cihazda tutulur: bildirim cihaza özeldir ve her cihazda
/// ayrıca izin istenir, bu yüzden hesapla eşitlenmez.
@Observable
final class ReminderSettings {
    private enum Key {
        static let isEnabled = "reminder.isEnabled"
        static let minutes = "reminder.minutesAfterMidnight"
        static let wasOffered = "reminder.wasOffered"
    }

    /// Varsayılan saat 08:00.
    static let defaultMinutes = 8 * 60

    private let defaults: UserDefaults

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Key.isEnabled) }
    }

    /// Gece yarısından itibaren dakika (08:30 → 510).
    var minutesAfterMidnight: Int {
        didSet { defaults.set(minutesAfterMidnight, forKey: Key.minutes) }
    }

    /// Sayı sonunda hatırlatma önerisi bir kez gösterilir.
    var wasOffered: Bool {
        didSet { defaults.set(wasOffered, forKey: Key.wasOffered) }
    }

    /// Sistemdeki bildirim izni; `AppModel.refreshReminders()` günceller.
    var authorization: ReminderAuthorization = .notDetermined

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: Key.isEnabled)
        let stored = defaults.object(forKey: Key.minutes) as? Int
        minutesAfterMidnight = stored.map { min(max($0, 0), 24 * 60 - 1) } ?? Self.defaultMinutes
        wasOffered = defaults.bool(forKey: Key.wasOffered)
    }

    var hour: Int { minutesAfterMidnight / 60 }
    var minute: Int { minutesAfterMidnight % 60 }

    /// "08:00"; ölçüm olayının değeri ve arayüz için.
    var timeText: String { String(format: "%02d:%02d", hour, minute) }

    /// Saat seçicisi için verilen günün o saati.
    func date(on day: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    func setTime(from date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        minutesAfterMidnight = (parts.hour ?? 8) * 60 + (parts.minute ?? 0)
    }

    func reset() {
        isEnabled = false
        minutesAfterMidnight = Self.defaultMinutes
        wasOffered = false
    }
}

enum ReminderAuthorization: Equatable {
    case notDetermined
    case allowed
    /// Okur bildirimleri kapattı; yalnızca Ayarlar'dan açılabilir.
    case denied
}

/// Hangi sabahlara hatırlatma kurulacağını seçer. Saf ve belirlenimci; testler bununla yapılır.
///
/// Tekrarlayan tek bir bildirim yerine önümüzdeki günler tek tek kurulur; böylece okunmuş bir
/// günün ya da ücretsiz hakkı bitmiş bir haftanın sabahında boşuna hatırlatılmaz. Uygulama her
/// açıldığında liste yenilenir; bir hafta hiç açılmazsa hatırlatmalar kendiliğinden durur.
struct MorningReminderPlanner {
    static let daysAhead = 7
    nonisolated static let identifierPrefix = "morning-reminder-"

    var calendar: Calendar = .current

    /// - Parameter shouldSkip: o günün başlangıcını alır; `true` ise o sabah hatırlatılmaz.
    func fireDates(after now: Date, hour: Int, minute: Int, shouldSkip: (Date) -> Bool) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<Self.daysAhead).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  fire > now,
                  !shouldSkip(day) else { return nil }
            return fire
        }
    }

    func identifier(for date: Date) -> String {
        Self.identifierPrefix + IssueDay(date, calendar: calendar).key
    }
}

/// Bildirim merkezi; testlerde yerine sahte bir kayıt konur.
protocol ReminderScheduling {
    func authorization() async -> ReminderAuthorization
    /// İzin ister; okur izin verirse `true`.
    func requestAuthorization() async -> Bool
    /// Bu uygulamanın kurduğu sabah hatırlatmalarını verilen tarihlerle değiştirir; boş liste hepsini kaldırır.
    func replaceReminders(at dates: [Date], identifiers: [String], title: String, body: String) async
}

struct UserNotificationScheduler: ReminderScheduling {
    private var center: UNUserNotificationCenter { .current() }

    func authorization() async -> ReminderAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .allowed
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func replaceReminders(at dates: [Date], identifiers: [String], title: String, body: String) async {
        let pending = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(MorningReminderPlanner.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)

        for (date, identifier) in zip(dates, identifiers) {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }
}
