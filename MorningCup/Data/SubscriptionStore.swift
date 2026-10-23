import Foundation
import Observation
import StoreKit

/// Premium aboneliği (StoreKit 2). Abonelik durumu App Store işlemlerinden okunur;
/// son bilinen durum açılışta Premium kullanıcının bir an ücretsiz plan görmemesi için cihazda tutulur.
@Observable
final class SubscriptionStore {
    static let monthlyProductID = "com.ebrarsismen.MorningCup.premium.monthly"
    static let productIDs: Set<String> = [monthlyProductID]

    enum ProductState: Equatable {
        case loading
        case loaded(Product)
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
            case .productUnavailable: "Abonelik şu anda yüklenemedi. Bağlantını kontrol edip tekrar dene."
            case .unverified: "Satın alma App Store tarafından doğrulanamadı."
            }
        }
    }

    private static let cachedPremiumKey = "subscription.isPremium"

    private(set) var isPremium: Bool {
        didSet { defaults.set(isPremium, forKey: Self.cachedPremiumKey) }
    }
    private(set) var productState: ProductState = .loading

    var product: Product? {
        if case .loaded(let product) = productState { return product }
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
            productState = products.first { $0.id == Self.monthlyProductID }.map(ProductState.loaded) ?? .unavailable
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
}
