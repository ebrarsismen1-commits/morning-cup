import Foundation
import Observation

/// Kaydedilen bir story ya da derin okuma. İçeriğin kopyası saklanır; sayı değişse de yeniden okunabilir.
struct SavedItem: Codable, Identifiable, Hashable {
    enum Kind: String, Codable, CaseIterable {
        case story
        case deepDive
    }

    let kind: Kind
    let story: Story
    let savedAt: Date

    var id: String { Self.id(kind: kind, storyID: story.id) }

    static func id(kind: Kind, storyID: String) -> String {
        "\(kind.rawValue)-\(storyID)"
    }
}

@Observable
final class SavedStore {
    private static let key = "saved.v1"

    private let defaults: UserDefaults
    private let now: () -> Date
    private(set) var items: [SavedItem] {
        didSet { persist() }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([SavedItem].self, from: data) {
            items = decoded
        } else {
            items = []
        }
    }

    /// En son kaydedilen en üstte.
    func items(of kind: SavedItem.Kind) -> [SavedItem] {
        items.filter { $0.kind == kind }.sorted { $0.savedAt > $1.savedAt }
    }

    func isSaved(_ storyID: String, kind: SavedItem.Kind = .story) -> Bool {
        items.contains { $0.id == SavedItem.id(kind: kind, storyID: storyID) }
    }

    /// Kaydedilmişse kaldırır, değilse kaydeder. Sonuçta kayıtlı olup olmadığını döndürür.
    @discardableResult
    func toggle(_ story: Story, kind: SavedItem.Kind = .story) -> Bool {
        if isSaved(story.id, kind: kind) {
            remove(SavedItem.id(kind: kind, storyID: story.id))
            return false
        }
        items.append(SavedItem(kind: kind, story: story, savedAt: now()))
        return true
    }

    /// Kaydetmek, "daha fazla"dan daha zayıf bir ilgi işaretidir: etiket başına yarım ağırlık,
    /// geri bildirimdeki gibi zamanla azalır.
    var tagAffinity: [String: Double] {
        let now = now()
        return items.reduce(into: [:]) { result, item in
            let weight = 0.5 * FeedbackStore.decay(since: item.savedAt, now: now)
            for tag in Set(item.story.tags) {
                result[tag, default: 0] += weight
            }
        }
    }

    func remove(_ id: String) {
        items.removeAll { $0.id == id }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
