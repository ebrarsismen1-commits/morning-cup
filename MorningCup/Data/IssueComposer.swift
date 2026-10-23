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
    /// Öğrenilmiş eğilim (`InterestModel`): geri bildirim, kayıtlar ve okuma davranışı, zamanla sönümlü.
    var tagAffinity: [String: Double] = [:]
    var readStoryIDs: Set<String> = []
    var profile = ReaderProfile()
    /// Son birkaç günün sayılarında her etiketin kaç kez geçtiği; yorgunluk denetimi için.
    var recentTagCounts: [String: Int] = [:]
}

/// Bir adayın puanının bileşenleri. Toplamı seçimi belirler; bileşenler testte ve
/// "seçkini nasıl yapıyoruz" açıklamasında kullanılır.
struct ScoreBreakdown: Equatable {
    var interest = 0.0
    var adjacent = 0.0
    var motivation = 0.0
    var newsAppetite = 0.0
    var learned = 0.0
    var discovery = 0.0
    var freshness = 0.0
    var fatigue = 0.0
    var alreadyRead = 0.0
    var diversity = 0.0
    var tieBreak = 0.0

    var total: Double {
        interest + adjacent + motivation + newsAppetite + learned + discovery + freshness + fatigue + alreadyRead + diversity + tieBreak
    }
}

enum CompositionResult: Equatable {
    case composed(IssueRecord)
    /// Havuzda onaylı içerik yetmediği için sayı çıkarılamadı; yayın gecikmesi gösterilir.
    case insufficient(missing: [String])
}

/// Ortak havuzdan kişisel sayıyı seçer: 2 önemli gelişme, 1 ilgi alanından konu,
/// 1 gündem dışı merak, 1 kültür molası, Today I Learned ve günün sorusu.
///
/// Akış (ayrıntı: docs/personalization.md): onaylı adaylar → yer türüne göre süzme →
/// her aday için bileşenli puan → yer sırasıyla açgözlü seçim (seçilenlerle çakışma cezası
/// sonraki yerleri etkiler) → kimliklerle kayıt.
struct IssueComposer {
    struct Slot {
        let kind: StoryKind
        let count: Int
        /// İlgi alanı eşleşmesinin bu yerdeki ağırlığı; "Sana göre" yerinde en yüksektir.
        let interestWeight: Double
        /// Keşif puanının bu yerdeki ağırlığı; merak ve kültür molası keşif yerleridir.
        let discoveryWeight: Double
    }

    static let slots: [Slot] = [
        Slot(kind: .development, count: 2, interestWeight: 1, discoveryWeight: 0),
        Slot(kind: .interest, count: 1, interestWeight: 3, discoveryWeight: 0),
        Slot(kind: .curiosity, count: 1, interestWeight: 1.5, discoveryWeight: 1),
        Slot(kind: .culture, count: 1, interestWeight: 1.5, discoveryWeight: 1),
    ]

    /// Puan bileşenlerinin ağırlıkları. Davranışı değiştirmek için yalnızca burası ayarlanır.
    struct Weights {
        var adjacent = 0.75
        var motivation = 0.75
        var learnedLimit = 3.0
        /// İlgi alanı seçmemiş okurda okuma amacının konuları bu oranda ilgi alanı sayılır.
        var coldStart = 0.5
        var freshness = 1.0
        /// Son günlerde gösterilmiş her etiket tekrarı için; toplamı `fatigueLimit` ile sınırlı.
        var fatigueStep = -0.3
        var fatigueLimit = -1.2
        var alreadyRead = -10.0
        var tagOverlap = -1.5
        var familyOverlap = -0.5
        var tieBreak = 0.5
    }

    var weights = Weights()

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
        breakdown(entry, slot: slot, context: context, selectedTags: selectedTags).total
    }

    func breakdown(_ entry: PoolStory, slot: Slot, context: SelectionContext, selectedTags: Set<String>) -> ScoreBreakdown {
        let tags = Set(entry.story.tags)
        let topics = Set(entry.story.tags.compactMap(Interest.init(rawValue:)))
        let families = Set(topics.map(\.family))
        let profile = context.profile
        var result = ScoreBreakdown()

        // Soğuk başlangıç: ilgi alanı seçilmemişse okuma amacının konuları yarım ağırlıkla ilgi alanı sayılır.
        let isColdStart = context.interests.isEmpty
        let interests = isColdStart ? (profile.motivation?.favoredTopics ?? []) : context.interests
        let interestScale = isColdStart ? weights.coldStart : 1
        let interestFamilies = Set(interests.map(\.family))

        // Ana ilgi: seçilen konularla doğrudan eşleşme.
        let direct = topics.intersection(interests)
        result.interest = Double(min(direct.count, 2)) * slot.interestWeight * interestScale

        // Komşu ilgi: doğrudan eşleşme yoksa aynı aileden bir konu.
        if direct.isEmpty, !families.isDisjoint(with: interestFamilies) {
            result.adjacent = weights.adjacent * slot.interestWeight * profile.surprise.adjacentMultiplier * interestScale
        }

        // Keşif: hiçbir ilgi alanına ya da komşusuna dokunmayan story, yalnızca keşif yerlerinde.
        if !interests.isEmpty, direct.isEmpty, families.isDisjoint(with: interestFamilies) {
            result.discovery = profile.surprise.discoveryWeight * slot.discoveryWeight
        }

        if let motivation = profile.motivation {
            result.motivation = Double(min(topics.intersection(motivation.favoredTopics).count, 2)) * weights.motivation
        }
        if !topics.isDisjoint(with: NewsAppetite.hardNewsTopics) {
            result.newsAppetite = profile.newsAppetite.hardNewsWeight
        }

        // Öğrenilmiş eğilim: okurun ne dediği ve ne yaptığı.
        let affinity = tags.reduce(0.0) { $0 + (context.tagAffinity[$1] ?? 0) }
        result.learned = min(max(affinity, -weights.learnedLimit), weights.learnedLimit)

        result.freshness = entry.isEvergreen ? 0 : weights.freshness

        // Yorgunluk: son günlerde sık gösterilen konu bugün biraz geri çekilir.
        let repeats = tags.reduce(0) { $0 + min(context.recentTagCounts[$1] ?? 0, 3) }
        result.fatigue = max(Double(repeats) * weights.fatigueStep, weights.fatigueLimit)

        if context.readStoryIDs.contains(entry.id) { result.alreadyRead = weights.alreadyRead }

        // Çeşitlilik: aynı sayıda seçilmiş konular ve aileler tekrarlanmasın.
        let selectedFamilies = Set(selectedTags.compactMap(Interest.init(rawValue:)).map(\.family))
        result.diversity = weights.tagOverlap * Double(tags.intersection(selectedTags).count)
            + weights.familyOverlap * Double(families.intersection(selectedFamilies).count)

        // Eşit puanlarda günden güne çeşitlilik; aynı gün her zaman aynı sonuç.
        result.tieBreak = Self.stableFraction("\(context.day.key)|\(entry.id)") * weights.tieBreak
        return result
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
