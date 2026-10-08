import CoreText
import Foundation
import UIKit

/// Paketteki .ttf/.otf dosyalarını çalışma anında kaydeder.
/// Instrument Serif ve Inter dosyaları `Resources/Fonts` altına eklendiğinde ek ayar gerekmez.
enum FontRegistry {
    static func registerBundledFonts(in bundle: Bundle = .main) {
        let urls = ["ttf", "otf"].flatMap { bundle.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static var hasInstrumentSerif: Bool {
        UIFont(name: "InstrumentSerif-Regular", size: 12) != nil
    }

    static var hasInter: Bool {
        !UIFont.fontNames(forFamilyName: "Inter").isEmpty
    }
}
