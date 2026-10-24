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
    private static let updatedKey = "feedback.updatedAt"

    private let defaults: UserDefaults
    private let now: () -> Date
    private var isApplyingSynced = false
    private var entries: [String: Entry] {
        didSet {
            persist()
            if !isApplyingSynced { updatedAt = now() }
        }
    }
    /// Son yerel değişiklik; cihazlar arası birleştirmede yenisi kazanır.
    private(set) var updatedAt: Date? {
        didSet { defaults.set(updatedAt, forKey: Self.updatedKey) }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        updatedAt = defaults.object(forKey: Self.updatedKey) as? Date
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

    /// Story kimliğine göre geri bildirimler; hesapla eşitlenir.
    var entriesByStory: [String: Entry] { entries }

    /// Hesaptan gelen geri bildirimler; yerel değişiklik sayılmaz.
    func applySynced(_ entries: [String: Entry], updatedAt: Date?) {
        isApplyingSynced = true
        self.entries = entries
        self.updatedAt = updatedAt
        isApplyingSynced = false
    }

    var moreCount: Int { entries.values.filter { $0.signal == .more }.count }
    var lessCount: Int { entries.values.filter { $0.signal == .less }.count }

    /// Tüm geri bildirimleri siler; seçim yalnızca profil ve ilgi alanlarına göre yapılır.
    func reset() {
        entries = [:]
    }

    /// Çıkışta ve hesap silinince: hiçbir iz bırakmadan boşaltır.
    func clear() {
        applySynced([:], updatedAt: nil)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
