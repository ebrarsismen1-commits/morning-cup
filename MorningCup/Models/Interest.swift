import Foundation

enum Interest: String, Codable, CaseIterable, Identifiable, Hashable {
    case technology
    case science
    case world
    case culture
    case health
    case economy
    case psychology
    case lifestyle
    case arts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .technology: "Teknoloji"
        case .science: "Bilim"
        case .world: "Dünya"
        case .culture: "Kültür"
        case .health: "Sağlık"
        case .economy: "Ekonomi"
        case .psychology: "Psikoloji"
        case .lifestyle: "Yaşam"
        case .arts: "Sanat"
        }
    }
}
