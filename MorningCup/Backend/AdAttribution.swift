import FBSDKCoreKit
import Foundation
import UIKit

/// Meta uygulama kimliği ve istemci belirteci. `MetaAds.plist` yoksa (ve testlerde) SDK hiç
/// başlatılmaz, hiçbir şey gönderilmez. Örnek: `Config/MetaAds.example.plist`.
struct AdsConfig: Decodable, Equatable {
    let appID: String
    let clientToken: String

    static func load(from bundle: Bundle = .main) -> AdsConfig? {
        guard let fileURL = bundle.url(forResource: "MetaAds", withExtension: "plist") else { return nil }
        do {
            return try decode(Data(contentsOf: fileURL))
        } catch {
            assertionFailure("MetaAds.plist okunamadı: \(error)")
            return nil
        }
    }

    static func decode(_ data: Data) throws -> AdsConfig {
        try PropertyListDecoder().decode(AdsConfig.self, from: data)
    }
}

/// Reklam ölçümüne giden olaylar. Bilerek dar: yalnızca satın almaya giden yolun dört adımı.
/// Okurun ne okuduğu, ilgi alanları ve cevapları reklam ağına hiç gitmez.
enum AdEvent: Equatable {
    case onboardingCompleted
    case paywallViewed
    case trialStarted(productID: String, price: Decimal, currency: String)
    case subscribed(productID: String, price: Decimal, currency: String)
}

protocol AdReporting {
    func report(_ event: AdEvent)
}

struct NoAdReporting: AdReporting {
    func report(_ event: AdEvent) {}
}

/// Olayları Meta'ya iletir. Uygulama izleme izni (ATT) istemez ve reklam kimliğini toplamaz;
/// ölçüm Apple'ın SKAdNetwork'ü ve Meta'nın toplu olay ölçümüyle yapılır.
struct MetaAds: AdReporting {
    /// Uygulama açılışında bir kez çağrılır. Ayar yoksa ya da testlerde `false` döner.
    @discardableResult
    static func start(application: UIApplication, launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        guard !isRunningTests, let config = AdsConfig.load() else { return false }
        Settings.shared.appID = config.appID
        Settings.shared.clientToken = config.clientToken
        Settings.shared.isAdvertiserIDCollectionEnabled = false
        ApplicationDelegate.shared.application(application, didFinishLaunchingWithOptions: launchOptions)
        return true
    }

    func report(_ event: AdEvent) {
        switch event {
        case .onboardingCompleted:
            AppEvents.shared.logEvent(.completedRegistration)
        case .paywallViewed:
            AppEvents.shared.logEvent(.viewedContent, parameters: [.contentType: "paywall"])
        case .trialStarted(let productID, let price, let currency):
            logPurchase(.startTrial, productID: productID, price: price, currency: currency)
        case .subscribed(let productID, let price, let currency):
            logPurchase(.subscribe, productID: productID, price: price, currency: currency)
        }
    }

    private func logPurchase(_ name: AppEvents.Name, productID: String, price: Decimal, currency: String) {
        AppEvents.shared.logEvent(
            name,
            valueToSum: NSDecimalNumber(decimal: price).doubleValue,
            parameters: [.contentID: productID, .currency: currency]
        )
    }
}
