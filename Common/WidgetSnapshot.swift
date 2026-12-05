import Foundation

/// Uygulamanın widget için yazdığı günün sayısı özeti. Uygulama ve widget aynı App Group'u paylaşır;
/// widget içerik havuzuna ya da sunucuya hiç erişmez, yalnızca bu özeti okur.
nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    enum Status: String, Codable, Sendable {
        case ready
        /// Bugün için yeterli onaylı içerik yok; yayın gecikmesi gösterilir.
        case delayed
    }

    /// Takvim günü ("2026-10-13"); `IssueDay.key` ile aynı biçimdedir.
    let dayKey: String
    let status: Status
    var estimatedMinutes = 0
    var pageCount = 0
    /// Okunacak sıradaki sayfanın sırası (0'dan başlar).
    var currentPage = 0
    var isStarted = false
    var isCompleted = false
    /// Sıradaki sayfanın türü ve başlığı; sayı bittiyse ilk story.
    var nextKicker: String?
    var nextTitle: String?
    /// Okuma serisi (art arda okunan gün). Eski özetlerde yoktur.
    var streakDays: Int?

    /// Okunan sayfa oranı (0...1).
    var fractionRead: Double {
        guard pageCount > 0 else { return 0 }
        return isCompleted ? 1 : Double(currentPage) / Double(pageCount)
    }

    static let appGroup = "group.com.ebrarsismen.MorningCup"
    static let widgetKind = "MorningCupWidget"
    /// Widget'a dokununca uygulamada okumaya devam edilir.
    static let continueReadingURL = URL(string: "morningcup://today/continue")!

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }
}

/// Özeti App Group'taki `UserDefaults`'ta saklar. App Group yoksa (ör. imzasız derleme) hiçbir şey yapmaz.
nonisolated struct WidgetSnapshotStore: Sendable {
    private static let key = "widgetSnapshot.v1"

    private let suiteName: String?

    init(suiteName: String? = WidgetSnapshot.appGroup) {
        self.suiteName = suiteName
    }

    private var defaults: UserDefaults? {
        suiteName.flatMap(UserDefaults.init(suiteName:))
    }

    func load() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: Self.key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Kaydedilen özet öncekinden farklıysa `true` döner; widget yalnızca o zaman yenilenir.
    @discardableResult
    func save(_ snapshot: WidgetSnapshot) -> Bool {
        guard let defaults, load() != snapshot,
              let data = try? JSONEncoder().encode(snapshot) else { return false }
        defaults.set(data, forKey: Self.key)
        return true
    }
}
