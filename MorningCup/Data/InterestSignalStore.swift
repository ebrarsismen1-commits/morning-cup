import Foundation
import Observation

/// Okurun açıkça söylemediği ama okurken gösterdiği ilgi: sonuna kadar okumak, hızla geçmek,
/// derin okumayı açmak. "Daha fazla / daha az" ve kayıtlar kendi depolarında tutulur.
struct InterestSignal: Codable, Equatable {
    enum Kind: String, Codable {
        /// Story sayfasında okuma süresinin büyük kısmı kadar kalındı.
        case readThrough
        /// Story sayfasından birkaç saniyede geçildi.
        case skipped
        /// Derin okuma açıldı.
        case deepDive
    }

    let kind: Kind
    let tags: [String]
    let at: Date
    /// Yazının sayıdaki yeri (`StoryKind` ham değeri). Keşif yerlerindeki (merak, kültür molası) okuma
    /// sonuçları sürpriz düzeyini ayarlar (`InterestModel.discoveryAdjustment`). Bu alan eklenmeden
    /// önceki sinyallerde yoktur.
    var slot: String? = nil
}

@Observable
final class InterestSignalStore {
    /// Bu kadar sinyal saklanır; yarı ömür 21 gün olduğu için daha eskilerin etkisi zaten sıfıra yakındır.
    static let retainedSignals = 400

    private static let key = "interestSignals.v1"

    private let defaults: UserDefaults
    private let now: () -> Date
    private(set) var signals: [InterestSignal] {
        didSet { persist() }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([InterestSignal].self, from: data) {
            signals = decoded
        } else {
            signals = []
        }
    }

    func record(_ kind: InterestSignal.Kind, for story: Story) {
        guard !story.tags.isEmpty else { return }
        signals = Array((signals + [InterestSignal(kind: kind, tags: story.tags, at: now(), slot: story.kind.rawValue)]).suffix(Self.retainedSignals))
    }

    func reset() {
        signals = []
    }

    func replaceAll(_ signals: [InterestSignal]) {
        self.signals = Array(signals.suffix(Self.retainedSignals))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(signals) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
