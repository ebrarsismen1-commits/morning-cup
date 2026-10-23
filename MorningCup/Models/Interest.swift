import Foundation

/// İlgi alanları aynı zamanda story etiketleridir. Ham değerler kalıcıdır: kullanıcı tercihlerinde,
/// havuzda ve sunucuda saklandıkları için değiştirilmez, yalnızca yenileri eklenir.
enum Interest: String, Codable, CaseIterable, Identifiable, Hashable {
    // Gündem
    case world
    case economy
    case business
    // Teknoloji ve bilim
    case technology
    case ai
    case science
    case space
    // Doğa ve beden
    case nature
    case environment
    case health
    // Zihin ve gündelik hayat
    case psychology
    case lifestyle
    case food
    case travel
    // Kültür
    case culture
    case history
    case arts
    case books

    var id: String { rawValue }

    var title: String {
        switch self {
        case .world: "Dünya"
        case .economy: "Ekonomi ve para"
        case .business: "İş ve girişim"
        case .technology: "Teknoloji"
        case .ai: "Yapay zekâ"
        case .science: "Bilim"
        case .space: "Uzay"
        case .nature: "Doğa ve hayvanlar"
        case .environment: "İklim ve çevre"
        case .health: "Sağlık"
        case .psychology: "Psikoloji"
        case .lifestyle: "Gündelik hayat"
        case .food: "Yeme içme"
        case .travel: "Seyahat ve şehirler"
        case .culture: "Kültür"
        case .history: "Tarih"
        case .arts: "Sanat ve tasarım"
        case .books: "Kitaplar"
        }
    }

    var family: InterestFamily {
        switch self {
        case .world, .economy, .business: .currentAffairs
        case .technology, .ai, .science, .space: .techAndScience
        case .nature, .environment, .health: .natureAndBody
        case .psychology, .lifestyle, .food, .travel: .mindAndLife
        case .culture, .history, .arts, .books: .culture
        }
    }
}

/// Komşu ilgi alanları: aynı ailedeki konular birbirine yakın sayılır. Seçkinin bir kısmı
/// buradan gelir; böylece okur yalnızca zaten bildiği konulara kapanmaz.
enum InterestFamily: String, CaseIterable, Identifiable {
    case currentAffairs
    case techAndScience
    case natureAndBody
    case mindAndLife
    case culture

    var id: String { rawValue }

    var title: String {
        switch self {
        case .currentAffairs: "Gündem"
        case .techAndScience: "Teknoloji ve bilim"
        case .natureAndBody: "Doğa ve beden"
        case .mindAndLife: "Zihin ve gündelik hayat"
        case .culture: "Kültür"
        }
    }

    var interests: [Interest] {
        Interest.allCases.filter { $0.family == self }
    }
}
