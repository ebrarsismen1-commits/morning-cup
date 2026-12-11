import Foundation

/// Bir kullanıcının günlük sayısını oluşturan kayıt. İçeriğin kendisi değil kimlikleri saklanır;
/// böylece editörün düzeltmeleri açık sayılara da yansır.
struct IssueRecord: Codable, Equatable {
    let dayKey: String
    let storyIDs: [String]
    let tilID: String
    let questionID: String
    let composedAt: Date
    /// Story kimliğine göre seçim gerekçeleri ("Bu yazı neden karşımda?"). Bu alan eklenmeden önce
    /// oluşturulan kayıtlarda yoktur.
    var reasons: [String: SelectionReasons]? = nil
    /// Sayının hangi dilin havuzundan seçildiği. Bu alan eklenmeden önceki kayıtlar Türkçedir (`nil`).
    var language: String? = nil
    /// Story kimliğine göre seçildiği andaki etiketler. Bugüne ait bir yazı ertesi günün havuzunda
    /// olmadığı için yorgunluk ve "daha önce gösterilmedi" hesabı etiketleri buradan okur. Bu alan
    /// eklenmeden önceki kayıtlarda yoktur (etiketler o günün havuzunda aranır).
    var tags: [String: [String]]? = nil

    var contentLanguage: String { language ?? AppLocale.sourceLanguage }
}

/// Okura "Bu yazı neden karşımda?" diye gösterilen gerekçeler. Sayı oluşturulurken puan
/// bileşenlerinden (`ScoreBreakdown`) çıkarılır ve kayıtla saklanır: okur sonradan ilgi alanını ya da
/// geri bildirimini değiştirse de yazı, seçildiği anki gerekçeyle açıklanır.
///
/// Konular ve okuma amacı ham değerleriyle saklanır; ileride eklenen ya da kaldırılan bir değer
/// eski kayıtların okunmasını bozmaz. Alanlar eksikse varsayılanla okunur.
struct SelectionReasons: Codable, Hashable {
    var kind: StoryKind
    /// Seçtiğin ilgi alanlarıyla doğrudan eşleşen konular.
    var interests: [String] = []
    /// Doğrudan eşleşme yokken ilgi alanlarınla aynı aileden konular.
    var adjacent: [String] = []
    /// İlgi alanı seçilmediği için eşleşme okuma amacının konularından geldi.
    var isColdStart = false
    /// Konuları okuma amacına uyduysa o amaç.
    var motivation: String?
    /// Okurun "Diğer" ile yazdığı ve bu yazının hazırlandığı ilgi alanı (premium).
    var customInterest: String?
    /// "Her şeyden haberdar olmak isterim" dendiği için gündem konusu öne alındı.
    var followsNews = false
    /// Okurken ilgi gösterilen (öğrenilmiş eğilimi pozitif) etiketler, en güçlüsü önce.
    var learned: [String] = []
    /// İlgi alanlarının ve komşularının dışından, keşif için.
    var isDiscovery = false
    /// Bugüne ait (zamansız olmayan) içerik.
    var isDayBound = false
    /// Okurun yakın zamanda cümle vurguladığı yazıların konuları (öğrenilmiş eğilim katkı verdiyse).
    var highlighted: [String] = []
    /// Yazının konusuna aynı aileden yansıyan öğrenilmiş ilgi: okurun ilgi gösterdiği yakın konular.
    var learnedAdjacent: [String] = []
    /// Son bir ayın sayılarında hiç gösterilmemiş konular (keşif yerlerinde).
    var novel: [String] = []
    /// Okur keşif yazılarını bitirdiği için keşfe daha çok yer açıldı.
    var discoveryEarned = false
    /// Okurun başladığı mini serinin bugünkü bölümü: seri kimliği ve bölüm sırası.
    var seriesID: String?
    var seriesPosition: Int?

    init(kind: StoryKind) {
        self.kind = kind
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(StoryKind.self, forKey: .kind)
        interests = try container.decodeIfPresent([String].self, forKey: .interests) ?? []
        adjacent = try container.decodeIfPresent([String].self, forKey: .adjacent) ?? []
        isColdStart = try container.decodeIfPresent(Bool.self, forKey: .isColdStart) ?? false
        motivation = try container.decodeIfPresent(String.self, forKey: .motivation)
        customInterest = try container.decodeIfPresent(String.self, forKey: .customInterest)
        followsNews = try container.decodeIfPresent(Bool.self, forKey: .followsNews) ?? false
        learned = try container.decodeIfPresent([String].self, forKey: .learned) ?? []
        isDiscovery = try container.decodeIfPresent(Bool.self, forKey: .isDiscovery) ?? false
        isDayBound = try container.decodeIfPresent(Bool.self, forKey: .isDayBound) ?? false
        highlighted = try container.decodeIfPresent([String].self, forKey: .highlighted) ?? []
        learnedAdjacent = try container.decodeIfPresent([String].self, forKey: .learnedAdjacent) ?? []
        novel = try container.decodeIfPresent([String].self, forKey: .novel) ?? []
        discoveryEarned = try container.decodeIfPresent(Bool.self, forKey: .discoveryEarned) ?? false
        seriesID = try container.decodeIfPresent(String.self, forKey: .seriesID)
        seriesPosition = try container.decodeIfPresent(Int.self, forKey: .seriesPosition)
    }

