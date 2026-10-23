import CoreText
import Foundation
import UIKit

/// Paketteki .ttf/.otf dosyalarını çalışma anında kaydeder.
/// Inter dosyası `Resources/Fonts` altında; başlıklar sistemdeki New York ile dizilir.
enum FontRegistry {
    static func registerBundledFonts(in bundle: Bundle = .main) {
        let urls = ["ttf", "otf"].flatMap { bundle.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static var hasInter: Bool {
        !UIFont.fontNames(forFamilyName: "Inter").isEmpty
    }
}
