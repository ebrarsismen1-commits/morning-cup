import SwiftUI

enum Theme {
    static let accent = Palette.rose
}

extension Font {
    /// Başlıklar ve vurgu metinleri: Instrument Serif; font paketlenmemişse sistem serif.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        if FontRegistry.hasInstrumentSerif {
            return .custom("InstrumentSerif-Regular", size: size, relativeTo: style)
        }
        return .system(size: size, weight: .regular, design: .serif)
    }

    static func displayItalic(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        if FontRegistry.hasInstrumentSerif {
            return .custom("InstrumentSerif-Italic", size: size, relativeTo: style)
        }
        return .system(size: size, weight: .regular, design: .serif).italic()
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
    /// "7 EKİM 2026 • ÇARŞAMBA"
    var issueDateLine: String {
        let locale = Locale(identifier: "tr_TR")
        let day = formatted(.dateTime.day().month(.wide).year().locale(locale))
        let weekday = formatted(.dateTime.weekday(.wide).locale(locale))
        return "\(day) • \(weekday)".uppercased(with: locale)
    }
}
