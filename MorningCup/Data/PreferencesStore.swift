import Foundation
import Observation

/// Onboarding durumu ve ilgi alanları. Cihazda saklanır; hesap senkronu Faz 2+.
@Observable
final class PreferencesStore {
    private enum Key {
        static let interests = "preferences.interests"
        static let hasCompletedOnboarding = "preferences.hasCompletedOnboarding"
    }

    private let defaults: UserDefaults

    var interests: Set<Interest> {
        didSet { defaults.set(interests.map(\.rawValue).sorted(), forKey: Key.interests) }
    }

    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let raw = defaults.stringArray(forKey: Key.interests) ?? []
        interests = Set(raw.compactMap(Interest.init(rawValue:)))
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
    }
}
