import Foundation

/// Uygulamanın gösterildiği dil. Tarihler, büyük harfe çevirme ve sunucudan istenen içerik dili
/// buradan gelir; hiçbir yerde dil elle yazılmaz.
///
/// Dil, cihazın dili değil uygulamanın gerçekten çevrildiği dillerden biridir
/// (`Bundle.preferredLocalizations`, String Catalog'daki diller). Okur iOS Ayarlar → Morning Cup →
/// Dil'den uygulamanın dilini ayrıca seçebilir.
nonisolated enum AppLocale {
    /// Uygulamanın kaynak dili; uygulamayla gelen örnek havuz ve eski kayıtlar bu dildedir.
    static let sourceLanguage = "tr"

    /// İçerik yazılan diller. `supabase/migrations/*_content_language.sql` içindeki
    /// `public.content_language` ile aynı olmalı. Portekizce arayüz Brezilya Portekizcesidir (`pt-BR`),
    /// içerik dili kodu `pt`'dir.
    static let contentLanguages = ["tr", "en", "de", "fr", "es", "it", "pt", "nl", "ar", "ja"]

    static var current: Locale {
        locale(for: Bundle.main.preferredLocalizations)
    }

    /// Sunucudan istenen içerik dili (`get_daily_pool` → `p_language`).
    static var contentLanguage: String {
        contentLanguage(for: current)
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
