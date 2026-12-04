import SwiftUI
import UIKit

/// Boyutu tasarımda sabitlenmiş sistem fontu (New York başlıklar, SF Symbols simgeleri), iPhone'un
/// Metin Boyutu ayarına (Dynamic Type) göre büyüyüp küçülür. `Font.system(size:)` tek başına
/// ölçeklenmez; boyut burada ortamdaki `dynamicTypeSize` ile hesaplanır, ayar değişince görünüm
/// kendiliğinden yeniden dizilir. Uygulama ve widget birlikte kullanır.
private struct ScaledSystemFont: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let italic: Bool
    let style: Font.TextStyle

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let font = Font.system(size: dynamicTypeSize.scaled(size, relativeTo: style), weight: weight, design: design)
        content.font(italic ? font.italic() : font)
    }
}

extension View {
    /// `.font(.system(size:weight:design:))` yerine: aynı boyut varsayılan metin boyutunda,
    /// `relativeTo` stiliyle aynı oranda ölçeklenir.
    func scaledFont(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        italic: Bool = false,
        relativeTo style: Font.TextStyle = .body
    ) -> some View {
        modifier(ScaledSystemFont(size: size, weight: weight, design: design, italic: italic, style: style))
    }
}

extension DynamicTypeSize {
    /// Verilen boyutun bu metin boyutundaki karşılığı (ör. çerçeve ve simge ölçüleri için).
    func scaled(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(self))
        return UIFontMetrics(forTextStyle: style.uiTextStyle).scaledValue(for: size, compatibleWith: traits)
    }
}

extension Font.TextStyle {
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
