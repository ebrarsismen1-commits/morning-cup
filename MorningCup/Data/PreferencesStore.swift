import Foundation
import Observation

/// Onboarding durumu, ilgi alanları ve okur profili. Cihazda saklanır; hesap senkronu Faz 2+.
@Observable
final class PreferencesStore {
    private enum Key {
        static let interests = "preferences.interests"
        static let hasCompletedOnboarding = "preferences.hasCompletedOnboarding"
        /// Eski, tek amaçlı kayıt; yalnızca okunur.
        static let motivation = "preferences.motivation"
        static let motivations = "preferences.motivations"
        static let customInterests = "preferences.customInterests"
        static let uploadedCustomInterests = "preferences.customInterests.uploaded"
        static let newsAppetite = "preferences.newsAppetite"
        static let surprise = "preferences.surprise"
        static let updatedAt = "preferences.updatedAt"
        static let contentLanguage = "preferences.contentLanguage"
        static let readerSeed = "preferences.readerSeed"
        static let hasSeenTrialOffer = "onboarding.trialOfferSeen"
    }

    private let defaults: UserDefaults
    private let now: () -> Date
    private var isApplyingSynced = false

    /// Son yerel değişiklik; cihazlar arası birleştirmede yenisi kazanır.
    private(set) var updatedAt: Date? {
        didSet { defaults.set(updatedAt, forKey: Key.updatedAt) }
    }

    var interests: Set<Interest> {
        didSet {
            defaults.set(interests.map(\.rawValue).sorted(), forKey: Key.interests)
            touch()
        }
    }

    var hasCompletedOnboarding: Bool {
        didSet {
            defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding)
            touch()
        }
    }

    /// Onboarding sonundaki deneme teklifi bu cihazda gösterildi. Teklif herkese bir kez sunulur:
    /// cihaza özeldir, hesapla eşitlenmez ve çıkışta sıfırlanmaz.
    var hasSeenTrialOffer: Bool {
        get {
            access(keyPath: \.hasSeenTrialOffer)
            return defaults.bool(forKey: Key.hasSeenTrialOffer)
        }
        set {
            withMutation(keyPath: \.hasSeenTrialOffer) {
                defaults.set(newValue, forKey: Key.hasSeenTrialOffer)
            }
        }
    }

    /// Okuma amaçları; birden fazla seçilebilir.
    var motivations: Set<ReadingMotivation> {
        didSet {
            defaults.set(ReadingMotivation.sorted(motivations).map(\.rawValue), forKey: Key.motivations)
            defaults.removeObject(forKey: Key.motivation)
            touch()
        }
    }

    /// Seçilen amaçların ilki (profil başlığı için).
    var motivation: ReadingMotivation? { profile.motivation }

    /// "Diğer" ile yazılan kendi ilgi alanları (`CustomInterest`). Premium özelliğidir: kayıtlı kalır ama
    /// sayı seçimine yalnızca premium okurda katılır (`profile(isPremium:)`).
    var customInterests: [String] {
        didSet {
            defaults.set(customInterests, forKey: Key.customInterests)
            touch()
        }
    }

    var newsAppetite: NewsAppetite {
        didSet {
            defaults.set(newsAppetite.rawValue, forKey: Key.newsAppetite)
            touch()
        }
    }

    var surprise: SurpriseLevel {
        didSet {
            defaults.set(surprise.rawValue, forKey: Key.surprise)
            touch()
        }
    }

    /// Okurun seçtiği okuma dili; `nil` ise seçmedi (telefonun diline göre varsayılan kullanılır).
    var contentLanguage: String? {
        didSet {
            defaults.set(contentLanguage, forKey: Key.contentLanguage)
            touch()
        }
    }

    /// Sayının yazılarının dili: okurun seçimi her zaman önce gelir (`AppLocale.readingLanguage`).
    var readingLanguage: String {
        AppLocale.readingLanguage(chosen: contentLanguage)
    }

    /// Bu cihazdaki okura özgü rastgele değer; sayı seçiminde eşit puanlı adayları okurdan okura
    /// çeşitlendirir (`SelectionContext.readerSeed`). Eşitlenmez; ilk istendiğinde oluşturulur.
    var readerSeed: String {
        if let seed = defaults.string(forKey: Key.readerSeed) { return seed }
        let seed = UUID().uuidString
        defaults.set(seed, forKey: Key.readerSeed)
        return seed
    }

    /// Sunucuya en son gönderilen kendi ilgi alanları (dil ve liste). Cihaza özeldir, eşitlenmez.
    var uploadedCustomInterests: String? {
        get { defaults.string(forKey: Key.uploadedCustomInterests) }
        set { defaults.set(newValue, forKey: Key.uploadedCustomInterests) }
    }

    var profile: ReaderProfile {
        ReaderProfile(motivations: motivations, newsAppetite: newsAppetite, surprise: surprise)
    }

    /// Sayı seçiminde kullanılan profil: kendi ilgi alanları yalnızca premium okurda sayılır.
    func profile(isPremium: Bool) -> ReaderProfile {
        var profile = profile
        if isPremium { profile.customInterests = customInterests }
        return profile
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        updatedAt = defaults.object(forKey: Key.updatedAt) as? Date
        // Diğer alanlardan önce: nesne tamamen kurulduktan sonraki atama didSet'i çalıştırıp
        // updatedAt'i "şimdi" yapardı ve hesaptaki tercihler eski sayılırdı.
        contentLanguage = defaults.string(forKey: Key.contentLanguage)
        let raw = defaults.stringArray(forKey: Key.interests) ?? []
        interests = Set(raw.compactMap(Interest.init(rawValue:)))
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        if let raw = defaults.stringArray(forKey: Key.motivations) {
            motivations = Set(raw.compactMap(ReadingMotivation.init(rawValue:)))
        } else {
            motivations = Set([defaults.string(forKey: Key.motivation).flatMap(ReadingMotivation.init(rawValue:))].compactMap { $0 })
        }
        customInterests = defaults.stringArray(forKey: Key.customInterests) ?? []
        newsAppetite = defaults.string(forKey: Key.newsAppetite).flatMap(NewsAppetite.init(rawValue:)) ?? .essentials
        surprise = defaults.string(forKey: Key.surprise).flatMap(SurpriseLevel.init(rawValue:)) ?? .balanced
    }

    /// Hesaptan gelen tercihler; yerel değişiklik sayılmaz.
    func applySynced(_ preferences: ReaderStateDocument.Preferences) {
        isApplyingSynced = true
        interests = Set(preferences.interests.compactMap(Interest.init(rawValue:)))
        let motivationValues = preferences.motivations ?? [preferences.motivation].compactMap { $0 }
        motivations = Set(motivationValues.compactMap(ReadingMotivation.init(rawValue:)))
        customInterests = preferences.customInterests ?? []
        newsAppetite = NewsAppetite(rawValue: preferences.newsAppetite) ?? .essentials
        surprise = SurpriseLevel(rawValue: preferences.surprise) ?? .balanced
        hasCompletedOnboarding = preferences.hasCompletedOnboarding
        contentLanguage = preferences.contentLanguage
        updatedAt = preferences.updatedAt
        isApplyingSynced = false
    }

    /// Çıkışta ve hesap silinince: onboarding baştan başlar.
    func reset() {
        isApplyingSynced = true
        interests = []
        motivations = []
        customInterests = []
        newsAppetite = .essentials
        surprise = .balanced
        hasCompletedOnboarding = false
        contentLanguage = nil
        updatedAt = nil
        isApplyingSynced = false
    }

    private func touch() {
        if !isApplyingSynced { updatedAt = now() }
    }
}