    /// Okurun kendi seçimleriyle ya da davranışıyla ilgili bir gerekçe var mı?
    var isPersonal: Bool {
        !interests.isEmpty || !adjacent.isEmpty || motivation != nil || customInterest != nil || followsNews || !learned.isEmpty || isDiscovery
            || seriesID != nil || !learnedAdjacent.isEmpty || !novel.isEmpty || discoveryEarned
    }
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
    /// Okura özgü, cihazda saklanan değer: eşit puanlı adaylar arasındaki seçimi okurdan okura
    /// çeşitlendirir. Boşsa seçim yalnızca güne bağlıdır.
    var readerSeed = ""
    /// Okurun başladığı mini serinin bugünkü bölümü. Havuzda ve okunabilir durumdaysa
    /// "Sana göre" yerine bu girer; yoksa yer her zamanki gibi seçilir.
    var seriesEpisodeID: String? = nil
    /// Son bir ayın sayılarında gösterilmiş etiketler; yeni konu puanı için. `nil`: geçmiş henüz
    /// yetersiz (yeni okur), puan uygulanmaz.
    var seenTags: Set<String>? = nil
    /// Okurun keşif yazılarıyla ne yaptığına göre sürpriz düzeyine eklenen ayar
    /// (`InterestModel.discoveryAdjustment`).
    var discoveryAdjustment = 0.0
    /// Okurun yakın zamanda cümle vurguladığı yazıların etiketleri; yalnızca gerekçe için.
    var highlightedTags: Set<String> = []

    /// Eşitlik bozucunun anahtarı: aynı okur ve gün için her zaman aynı.
    func tieBreakKey(_ id: String) -> String {
        readerSeed.isEmpty ? "\(day.key)|\(id)" : "\(readerSeed)|\(day.key)|\(id)"
    }
}

/// Bir adayın puanının bileşenleri. Toplamı seçimi belirler; bileşenler testte ve
/// "seçkini nasıl yapıyoruz" açıklamasında kullanılır.
struct ScoreBreakdown: Equatable {
    var interest = 0.0
    var adjacent = 0.0
    var motivation = 0.0
    var customInterest = 0.0
    var newsAppetite = 0.0
    var learned = 0.0
    var learnedAdjacent = 0.0
    var discovery = 0.0
    var discoveryLearned = 0.0
    var novelty = 0.0
    var freshness = 0.0
    var fatigue = 0.0
    var alreadyRead = 0.0
    var diversity = 0.0
    var tieBreak = 0.0

