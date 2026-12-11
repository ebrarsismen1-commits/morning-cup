import Foundation

/// Onboarding'de sorulan, ilgi alanları dışındaki üç tercih. Seçimin ağırlıklarını belirler;
/// hiçbiri sayının düzenini (2 gelişme, 1 sana göre, 1 merak, 1 kültür) değiştirmez.
nonisolated struct ReaderProfile: Equatable {
    /// Okurun seçtiği okuma amaçları; birden fazla seçilebilir, hiç seçilmeyebilir.
    var motivations: Set<ReadingMotivation> = []
    var newsAppetite: NewsAppetite = .essentials
    var surprise: SurpriseLevel = .balanced
    /// Premium okurun "Diğer" ile kendi yazdığı ilgi alanları (`CustomInterest`). Premium değilse boştur.
    var customInterests: [String] = []

    init(
        motivations: Set<ReadingMotivation> = [],
        newsAppetite: NewsAppetite = .essentials,
        surprise: SurpriseLevel = .balanced,
        customInterests: [String] = []
    ) {
        self.motivations = motivations
        self.newsAppetite = newsAppetite
        self.surprise = surprise
        self.customInterests = customInterests
    }

    /// Tek amaçlı profil (testler ve eski kayıtlar için).
    init(motivation: ReadingMotivation?, newsAppetite: NewsAppetite = .essentials, surprise: SurpriseLevel = .balanced) {
        self.init(motivations: motivation.map { [$0] } ?? [], newsAppetite: newsAppetite, surprise: surprise)
    }

    /// Seçilen amaçların ilki (`ReadingMotivation.allCases` sırasıyla). Profil başlığında ve tek amaç
    /// bekleyen eski alanlarda (hesap belgesi, `onboarding_completed`) kullanılır.
    var motivation: ReadingMotivation? { ReadingMotivation.sorted(motivations).first }

    /// Seçilen bütün amaçların konuları.
    var favoredTopics: Set<Interest> {
        motivations.reduce(into: []) { $0.formUnion($1.favoredTopics) }
    }
}

/// "Bir şeyi okurken seni en çok ne yakalar?"
nonisolated enum ReadingMotivation: String, Codable, CaseIterable, Identifiable {
    case stayInformed
    case understand
    case wonder
    case everyday

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stayInformed: String(localized: "Dünyada ne olup bittiğini bilmek")
        case .understand: String(localized: "Bir şeyin nasıl işlediğini çözmek")
        case .wonder: String(localized: "Hiç bilmediğim tuhaf bir şey öğrenmek")
        case .everyday: String(localized: "Hayatıma doğrudan dokunan şeyler")
        }
    }

    var detail: String {
        switch self {
        case .stayInformed: String(localized: "Önemli gelişmeler, bağlamıyla.")
        case .understand: String(localized: "Bilim, teknoloji, mekanizmalar.")
        case .wonder: String(localized: "Doğa, tarih, \"bunu bilmiyordum\" anları.")
        case .everyday: String(localized: "Sağlık, para, alışkanlıklar.")
        }
    }

    /// Profilde gösterilen okur tipi.
    var readerType: String {
        switch self {
        case .stayInformed: String(localized: "Güncel Okur")
        case .understand: String(localized: "Analitik Okur")
        case .wonder: String(localized: "Meraklı Okur")
        case .everyday: String(localized: "Pratik Okur")
        }
    }

    /// Seçimi her zaman aynı sırayla (`allCases`) verir.
    static func sorted(_ motivations: Set<ReadingMotivation>) -> [ReadingMotivation] {
        allCases.filter(motivations.contains)
    }

    /// Bu amaçla okuyana daha çok uyan konular.
    var favoredTopics: Set<Interest> {
        switch self {
        case .stayInformed: [.world, .economy, .business, .environment]
        case .understand: [.technology, .ai, .science, .space, .health]
        case .wonder: [.nature, .history, .space, .food, .arts]
        case .everyday: [.health, .psychology, .lifestyle, .economy, .food]
        }
    }
}

