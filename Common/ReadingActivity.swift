import ActivityKit
import Foundation

/// Yarım kalan sayının Canlı Etkinlik'i: kilit ekranında ve Dynamic Island'da kalınan yeri gösterir.
/// Uygulama başlatır ve günceller, widget uzantısı çizer; içerik havuzuna ya da sunucuya erişilmez.
nonisolated struct ReadingActivityAttributes: ActivityAttributes, Sendable {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        /// Okunacak sıradaki sayfanın sırası (0'dan başlar).
        var currentPage: Int
        var pageCount: Int
        /// Sıradaki sayfanın türü ve başlığı.
        var nextKicker: String?
        var nextTitle: String?

        /// Okunan sayfa oranı (0...1).
        var fractionRead: Double {
            pageCount > 0 ? Double(currentPage) / Double(pageCount) : 0
        }

        /// "3/7" biçiminde kalınan yer.
        var positionText: String {
            "\(min(currentPage + 1, max(pageCount, 1)))/\(pageCount)"
        }
    }

    /// Sayının günü (`WidgetSnapshot.dayKey`); başka güne ait etkinlik kapatılır.
    let dayKey: String
}

extension ReadingActivityAttributes.ContentState {
    /// Etkinlik yalnızca sayı başlanmış ve bitmemişken gösterilir; diğer durumlarda `nil`.
    nonisolated init?(snapshot: WidgetSnapshot) {
        guard snapshot.status == .ready, snapshot.isStarted, !snapshot.isCompleted, snapshot.pageCount > 0 else { return nil }
        self.init(
            currentPage: snapshot.currentPage,
            pageCount: snapshot.pageCount,
            nextKicker: snapshot.nextKicker,
            nextTitle: snapshot.nextTitle
        )
    }
}
