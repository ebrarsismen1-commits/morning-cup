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

    /// Tarihleriyle birlikte tüm geri bildirimler; öğrenilmiş eğilim hesabında kullanılır.
    var allEntries: [Entry] { Array(entries.values) }

    var moreCount: Int { entries.values.filter { $0.signal == .more }.count }
    var lessCount: Int { entries.values.filter { $0.signal == .less }.count }

    /// Tüm geri bildirimleri siler; seçim yalnızca profil ve ilgi alanlarına göre yapılır.
    func reset() {
        entries = [:]
    }

    /// Etiket başına net eğilim: pozitif daha çok, negatif daha az istenen konular.
    var tagAffinity: [String: Int] {
        entries.values.reduce(into: [:]) { result, entry in
            for tag in entry.tags {
                result[tag, default: 0] += entry.signal.weight
            }
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