/// "Gündemle aran nasıl?"
nonisolated enum NewsAppetite: String, Codable, CaseIterable, Identifiable {
    case everything
    case essentials
    case light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everything: String(localized: "Her şeyden haberdar olmak isterim")
        case .essentials: String(localized: "Önemli olanı bilmem yeter")
        case .light: String(localized: "Gündemden biraz uzak durmak istiyorum")
        }
    }

    var detail: String {
        switch self {
        case .everything: String(localized: "Ekonomi, dünya ve iş haberleri öne çıkar.")
        case .essentials: String(localized: "Gündem dengeli bir yer tutar.")
        case .light: String(localized: "Önemli gelişmeler bilimden, sağlıktan, doğadan seçilir.")
        }
    }

    /// Ağır gündem konularına (dünya, ekonomi, iş) eklenen puan.
    var hardNewsWeight: Double {
        switch self {
        case .everything: 1.5
        case .essentials: 0
        case .light: -2
        }
    }

    static let hardNewsTopics: Set<Interest> = [.world, .economy, .business]
}

/// "Seni ne kadar şaşırtalım?" Ana, komşu ve keşif konularının oranını belirler.
nonisolated enum SurpriseLevel: String, Codable, CaseIterable, Identifiable {
    case familiar
    case balanced
    case adventurous

    var id: String { rawValue }

    var title: String {
        switch self {
        case .familiar: String(localized: "Seçtiğim konularda kalsın")
        case .balanced: String(localized: "Arada yeni şeyler göster")
        case .adventurous: String(localized: "Beni sık sık şaşırt")
        }
    }

    /// Ana ilgi alanı / komşu alan / keşif, yüzde olarak.
    var mix: (core: Int, adjacent: Int, discovery: Int) {
        switch self {
        case .familiar: (85, 10, 5)
        case .balanced: (70, 20, 10)
        case .adventurous: (50, 30, 20)
        }
    }

    var detail: String {
        let mix = mix
        return String(localized: "%\(mix.core) ilgi alanların, %\(mix.adjacent) komşu konular, %\(mix.discovery) keşif.")
    }

    /// Hiçbir ilgi alanına ya da komşusuna dokunmayan story'ye keşif yerlerinde eklenen puan.
    var discoveryWeight: Double {
        switch self {
        case .familiar: -1.5
        case .balanced: 0.5
        case .adventurous: 2
        }
    }

    /// Okura son bir ayda hiç gösterilmemiş bir konuya keşif yerlerinde eklenen puan.
    var noveltyWeight: Double {
        switch self {
        case .familiar: 0
        case .balanced: 0.5
        case .adventurous: 1
        }
    }

    /// Komşu alan eşleşmesinin çarpanı.
    var adjacentMultiplier: Double {
        switch self {
        case .familiar: 0.5
        case .balanced: 1
        case .adventurous: 1.5
        }
    }
}

/// Onboarding'in sonunda sunucuya giden cevaplar (`onboarding_completed` olayının değeri).
/// Pilotta hangi konulara ne kadar içerik hazırlanacağı bu seçimlerin oranına göre belirlenir;
/// `analytics.onboarding_answers` bu JSON'u okur. Alan adları sunucuyla sözleşmedir, değiştirilmez.
nonisolated struct OnboardingAnswers: Codable, Equatable {
    /// Okur geçtiyse `nil`. Birden fazla amaç seçildiyse ilki; hepsi `motivations` alanındadır.
    var motivation: String?
    /// Seçilen bütün okuma amaçları (geçtiyse boş).
    var motivations: [String]
    var interests: [String]
    var newsAppetite: String
    var surprise: String

    enum CodingKeys: String, CodingKey {
        case motivation
        case motivations
        case interests
        case newsAppetite = "news_appetite"
        case surprise
    }

    init(interests: Set<Interest>, profile: ReaderProfile) {
        motivation = profile.motivation?.rawValue
        motivations = ReadingMotivation.sorted(profile.motivations).map(\.rawValue)
        self.interests = interests.map(\.rawValue).sorted()
        newsAppetite = profile.newsAppetite.rawValue
        surprise = profile.surprise.rawValue
    }

    /// Okur geçtiyse de anahtar yazılır (`null`), böylece sunucu "geçti"yi eksik veriden ayırır.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(motivation, forKey: .motivation)
        try container.encode(motivations, forKey: .motivations)
        try container.encode(interests, forKey: .interests)
        try container.encode(newsAppetite, forKey: .newsAppetite)
        try container.encode(surprise, forKey: .surprise)
    }

    /// Olay değeri en çok 512 karakter olabilir; 22 konunun hepsi seçilse de bunun altında kalır.
    var eventValue: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(self) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}
