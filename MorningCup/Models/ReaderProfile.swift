import Foundation

/// Onboarding'de sorulan, ilgi alanları dışındaki üç tercih. Seçimin ağırlıklarını belirler;
/// hiçbiri sayının düzenini (2 gelişme, 1 sana göre, 1 merak, 1 kültür) değiştirmez.
nonisolated struct ReaderProfile: Equatable {
    var motivation: ReadingMotivation?
    var newsAppetite: NewsAppetite = .essentials
    var surprise: SurpriseLevel = .balanced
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
        case .stayInformed: String(localized: "Gündemin nabzını tutan")
        case .understand: String(localized: "Nasıl işlediğini soran")
        case .wonder: String(localized: "Merak peşinde koşan")
        case .everyday: String(localized: "Hayatın içinden okuyan")
        }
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
    /// Okur geçtiyse `nil`.
    var motivation: String?
    var interests: [String]
    var newsAppetite: String
    var surprise: String

    enum CodingKeys: String, CodingKey {
        case motivation
        case interests
        case newsAppetite = "news_appetite"
        case surprise
    }

    init(interests: Set<Interest>, profile: ReaderProfile) {
        motivation = profile.motivation?.rawValue
        self.interests = interests.map(\.rawValue).sorted()
        newsAppetite = profile.newsAppetite.rawValue
        surprise = profile.surprise.rawValue
    }

    /// Okur geçtiyse de anahtar yazılır (`null`), böylece sunucu "geçti"yi eksik veriden ayırır.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(motivation, forKey: .motivation)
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
