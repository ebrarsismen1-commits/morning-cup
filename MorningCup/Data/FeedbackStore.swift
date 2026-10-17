import Foundation
import Observation

/// "Daha fazla buna benzer" / "Daha az buna benzer" geri bildirimleri.
/// Etiket bazında toplanır; sonraki sayıların seçiminde kullanılmak üzere saklanır.
@Observable
final class FeedbackStore {
    enum Signal: String, Codable {
        case more
        case less

        var weight: Int { self == .more ? 1 : -1 }
    }

    struct Entry: Codable, Equatable {
        let signal: Signal
        let tags: [String]
        let recordedAt: Date
    }

    private static let key = "feedback.v1"

    private let defaults: UserDefaults
    private let now: () -> Date
    private var entries: [String: Entry] {
        didSet { persist() }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([String: Entry].self, from: data) {
            entries = decoded
        } else {
            entries = [:]
        }
    }

    func signal(for storyID: String) -> Signal? {
        entries[storyID]?.signal
    }

    /// Aynı sinyale tekrar dokunulursa geri bildirim kaldırılır.
    func toggle(_ signal: Signal, for story: Story) {
        if entries[story.id]?.signal == signal {
            entries[story.id] = nil
        } else {
            entries[story.id] = Entry(signal: signal, tags: story.tags, recordedAt: now())
        }
    }

    /// Etiket başına net eğilim: pozitif daha çok, negatif daha az istenen konular.
    /// Eski geri bildirimler zamanla azalır (bkz. `decay`); okurun güncel ilgisi öne çıkar.
    var tagAffinity: [String: Double] {
        let now = now()
        return entries.values.reduce(into: [:]) { result, entry in
            let weight = Double(entry.signal.weight) * Self.decay(since: entry.recordedAt, now: now)
            for tag in entry.tags {
                result[tag, default: 0] += weight
            }
        }
    }

    /// Bu kadar gün önceki sinyal yarı ağırlıkla sayılır.
    static let halfLifeDays = 60.0

    /// Tam gün sayısına göre azalma: aynı gün içinde ağırlık değişmez, böylece seçim gün boyunca sabit kalır.
    static func decay(since date: Date, now: Date, calendar: Calendar = .current) -> Double {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return pow(0.5, Double(max(days, 0)) / halfLifeDays)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
