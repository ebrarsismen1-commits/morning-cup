import SwiftUI
import UIKit

/// Tasarım paletindeki renkler. Koyu mod için aynı tonların koyu karşılıkları kullanılır.
nonisolated enum Palette {
    /// Kırık krem — ana zemin
    static let cream = dynamic(light: 0xFDF9F5, dark: 0x1C1716)
    /// Sıcak bej — ikincil yüzey
    static let beige = dynamic(light: 0xF1E6DF, dark: 0x2A2220)
    /// Kart yüzeyi
    static let card = dynamic(light: 0xFFFDFB, dark: 0x251E1D)
    /// Fincan gülü — ana eylem rengi
    static let rose = dynamic(light: 0xB26D6A, dark: 0xD08E8A)
    /// Pudra pembe
    static let powder = dynamic(light: 0xEDC7CA, dark: 0x5A3A3C)
    /// Adaçayı
    static let sage = dynamic(light: 0xC6CAB2, dark: 0x5E634F)
    /// Adaçayının koyu tonu; beyaz metin taşıyan rozetlerde kullanılır.
    static let sageDeep = dynamic(light: 0x8F9679, dark: 0x9EA48A)
    /// Canlı pembe
    static let pink = dynamic(light: 0xE792A1, dark: 0xE792A1)
    /// Koyu kahve — ana metin
    static let coffee = dynamic(light: 0x342A29, dark: 0xF3E9E4)
    static let coffeeSecondary = dynamic(light: 0x7A6B69, dark: 0xB9A9A5)
    static let hairline = dynamic(light: 0xE9DDD6, dark: 0x3A302E)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { @Sendable in $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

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
        let locale = Locale(identifier: "tr_TR")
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