    var total: Double {
        interest + adjacent + motivation + customInterest + newsAppetite + learned + learnedAdjacent + discovery + discoveryLearned + novelty + freshness + fatigue + alreadyRead + diversity + tieBreak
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
        /// Okurun kendi yazdığı ilgi alanı için hazırlanmış yazı (`custom:` etiketi); yerin ilgi ağırlığıyla çarpılır.
        var customInterest = 2.0
        var learnedLimit = 3.0
        /// Bir konudaki pozitif öğrenilmiş eğilimin aynı ailedeki diğer konulara yansıyan oranı ve üst sınırı.
        var learnedSpill = 0.25
        var learnedSpillLimit = 1.0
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
        // Seri bölümleri normal yerlerde yarışmaz; yalnızca seriyi okuyan okura girer.
        let approved = pool.stories.filter { ContentQuality.isPublishable($0) && !$0.story.isSeriesEpisode }
        let seriesEpisode = context.seriesEpisodeID
            .flatMap(pool.story(id:))
            .flatMap { ContentQuality.isPublishable($0) && $0.story.isSeriesEpisode ? $0 : nil }
        var selected: [PoolStory] = []
        var reasons: [String: SelectionReasons] = [:]
        var missing: [String] = []

        for slot in Self.slots {
            for _ in 0..<slot.count {
                let selectedIDs = Set(selected.map(\.id))
                let selectedTags = Set(selected.flatMap(\.story.tags))
                if slot.kind == .interest, let seriesEpisode, !selectedIDs.contains(seriesEpisode.id) {
                    var reason = SelectionReasons(kind: slot.kind)
                    reason.seriesID = seriesEpisode.story.series?.id
                    reason.seriesPosition = seriesEpisode.story.series?.position
                    reasons[seriesEpisode.id] = reason
                    selected.append(seriesEpisode)
                    continue
                }
                let best = approved
                    .filter { $0.story.kind == slot.kind && !selectedIDs.contains($0.id) }
                    .max { score($0, slot: slot, context: context, selectedTags: selectedTags) < score($1, slot: slot, context: context, selectedTags: selectedTags) }
                if let best {
                    reasons[best.id] = self.reasons(for: best, slot: slot, context: context, selectedTags: selectedTags)
                    selected.append(best)
                } else {
                    missing.append(slot.kind.reportName)
                }
            }
        }

        let til = pick(pool.todayILearned.filter(ContentQuality.isPublishable), context: context) { $0.id } freshness: { $0.isEvergreen ? 0 : 1 }
        let question = pick(pool.questions.filter { $0.status == .approved }, context: context) { $0.id } freshness: { _ in 0 }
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
            composedAt: now(),
            reasons: reasons,
            tags: Dictionary(selected.map { ($0.id, $0.story.tags) }) { first, _ in first }
        ))
    }

    /// Kaydı güncel havuzla sayıya çevirir: düzeltmeler uygulanır, yayından kaldırılan story'ler çıkarılır.
    /// Hiç story kalmazsa `nil` döner.
    func resolve(_ record: IssueRecord, in pool: ContentPool, day: IssueDay) -> Issue? {
        let stories = record.storyIDs
            .compactMap { pool.story(id: $0) }
            .filter { $0.status != .withdrawn }
            .map { entry in
                var story = pool.withSeriesTitle(entry.story)
                story.language = record.contentLanguage
                return story
            }
        guard !stories.isEmpty,
              let tilEntry = pool.til(id: record.tilID), tilEntry.status != .withdrawn,
              let template = pool.question(id: record.questionID), template.status != .withdrawn else { return nil }

        var til = tilEntry.item
        til.language = record.contentLanguage
        let question = DailyQuestion(
            prompt: template.prompt,
            detail: template.detail,
            options: stories.map(\.title),
            readingSeconds: template.readingSeconds,
            language: record.contentLanguage
        )
        return Issue(
            id: "issue-\(record.dayKey)",
            date: day.date,
            title: "Today’s Cup · \(record.dayKey)",
            stories: stories,
            todayILearned: til,
            question: question,
            reasons: record.reasons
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
        let interests = isColdStart ? profile.favoredTopics : context.interests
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
            // Okur keşif yazılarını bitiriyorsa keşfe yer açılır, hızla geçiyorsa daralır.
            result.discoveryLearned = context.discoveryAdjustment * slot.discoveryWeight
        }

        // Yeni konu: son bir ayda hiç gösterilmemiş bir konu, yalnızca keşif yerlerinde.
        if !novelTopics(topics, context: context).isEmpty {
            result.novelty = profile.surprise.noveltyWeight * slot.discoveryWeight
        }

        if !profile.motivations.isEmpty {
            result.motivation = Double(min(topics.intersection(profile.favoredTopics).count, 2)) * weights.motivation
        }
        if matchedCustomInterest(tags: tags, profile: profile) != nil {
            result.customInterest = weights.customInterest * slot.interestWeight
        }
        if !topics.isDisjoint(with: NewsAppetite.hardNewsTopics) {
            result.newsAppetite = profile.newsAppetite.hardNewsWeight
        }

        // Öğrenilmiş eğilim: okurun ne dediği ve ne yaptığı.
        let affinity = tags.reduce(0.0) { $0 + (context.tagAffinity[$1] ?? 0) }
        result.learned = min(max(affinity, -weights.learnedLimit), weights.learnedLimit)

        // Aile yayılımı: yakın konularda gösterilen ilgi bu yazıya da biraz yansır (yalnızca pozitif).
        let spill = learnedNeighbours(of: topics, context: context).reduce(0.0) { $0 + $1.value }
        result.learnedAdjacent = min(spill * weights.learnedSpill, weights.learnedSpillLimit)

        result.freshness = entry.isEvergreen ? 0 : weights.freshness

        // Yorgunluk: son günlerde sık gösterilen konu bugün biraz geri çekilir.
        let repeats = tags.reduce(0) { $0 + min(context.recentTagCounts[$1] ?? 0, 3) }
        result.fatigue = max(Double(repeats) * weights.fatigueStep, weights.fatigueLimit)

        if context.readStoryIDs.contains(entry.id) { result.alreadyRead = weights.alreadyRead }

        // Çeşitlilik: aynı sayıda seçilmiş konular ve aileler tekrarlanmasın.
        let selectedFamilies = Set(selectedTags.compactMap(Interest.init(rawValue:)).map(\.family))
        result.diversity = weights.tagOverlap * Double(tags.intersection(selectedTags).count)
            + weights.familyOverlap * Double(families.intersection(selectedFamilies).count)

        // Eşit puanlarda günden güne ve okurdan okura çeşitlilik; aynı okur için aynı gün her zaman aynı sonuç.
        result.tieBreak = Self.stableFraction(context.tieBreakKey(entry.id)) * weights.tieBreak
        return result
    }

    /// Seçimin okunabilir gerekçeleri. Yalnızca puana gerçekten katkı veren bileşenler gerekçe olur,
    /// böylece açıklama seçimle çelişmez.
    func reasons(for entry: PoolStory, slot: Slot, context: SelectionContext, selectedTags: Set<String>) -> SelectionReasons {
        let score = breakdown(entry, slot: slot, context: context, selectedTags: selectedTags)
        let topics = entry.story.tags.compactMap(Interest.init(rawValue:))
        let isColdStart = context.interests.isEmpty
        let interests = isColdStart ? context.profile.favoredTopics : context.interests
        let interestFamilies = Set(interests.map(\.family))
        var result = SelectionReasons(kind: entry.story.kind)

        if score.interest > 0 {
            result.interests = topics.filter(interests.contains).map(\.rawValue)
            result.isColdStart = isColdStart
        }
        if score.adjacent > 0 {
            result.adjacent = topics.filter { interestFamilies.contains($0.family) }.map(\.rawValue)
            result.isColdStart = isColdStart
        }
        if score.motivation > 0 {
            // Birden fazla amaç seçildiyse yazının konularına uyan ilki gösterilir.
            result.motivation = ReadingMotivation.sorted(context.profile.motivations)
                .first { !$0.favoredTopics.isDisjoint(with: Set(topics)) }?.rawValue
        }
        if score.customInterest > 0 {
            result.customInterest = matchedCustomInterest(tags: Set(entry.story.tags), profile: context.profile)
        }
        result.followsNews = score.newsAppetite > 0
        if score.learned > 0 {
            result.learned = entry.story.tags
                .filter { (context.tagAffinity[$0] ?? 0) > 0 }
                .sorted { (context.tagAffinity[$0] ?? 0) > (context.tagAffinity[$1] ?? 0) }
                .prefix(2)
                .map { $0 }
        }
        if score.learned > 0 {
            result.highlighted = entry.story.tags.filter { context.highlightedTags.contains($0) && (context.tagAffinity[$0] ?? 0) > 0 }
        }
        if score.learnedAdjacent > 0 {
            result.learnedAdjacent = learnedNeighbours(of: Set(topics), context: context).prefix(2).map(\.topic.rawValue)
        }
        result.isDiscovery = score.discovery > 0
        result.discoveryEarned = score.discoveryLearned > 0
        if score.novelty > 0 {
            result.novel = topics.filter(novelTopics(Set(topics), context: context).contains).map(\.rawValue)
        }
        result.isDayBound = score.freshness > 0
        return result
    }

    /// Yazının konularıyla aynı aileden olup yazıda geçmeyen ve okurun ilgi gösterdiği (öğrenilmiş
    /// eğilimi pozitif) konular, güçlüden zayıfa. Sıra kararlıdır.
    private func learnedNeighbours(of topics: Set<Interest>, context: SelectionContext) -> [(topic: Interest, value: Double)] {
        guard !topics.isEmpty, !context.tagAffinity.isEmpty else { return [] }
        let families = Set(topics.map(\.family))
        return Interest.allCases
            .compactMap { topic -> (topic: Interest, value: Double)? in
                guard families.contains(topic.family), !topics.contains(topic),
                      let value = context.tagAffinity[topic.rawValue], value > 0 else { return nil }
                return (topic, value)
            }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.topic.rawValue < $1.topic.rawValue }
    }

    /// Yazının, okura son bir ayda hiç gösterilmemiş konuları. Geçmiş yetersizse boştur.
    private func novelTopics(_ topics: Set<Interest>, context: SelectionContext) -> Set<Interest> {
        guard let seen = context.seenTags else { return [] }
        return topics.filter { !seen.contains($0.rawValue) }
    }

    /// Okurun kendi ilgi alanlarından, yazının `custom:` etiketiyle eşleşen ilki (okurun yazdığı haliyle).
    private func matchedCustomInterest(tags: Set<String>, profile: ReaderProfile) -> String? {
        guard !profile.customInterests.isEmpty, tags.contains(where: CustomInterest.isCustomTag) else { return nil }
        return profile.customInterests.first { tags.contains(CustomInterest.tag($0)) }
    }

    private func pick<T>(_ items: [T], context: SelectionContext, id: (T) -> String, freshness: (T) -> Double) -> T? {
        items.max { lhs, rhs in
            freshness(lhs) + Self.stableFraction(context.tieBreakKey(id(lhs))) < freshness(rhs) + Self.stableFraction(context.tieBreakKey(id(rhs)))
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
