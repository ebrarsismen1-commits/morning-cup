import Foundation

/// Okurun konulara öğrenilmiş eğilimi: açık geri bildirim, kayıtlar, vurgular ve okuma davranışı tek bir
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
        /// Cümle vurgulamak, okurun bir yazıda yaptığı en bilinçli iştir; aynı yazıdan günde bir kez sayılır.
        var highlighted = 0.75
        /// O günkü vurgulardan birine not eklendiyse vurgunun üstüne.
        var noted = 0.25
        var halfLifeDays = 21.0
        /// Seçilmemiş bir konunun öneri olarak gösterilmesi için gereken eğilim.
        var suggestionThreshold = 1.5
        /// Keşif yerlerindeki okuma sonuçlarının sürpriz düzeyini en çok bu kadar kaydırır (iki yönde).
        var discoveryAdjustmentLimit = 1.0
        /// Ayar için gereken en az sonuç (bitirilen + hızla geçilen keşif yazısı).
        var discoveryMinimumOutcomes = 3
        /// Keşif sonuçlarının ve "vurguladın" gerekçesinin baktığı süre.
        var recentWindowDays = 30
    }

    var weights = Weights()

    /// Etiket başına sönümlü eğilim; pozitif daha çok, negatif daha az istenen konular.
    func affinity(
        feedback: [FeedbackStore.Entry],
        saved: [SavedItem],
        signals: [InterestSignal],
        highlights: [Highlight] = [],
        now: Date,
        calendar: Calendar = .current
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
        for group in highlightGroups(highlights, calendar: calendar) {
            add(group.tags, weights.highlighted + (group.hasNote ? weights.noted : 0), at: group.day)
        }
        return result
    }

    /// Son `recentWindowDays` günde vurgu yapılan yazıların etiketleri; "vurguladın" gerekçesi için.
    func highlightedTags(_ highlights: [Highlight], now: Date, calendar: Calendar = .current) -> Set<String> {
        Set(highlights.lazy.filter { isRecent($0.createdAt, now: now, calendar: calendar) }.flatMap { $0.tags ?? [] })
    }

    /// Okurun sürpriz düzeyine eklenen ayar (−sınır … +sınır): keşif yerlerinde (merak, kültür molası)
    /// ilgi alanlarının ve komşularının dışından gelen yazıların son `recentWindowDays` gündeki akıbeti.
    /// Bitirilenler artırır, hızla geçilenler azaltır; yeterli sonuç yoksa 0. `interests`: seçimde
    /// geçerli ilgi alanları (ilgi alanı seçilmediyse okuma amacının konuları).
    func discoveryAdjustment(signals: [InterestSignal], interests: Set<Interest>, now: Date, calendar: Calendar = .current) -> Double {
        guard !interests.isEmpty else { return 0 }
        let families = Set(interests.map(\.family))
        var finished = 0
        var skipped = 0
        for signal in signals {
            guard let slot = signal.slot.flatMap(StoryKind.init(rawValue:)), Self.discoverySlots.contains(slot),
                  isRecent(signal.at, now: now, calendar: calendar) else { continue }
            let topics = signal.tags.compactMap(Interest.init(rawValue:))
            guard !topics.isEmpty, topics.allSatisfy({ !families.contains($0.family) }) else { continue }
            switch signal.kind {
            case .readThrough: finished += 1
            case .skipped: skipped += 1
            case .deepDive: break
            }
        }
        let outcomes = finished + skipped
        guard outcomes >= weights.discoveryMinimumOutcomes else { return 0 }
        return weights.discoveryAdjustmentLimit * Double(finished - skipped) / Double(outcomes)
    }

    /// Keşif puanının uygulandığı yerler; `IssueComposer.slots` içindeki `discoveryWeight` ile aynı olmalı.
    static let discoverySlots: Set<StoryKind> = [.curiosity, .culture]

    private func isRecent(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day ?? 0
        return days >= 0 && days < weights.recentWindowDays
    }

    /// Vurgular yazı ve gün başına tek sinyalde toplanır: bir yazıda beş cümle vurgulamak beş kat ilgi değildir.
    /// Etiketsiz (bu özellikten önceki) vurgular sayılmaz. Sıra kararlıdır.
    private func highlightGroups(_ highlights: [Highlight], calendar: Calendar) -> [(tags: [String], hasNote: Bool, day: Date)] {
        var groups: [String: (tags: [String], hasNote: Bool, day: Date)] = [:]
        for highlight in highlights {
            guard let tags = highlight.tags, !tags.isEmpty else { continue }
            let day = calendar.startOfDay(for: highlight.createdAt)
            let key = "\(highlight.storyID)|\(day.timeIntervalSince1970)"
            let hasNote = highlight.note != nil || groups[key]?.hasNote == true
            groups[key] = (Array(Set(tags)).sorted(), hasNote, day)
        }
        return groups.keys.sorted().compactMap { groups[$0] }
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
