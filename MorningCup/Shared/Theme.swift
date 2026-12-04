import SwiftUI

enum Theme {
    static let accent = Palette.rose
    /// Çok satırlı metnin satır arası (Inter 17 pt için yaklaşık 1,5 satır yüksekliği).
    /// Uygulama kökünde ve ayrı ortam başlatan her sayfada uygulanır; okuma metni daha geniş açar.
    static let lineSpacing: CGFloat = 6
}

/// New York, verilen boyutlar dar bir serife göre seçildiği için bu oranda dizilir; satır kırılımları korunur.
private let displayScale: CGFloat = 0.86

extension View {
    /// Başlıklar: iOS'un serif fontu New York, yarı kalın. Metin Boyutu ayarına göre büyür.
    func displayFont(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> some View {
        scaledFont(size * displayScale, weight: .semibold, design: .serif, relativeTo: style)
    }

    /// Vurgu cümleleri ("Akılda kalsın"): New York italik, normal kalınlıkta.
    func displayItalicFont(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> some View {
        scaledFont(size * displayScale, design: .serif, italic: true, relativeTo: style)
    }
}

extension Font {
    /// Gövde, arayüz ve butonlar: Inter, Metin Boyutu ayarına göre `style` ile birlikte büyür.
    /// Font paketlenmemişse aynı stildeki sistem fontu (o da ölçeklenir).
    static func ui(_ size: CGFloat, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        if FontRegistry.hasInter {
            return .custom("Inter", size: size, relativeTo: style).weight(weight)
        }
        return .system(style, weight: weight)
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
