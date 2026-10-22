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
