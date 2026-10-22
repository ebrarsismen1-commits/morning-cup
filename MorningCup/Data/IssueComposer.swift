import Foundation

/// Bir kullanıcının günlük sayısını oluşturan kayıt. İçeriğin kendisi değil kimlikleri saklanır;
/// böylece editörün düzeltmeleri açık sayılara da yansır.
struct IssueRecord: Codable, Equatable {
    let dayKey: String
    let storyIDs: [String]
    let tilID: String
    let questionID: String
    let composedAt: Date
}

/// Seçimi etkileyen kullanıcı bilgileri.
struct SelectionContext {
    var day: IssueDay
    var interests: Set<Interest> = []
    /// Etiket başına okur eğilimi: geri bildirimler ve kayıtlar (bkz. `AppModel.tagAffinity`).
    var tagAffinity: [String: Double] = [:]
    var readStoryIDs: Set<String> = []
}

enum CompositionResult: Equatable {
    case composed(IssueRecord)
    /// Havuzda onaylı içerik yetmediği için sayı çıkarılamadı; yayın gecikmesi gösterilir.
    case insufficient(missing: [String])
}

/// Ortak havuzdan kişisel sayıyı seçer: 2 önemli gelişme, 1 ilgi alanından konu,
/// 1 gündem dışı merak, 1 kültür molası, Today I Learned ve günün sorusu.
struct IssueComposer {
    struct Slot {
        let kind: StoryKind
        let count: Int
        /// İlgi alanı eşleşmesinin bu yerdeki ağırlığı; "Sana göre" yerinde en yüksektir.
        let interestWeight: Double
    }

    static let slots: [Slot] = [
        Slot(kind: .development, count: 2, interestWeight: 1),
        Slot(kind: .interest, count: 1, interestWeight: 3),
        Slot(kind: .curiosity, count: 1, interestWeight: 1.5),
        Slot(kind: .culture, count: 1, interestWeight: 1.5),
    ]

    var now: () -> Date = Date.init

    func compose(from pool: ContentPool, context: SelectionContext) -> CompositionResult {
        // Onaylı olsa da kalite kontrolünden geçmeyen (ör. kaynağı bozuk) içerik okura seçilmez.
        let approved = pool.stories.filter(ContentQuality.isPublishable)
        var selected: [PoolStory] = []
        var missing: [String] = []

        for slot in Self.slots {
            for _ in 0..<slot.count {
                let selectedIDs = Set(selected.map(\.id))
                let selectedTags = Set(selected.flatMap(\.story.tags))
                let best = approved
                    .filter { $0.story.kind == slot.kind && !selectedIDs.contains($0.id) }
                    .max { score($0, slot: slot, context: context, selectedTags: selectedTags) < score($1, slot: slot, context: context, selectedTags: selectedTags) }
                if let best {
                    selected.append(best)
                } else {
                    missing.append(slot.kind.label)
                }
            }
        }

        let til = pick(pool.todayILearned.filter(ContentQuality.isPublishable), day: context.day) { $0.id } freshness: { $0.isEvergreen ? 0 : 1 }
        let question = pick(pool.questions.filter { $0.status == .approved }, day: context.day) { $0.id } freshness: { _ in 0 }
        if til == nil { missing.append("Today I Learned") }
        if question == nil { missing.append("Günün sorusu") }

        guard missing.isEmpty, let til, let question else {
            return .insufficient(missing: missing)
        }
        return .composed(IssueRecord(
            dayKey: context.day.key,
            storyIDs: selected.map(\.id),
            tilID: til.id,
            questionID: question.id,
            composedAt: now()
        ))
    }

    /// Kaydı güncel havuzla sayıya çevirir: düzeltmeler uygulanır, yayından kaldırılan story'ler çıkarılır.
    /// Hiç story kalmazsa `nil` döner.
    func resolve(_ record: IssueRecord, in pool: ContentPool, day: IssueDay) -> Issue? {
        let stories = record.storyIDs
            .compactMap { pool.story(id: $0) }
            .filter { $0.status != .withdrawn }
            .map(\.story)
        guard !stories.isEmpty,
              let til = pool.til(id: record.tilID), til.status != .withdrawn,
              let template = pool.question(id: record.questionID), template.status != .withdrawn else { return nil }

        let question = DailyQuestion(
            prompt: template.prompt,
            detail: template.detail,
            options: stories.map(\.title),
            readingSeconds: template.readingSeconds
        )
        return Issue(
            id: "issue-\(record.dayKey)",
            date: day.date,
            title: "Today’s Cup · \(record.dayKey)",
            stories: stories,
            todayILearned: til.item,
            question: question
        )
    }

    // MARK: - Puanlama

    func score(_ entry: PoolStory, slot: Slot, context: SelectionContext, selectedTags: Set<String>) -> Double {
        let tags = Set(entry.story.tags)
        let interestTags = Set(context.interests.map(\.rawValue))

        var score = Double(min(tags.intersection(interestTags).count, 2)) * slot.interestWeight
        let affinity = tags.reduce(0) { $0 + (context.tagAffinity[$1] ?? 0) }
        score += min(max(affinity, -3), 3)
        score += entry.isEvergreen ? 0 : 1
        if context.readStoryIDs.contains(entry.id) { score -= 10 }
        score -= 1.5 * Double(tags.intersection(selectedTags).count)
        // Eşit puanlarda günden güne çeşitlilik; aynı gün her zaman aynı sonuç.
        score += Self.stableFraction("\(context.day.key)|\(entry.id)") * 0.5
        return score
    }

    private func pick<T>(_ items: [T], day: IssueDay, id: (T) -> String, freshness: (T) -> Double) -> T? {
        items.max { lhs, rhs in
            freshness(lhs) + Self.stableFraction("\(day.key)|\(id(lhs))") < freshness(rhs) + Self.stableFraction("\(day.key)|\(id(rhs))")
        }
    }

    /// 0..<1 arası, çalıştırmalar arasında değişmeyen değer (FNV-1a). `hashValue` her açılışta değiştiği için kullanılmaz.
    static func stableFraction(_ text: String) -> Double {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x0000_0100_0000_01B3
        }
        return Double(hash % 10_000) / 10_000
    }
}
