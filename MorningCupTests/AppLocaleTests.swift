import Foundation
import Testing
@testable import MorningCup

struct AppLocaleTests {
    @Test func usesTheFirstRealLocalization() {
        #expect(AppLocale.locale(for: ["Base", "de"]).identifier == "de")
        #expect(AppLocale.locale(for: []).identifier == AppLocale.sourceLanguage)
    }

    @Test func brazilianPortugueseInterfaceReadsPortugueseContent() {
        #expect(AppLocale.contentLanguage(for: Locale(identifier: "pt-BR")) == "pt")
    }

    @Test func readersChoiceAlwaysWins() {
        #expect(AppLocale.readingLanguage(chosen: "tr", preferredLanguages: ["en-US"], available: ["tr", "en"]) == "tr")
        #expect(AppLocale.readingLanguage(chosen: "en", preferredLanguages: ["tr-TR"], available: ["tr", "en"]) == "en")
    }

    @Test func defaultIsThePhoneLanguageOnlyIfItsContentIsReady() {
        // Telefonu İngilizce olan okur: İngilizce içerik hazır değilse Türkçe okur, boş havuza düşmez.
        #expect(AppLocale.readingLanguage(chosen: nil, preferredLanguages: ["en-US"], available: ["tr"]) == "tr")
        #expect(AppLocale.readingLanguage(chosen: nil, preferredLanguages: ["en-US"], available: ["tr", "en"]) == "en")
        #expect(AppLocale.readingLanguage(chosen: nil, preferredLanguages: ["pt-BR"], available: ["tr", "pt"]) == "pt")
    }

    @Test func aChoiceThatIsNoLongerAvailableFallsBackToTheDefault() {
        #expect(AppLocale.readingLanguage(chosen: "de", preferredLanguages: ["en-US"], available: ["tr"]) == "tr")
    }

    @Test func withoutTheServerListOnlyTurkishIsOpen() {
        // App Review cihazları genelde İngilizce: açık olmayan bir dilin boş havuzu asla istenmemeli.
        let open = AppLocale.sanitizedOpenLanguages(nil)
        #expect(open == ["tr"])
        #expect(AppLocale.readingLanguage(chosen: nil, preferredLanguages: ["en-US"], available: open) == "tr")
    }

    @Test func serverListIsCleanedAndAlwaysKeepsTurkish() {
        #expect(AppLocale.sanitizedOpenLanguages(["en", "xx", "de"]) == ["tr", "en", "de"])
        #expect(AppLocale.sanitizedOpenLanguages([]) == ["tr"])
    }

    @Test func storedServerListIsRead() {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        AppLocale.storeOpenLanguages(["en", "tr", "bogus"], defaults: defaults)
        #expect(defaults.stringArray(forKey: AppLocale.openLanguagesKey) == ["tr", "en"])
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func unsupportedLanguagesFallBackToTurkishContent() {
        #expect(AppLocale.contentLanguage(for: Locale(identifier: "ru")) == "tr")
    }

    /// `public.content_language` (supabase/migrations/*_content_language.sql) ile aynı diller.
    @Test func contentLanguagesMatchTheDatabase() throws {
        let migrations = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "supabase/migrations/20261123120000_content_language.sql")
        let sql = try String(contentsOf: migrations, encoding: .utf8)
        let domain = try #require(sql.firstMatch(of: /create domain public\.content_language as text\s+check \(value in \(([^)]*)\)\)/))
        let languages = domain.1.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "'")) }
        #expect(languages == AppLocale.contentLanguages)
    }

    @Test func turkishDateLineIsUnchanged() {
        let date = Calendar(identifier: .gregorian).date(from: DateComponents(timeZone: TimeZone(identifier: "Europe/Istanbul"), year: 2026, month: 11, day: 23, hour: 9))!
        let locale = Locale(identifier: "tr")
        let day = date.formatted(.dateTime.day().month(.wide).year().locale(locale))
        let weekday = date.formatted(.dateTime.weekday(.wide).locale(locale))
        #expect("\(day), \(weekday)" == "23 Kasım 2026, Pazartesi")
    }

    /// Yazının üstündeki etiket menü dilinde değil yazının dilinde: menüsü Türkçe olup Almanca okuyan
    /// okur "Wichtige Entwicklung" görür.
    @Test func storyLabelsFollowTheContentLanguage() {
        #expect(StoryKind.development.label(in: "de") == "Wichtige Entwicklung")
        #expect(StoryKind.interest.label(in: "de") == "Für dich")
        #expect(StoryKind.interest.label(in: "pt") == "Para você")
        #expect(StoryKind.development.label(in: "tr") == "Önemli gelişme")
        #expect(IssuePage.question(DailyQuestion(prompt: "?", detail: nil, options: [], readingSeconds: 30, language: "ja")).kicker == "今日の質問")
    }
}
