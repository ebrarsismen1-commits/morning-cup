import SwiftUI

enum Theme {
    static let accent = Palette.rose
    /// Çok satırlı metnin satır arası (Inter 17 pt için yaklaşık 1,5 satır yüksekliği).
    /// Uygulama kökünde ve ayrı ortam başlatan her sayfada uygulanır; okuma metni daha geniş açar.
    static let lineSpacing: CGFloat = 6
}

extension Font {
    /// New York, verilen boyutlar dar bir serife göre seçildiği için bu oranda dizilir; satır kırılımları korunur.
    private static let displayScale: CGFloat = 0.86

    /// Başlıklar: iOS'un serif fontu New York, yarı kalın. Dinamik Tip'e göre büyür.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .system(size: scaled(size * displayScale, relativeTo: style), weight: .semibold, design: .serif)
    }

    /// Vurgu cümleleri ("Akılda kalsın"): New York italik, normal kalınlıkta.
    static func displayItalic(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        .system(size: scaled(size * displayScale, relativeTo: style), weight: .regular, design: .serif).italic()
    }

    private static func scaled(_ size: CGFloat, relativeTo style: Font.TextStyle) -> CGFloat {
        UIFontMetrics(forTextStyle: style.uiTextStyle).scaledValue(for: size)
    }

    /// Gövde, arayüz ve butonlar: Inter; font paketlenmemişse sistem fontu.
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        if FontRegistry.hasInter {
            return .custom("Inter", size: size, relativeTo: style).weight(weight)
        }
        return .system(size: size, weight: weight)
    }
}

extension Date {
    /// "7 Ekim 2026, Çarşamba"
    var issueDateLine: String {
        let locale = AppLocale.current
        // Türkçe tasarım "gün ay yıl, haftanın günü" ister; diğer dillerde sistemin tam tarih biçimi
        // (sözcük sırası ve noktalama o dile göre) kullanılır.
        guard locale.language.languageCode?.identifier == AppLocale.sourceLanguage else {
            return formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(locale))
        }
        let day = formatted(.dateTime.day().month(.wide).year().locale(locale))
        let weekday = formatted(.dateTime.weekday(.wide).locale(locale))
        return "\(day), \(weekday)"
    }
}

private extension Font.TextStyle {
    var uiTextStyle: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
