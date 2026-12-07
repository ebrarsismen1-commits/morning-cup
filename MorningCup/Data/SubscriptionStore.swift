import Foundation
import Observation
import StoreKit

/// Premium aboneliği (StoreKit 2). Abonelik durumu App Store işlemlerinden okunur;
/// son bilinen durum açılışta Premium kullanıcının bir an ücretsiz plan görmemesi için cihazda tutulur.
@Observable
final class SubscriptionStore {
    static let monthlyProductID = "com.ebrarsismen.MorningCup.premium.monthly"
    static let yearlyProductID = "com.ebrarsismen.MorningCup.premium.yearly"
    /// Denemesiz haftalık plan: "hemen başla, istediğin an bırak" seçeneği.
    static let weeklyProductID = "com.ebrarsismen.MorningCup.premium.weekly"
    static let productIDs: Set<String> = [monthlyProductID, yearlyProductID, weeklyProductID]

    /// Paywall'da sunulan planlar. Yıllık ya da haftalık plan yüklenemezse sunulmaz; aylık her zaman vardır.
    struct Plans: Equatable {
        var monthly: Product
        var yearly: Product?
        var weekly: Product? = nil
        /// Ücretsiz deneme abonelik grubunda bir kez kullanılabilir; daha önce abone olan bir daha alamaz.
        var isEligibleForTrial: Bool

        /// Önce yıllık (varsayılan seçim), en sonda haftalık.
        var all: [Product] { [yearly, monthly, weekly].compactMap(\.self) }

        /// Seçilen planın ücretsiz denemesi; okur uygun değilse `nil`.
        func trial(for product: Product) -> Product.SubscriptionOffer? {
            guard isEligibleForTrial,
                  let offer = product.subscription?.introductoryOffer,
                  offer.paymentMode == .freeTrial else { return nil }
            return offer
        }

        /// Yıllık planın aylığa göre yüzde kaç ucuz olduğu.
        var yearlySavingsPercent: Int? {
            yearly.map { SubscriptionStore.savingsPercent(monthly: monthly.price, yearly: $0.price) }
        }
    }

    enum ProductState: Equatable {
        case loading
        case loaded(Plans)
        case unavailable
    }

    enum PurchaseOutcome: Equatable {
        case purchased
        /// Aile onayı ya da ödeme doğrulaması bekleniyor; onaylanınca `Transaction.updates` ile gelir.
        case pending
        case cancelled
    }

    enum SubscriptionError: LocalizedError {
        case productUnavailable
        case unverified

        var errorDescription: String? {
            switch self {
            case .productUnavailable: String(localized: "Abonelik şu anda yüklenemedi. Bağlantını kontrol edip tekrar dene.")
            case .unverified: String(localized: "Satın alma App Store tarafından doğrulanamadı.")
            }
        }
    }

    private static let cachedPremiumKey = "subscription.isPremium"

    private(set) var isPremium: Bool {
        didSet { defaults.set(isPremium, forKey: Self.cachedPremiumKey) }
    }
    private(set) var productState: ProductState = .loading

    var plans: Plans? {
        if case .loaded(let plans) = productState { return plans }
        return nil
    }

    private let defaults: UserDefaults
    private var updatesTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isPremium = defaults.bool(forKey: Self.cachedPremiumKey)
    }

    /// İşlem güncellemelerini dinlemeye başlar ve durumu yeniler. Başka cihazda yapılan satın almalar,
    /// yenilemeler ve iadeler de buradan gelir; bu yüzden uygulama açılır açılmaz çağrılmalıdır.
    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refreshEntitlements()
            }
        }
        Task {
            await refreshEntitlements()
            await loadProducts()
        }
    }

    func loadProducts() async {
        productState = .loading
        do {
            let products = try await Product.products(for: Self.productIDs)
            guard let monthly = products.first(where: { $0.id == Self.monthlyProductID }) else {
                productState = .unavailable
                return
            }
            let isEligibleForTrial = await monthly.subscription?.isEligibleForIntroOffer ?? false
            productState = .loaded(Plans(
                monthly: monthly,
                yearly: products.first { $0.id == Self.yearlyProductID },
                weekly: products.first { $0.id == Self.weeklyProductID },
                isEligibleForTrial: isEligibleForTrial
            ))
        } catch {
            productState = .unavailable
        }
    }

    /// Etkin abonelik varsa Premium açılır. Süresi dolan ya da iade edilen abonelik listede yer almaz.
    func refreshEntitlements() async {
        var hasActiveSubscription = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            hasActiveSubscription = true
        }
        isPremium = hasActiveSubscription
    }

    /// Satın alma sonucunu işler. Satın alma SwiftUI'daki `purchase` eylemiyle başlatılır ki
    /// onay ekranı doğru pencerede açılsın.
    func handle(_ result: Product.PurchaseResult) async throws -> PurchaseOutcome {
        switch result {
        case .success(let verification):
            guard case .verified(let transaction) = verification else { throw SubscriptionError.unverified }
            await transaction.finish()
            await refreshEntitlements()
            return .purchased
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    /// App Store'daki satın almaları yeniden eşitler. Kullanıcıdan App Store girişi isteyebilir;
    /// bu yüzden yalnızca kullanıcı "Geri yükle"ye dokunduğunda çağrılır.
    func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlements()
    }

    // MARK: - Paywall metinleri

    nonisolated static func savingsPercent(monthly: Decimal, yearly: Decimal) -> Int {
        guard monthly > 0 else { return 0 }
        let ratio = NSDecimalNumber(decimal: yearly / (monthly * 12)).doubleValue
        return max(0, Int((1 - ratio) * 100))
    }

    /// "7 gün", "1 ay" gibi; tek haftalık deneme okura daha somut geldiği için gün olarak söylenir.
    nonisolated static func durationText(value: Int, unit: Product.SubscriptionPeriod.Unit) -> String {
        switch unit {
        case .day: String(localized: "\(value) gün")
        case .week: String(localized: "\(value * 7) gün")
        case .month: String(localized: "\(value) ay")
        case .year: String(localized: "\(value) yıl")
        @unknown default: String(localized: "\(value) gün")
        }
    }

    /// Fiyatın yanındaki dönem: "ay", "yıl".
    nonisolated static func periodText(_ period: Product.SubscriptionPeriod) -> String {
        switch period.unit {
        case .day: period.value == 1 ? String(localized: "gün") : String(localized: "\(period.value) gün")
        case .week: period.value == 1 ? String(localized: "hafta") : String(localized: "\(period.value) hafta")
        case .month: period.value == 1 ? String(localized: "ay") : String(localized: "\(period.value) ay")
        case .year: period.value == 1 ? String(localized: "yıl") : String(localized: "\(period.value) yıl")
        @unknown default: String(localized: "dönem")
        }
    }
}
