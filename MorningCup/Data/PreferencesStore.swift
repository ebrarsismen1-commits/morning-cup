import Foundation
import Observation

/// Onboarding durumu, ilgi alanları ve okur profili. Cihazda saklanır; hesap senkronu Faz 2+.
@Observable
final class PreferencesStore {
    private enum Key {
        static let interests = "preferences.interests"
        static let hasCompletedOnboarding = "preferences.hasCompletedOnboarding"
        static let motivation = "preferences.motivation"
        static let newsAppetite = "preferences.newsAppetite"
        static let surprise = "preferences.surprise"
    }

    private let defaults: UserDefaults

    var interests: Set<Interest> {
        didSet { defaults.set(interests.map(\.rawValue).sorted(), forKey: Key.interests) }
    }

    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding) }
    }

    var motivation: ReadingMotivation? {
        didSet { defaults.set(motivation?.rawValue, forKey: Key.motivation) }
    }

    var newsAppetite: NewsAppetite {
        didSet { defaults.set(newsAppetite.rawValue, forKey: Key.newsAppetite) }
    }

    var surprise: SurpriseLevel {
        didSet { defaults.set(surprise.rawValue, forKey: Key.surprise) }
    }

    var profile: ReaderProfile {
        ReaderProfile(motivation: motivation, newsAppetite: newsAppetite, surprise: surprise)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.stringArray(forKey: Key.interests) ?? []
        interests = Set(raw.compactMap(Interest.init(rawValue:)))
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        motivation = defaults.string(forKey: Key.motivation).flatMap(ReadingMotivation.init(rawValue:))
        newsAppetite = defaults.string(forKey: Key.newsAppetite).flatMap(NewsAppetite.init(rawValue:)) ?? .essentials
        surprise = defaults.string(forKey: Key.surprise).flatMap(SurpriseLevel.init(rawValue:)) ?? .balanced
    }
}
