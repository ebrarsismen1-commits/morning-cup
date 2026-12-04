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
    case sports
    case philosophy
    // Kültür
    case culture
    case history
    case arts
    case books
    case music
    case film

    var id: String { rawValue }

    var title: String {
        switch self {
        case .world: String(localized: "Dünya")
        case .economy: String(localized: "Ekonomi ve para")
        case .business: String(localized: "İş ve girişim")
        case .technology: String(localized: "Teknoloji")
        case .ai: String(localized: "Yapay zekâ")
        case .science: String(localized: "Bilim")
        case .space: String(localized: "Uzay")
        case .nature: String(localized: "Doğa ve hayvanlar")
        case .environment: String(localized: "İklim ve çevre")
        case .health: String(localized: "Sağlık")
        case .psychology: String(localized: "Psikoloji")
        case .lifestyle: String(localized: "Gündelik hayat")
        case .food: String(localized: "Yeme içme")
        case .travel: String(localized: "Seyahat ve şehirler")
        case .sports: String(localized: "Spor")
        case .philosophy: String(localized: "Felsefe ve fikirler")
        case .culture: String(localized: "Kültür")
        case .history: String(localized: "Tarih")
        case .arts: String(localized: "Sanat ve tasarım")
        case .books: String(localized: "Kitaplar")
        case .music: String(localized: "Müzik")
        case .film: String(localized: "Sinema ve dizi")
        }
    }

    var family: InterestFamily {
        switch self {
        case .world, .economy, .business: .currentAffairs
        case .technology, .ai, .science, .space: .techAndScience
        case .nature, .environment, .health: .natureAndBody
        case .psychology, .lifestyle, .food, .travel, .sports, .philosophy: .mindAndLife
        case .culture, .history, .arts, .books, .music, .film: .culture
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
        case .currentAffairs: String(localized: "Gündem")
        case .techAndScience: String(localized: "Teknoloji ve bilim")
        case .natureAndBody: String(localized: "Doğa ve beden")
        case .mindAndLife: String(localized: "Zihin ve gündelik hayat")
        case .culture: String(localized: "Kültür")
        }
    }

    var interests: [Interest] {
        Interest.allCases.filter { $0.family == self }
    }
}
