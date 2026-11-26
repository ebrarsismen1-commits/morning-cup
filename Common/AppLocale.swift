import Foundation

/// Uygulamanın dilleri.
///
/// - Menü dili (`current`): uygulamanın gerçekten çevrildiği dillerden biri
///   (`Bundle.preferredLocalizations`). Okur bunu iOS Ayarlar → Morning Cup → Dil'den değiştirir.
///   Tarihler ve büyük harfe çevirme buna göre yapılır; hiçbir yerde dil elle yazılmaz.
/// - Okuma dili (`readingLanguage`): sayıdaki yazıların dili. Menü dilinden bağımsızdır, okur
///   uygulamanın içinden seçer (`PreferencesStore.contentLanguage`). Telefonu İngilizce olan bir Türk
///   okur, İngilizce içerik hazır olmasa bile her gün Türkçe sayısını alır.
nonisolated enum AppLocale {
    /// Uygulamanın kaynak dili; uygulamayla gelen örnek havuz ve eski kayıtlar bu dildedir.
    static let sourceLanguage = "tr"

    /// İçerik yazılan diller. `supabase/migrations/*_content_language.sql` içindeki
    /// `public.content_language` ile aynı olmalı. Portekizce arayüz Brezilya Portekizcesidir (`pt-BR`),
    /// içerik dili kodu `pt`'dir.
    static let contentLanguages = ["tr", "en", "de", "fr", "es", "it", "pt", "nl", "ar", "ja"]

    /// İçeriği hazır olan, okurun seçebileceği diller. Bir dilin en az bir haftalık onaylı içeriği
    /// olunca buraya eklenir. Tek dil varken dil seçimi hiç gösterilmez.
    static let availableContentLanguages = ["tr"]

    static var current: Locale {
        locale(for: Bundle.main.preferredLocalizations)
    }

    /// Okurun seçimi (hâlâ hazırsa) her zaman önce gelir; seçim yoksa telefonun dilinde içerik
    /// hazırsa o dil, değilse Türkçe.
    static func readingLanguage(
        chosen: String?,
        preferredLanguages: [String] = Locale.preferredLanguages,
        available: [String] = availableContentLanguages
    ) -> String {
        if let chosen, available.contains(chosen) { return chosen }
        let phone = preferredLanguages.first.map { contentLanguage(for: Locale(identifier: $0)) }
        if let phone, available.contains(phone) { return phone }
        return sourceLanguage
    }

    /// Dilin kendi adıyla gösterimi: "Türkçe", "English", "Deutsch".
    static func nativeName(of language: String) -> String {
        let locale = Locale(identifier: language)
        return locale.localizedString(forLanguageCode: language)?.capitalized(with: locale) ?? language
    }

    static func locale(for localizations: [String]) -> Locale {
        let language = localizations.first { $0 != "Base" } ?? sourceLanguage
        return Locale(identifier: language)
    }

    static func contentLanguage(for locale: Locale) -> String {
        let code = locale.language.languageCode?.identifier ?? sourceLanguage
        return contentLanguages.contains(code) ? code : sourceLanguage
    }
}
