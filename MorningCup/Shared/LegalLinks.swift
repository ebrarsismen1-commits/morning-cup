import Foundation

/// Yayımlanan yasal sayfalar (kaynağı github.com/morningcupapp/morningcupapp.github.io). App Store Connect'teki adreslerle aynı olmalı.
enum LegalLinks {
    static let privacy = URL(string: "https://morningcupapp.github.io/gizlilik.html")!
    static let terms = URL(string: "https://morningcupapp.github.io/kosullar.html")!
    /// Uygulamanın App Store sayfası; paylaşılan kartların yanında gider.
    static let appStore = URL(string: "https://apps.apple.com/app/id6832318088")!
}
