import Foundation

/// Okurun konulara öğrenilmiş eğilimi: açık geri bildirim, kayıtlar ve okuma davranışı tek bir
/// etiket başı puanda toplanır. Eski sinyaller zamanla söner (yarı ömür 21 gün, tam gün sayısıyla:
/// gün içinde ağırlık değişmez, sayı gün boyu sabit kalır); böylece ilgisi değişen okurun seçkisi de değişir.
struct InterestModel {
    struct Weights {
        var more = 1.0
        var less = -1.5
        /// Kaydetmek "daha fazla"dan zayıf bir işarettir; story ve derin okuma kaydı ayrı ayrı sayılır.
        var saved = 0.5
        var deepDive = 0.5
        var readThrough = 0.3
        var skipped = -0.3
        var halfLifeDays = 21.0
        /// Seçilmemiş bir konunun öneri olarak gösterilmesi için gereken eğilim.
        var suggestionThreshold = 1.5
    }

    var weights = Weights()

    /// Etiket başına sönümlü eğilim; pozitif daha çok, negatif daha az istenen konular.
    func affinity(
        feedback: [FeedbackStore.Entry],
        saved: [SavedItem],
        signals: [InterestSignal],
        now: Date
    ) -> [String: Double] {
        var result: [String: Double] = [:]
        func add(_ tags: [String], _ weight: Double, at date: Date) {
            let value = weight * decay(from: date, to: now)
            for tag in tags { result[tag, default: 0] += value }
        }

        for entry in feedback {
            add(entry.tags, entry.signal == .more ? weights.more : weights.less, at: entry.recordedAt)
        }
        for item in saved {
            add(Array(Set(item.story.tags)), weights.saved, at: item.savedAt)
        }
        for signal in signals {
            let weight = switch signal.kind {
            case .readThrough: weights.readThrough
            case .skipped: weights.skipped
            case .deepDive: weights.deepDive
            }
            add(signal.tags, weight, at: signal.at)
        }
        return result
    }

    /// Okurun seçmediği ama okurken açıkça ilgilendiği konular, güçlüden zayıfa; en çok 3.
    func suggestions(from affinity: [String: Double], excluding interests: Set<Interest>) -> [Interest] {
        var candidates: [(interest: Interest, value: Double)] = []
        for (tag, value) in affinity {
            guard let interest = Interest(rawValue: tag), !interests.contains(interest), value >= weights.suggestionThreshold else { continue }
            candidates.append((interest, value))
        }
        candidates.sort { lhs, rhs in
            lhs.value != rhs.value ? lhs.value > rhs.value : lhs.interest.rawValue < rhs.interest.rawValue
        }
        return candidates.prefix(3).map(\.interest)
    }

    /// 1 bugün, yarı ömür kadar gün önce 0,5. Tam gün sayılır: aynı gün içinde değer değişmez.
    func decay(from date: Date, to now: Date, calendar: Calendar = .current) -> Double {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return pow(0.5, Double(max(days, 0)) / weights.halfLifeDays)
    }
}
