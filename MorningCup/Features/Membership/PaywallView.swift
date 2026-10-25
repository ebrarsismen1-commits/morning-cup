import StoreKit
import SwiftUI

/// Premium teklif ekranı. Ücretsiz haklar bittiğinde ya da Profil'den açılır.
struct PaywallView: View {
    enum Reason: String {
        /// Haftanın ücretsiz sayıları bitti.
        case quota
        case profile
    }

    let reason: Reason

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchase
    @State private var isWorking = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CupMark(size: 96)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)

                Text(reason == .quota ? "Bu haftanın\nfincanları bitti." : "Her sabah\nyeni bir fincan.")
                    .font(.display(40, relativeTo: .largeTitle))
                    .lineSpacing(0)
                    .padding(.top, 20)

                Text(reason == .quota
                     ? "Ücretsiz planda haftada \(IssueAccessStore.weeklyFreeIssues) yeni sayı okursun. Premium ile her sabah sana özel sayın hazır."
                     : "Premium ile her sabah ilgi alanlarına göre seçilmiş yeni bir sayı seni bekler.")
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffee)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)

                VStack(alignment: .leading, spacing: 20) {
                    Benefit(symbol: "sun.max", text: "Her gün sana özel yeni bir sayı")
                    Benefit(symbol: "books.vertical", text: "Go Deeper, kaydetme ve geri bildirim her gün")
                    Benefit(symbol: "calendar", text: "İstediğin zaman App Store'dan iptal et")
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
                .padding(.top, 28)

                if let message {
                    Text(message)
                        .font(.ui(14, relativeTo: .footnote))
                        .foregroundStyle(Palette.rose)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 16)
                }
            }
            .padding(.horizontal, 24)
        }
        .background(Palette.cream.ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Kapat")
            .padding(.trailing, 12)
            .padding(.top, 8)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                purchaseButton

                Button("Satın alımları geri yükle", action: restore)
                    .font(.ui(14, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .underline()
                    .disabled(isWorking)

                Text("Abonelik her ay otomatik yenilenir. Yenilenmeden en az 24 saat önce App Store hesap ayarlarından iptal edebilirsin.")
                    .font(.ui(11, relativeTo: .caption2))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 16) {
                    Link("Kullanım Koşulları", destination: LegalLinks.terms)
                    Link("Gizlilik Politikası", destination: LegalLinks.privacy)
                }
                .font(.ui(11, relativeTo: .caption2))
                .foregroundStyle(Palette.coffeeSecondary)
                .underline()
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(Palette.cream.ignoresSafeArea(edges: .bottom))
        }
        .onAppear {
            model.events.track(.paywallViewed, value: reason.rawValue)
            if model.subscription.product == nil {
                Task { await model.subscription.loadProducts() }
            }
        }
        .onChange(of: model.subscription.isPremium) { _, isPremium in
            // Onay bekleyen ya da başka cihazda yapılan satın alma gelince de ekran kapanır.
            if isPremium { dismiss() }
        }
    }

    @ViewBuilder
    private var purchaseButton: some View {
        switch model.subscription.productState {
        case .loaded(let product):
            Button {
                buy(product)
            } label: {
                if isWorking {
                    ProgressView().tint(.white)
                } else {
                    Text("Premium'a geç · \(product.displayPrice)/ay")
                }
            }
            .buttonStyle(.pill)
            .disabled(isWorking)
        case .loading:
            Button {} label: { ProgressView().tint(.white) }
                .buttonStyle(.pill)
                .disabled(true)
        case .unavailable:
            Button("Fiyatı tekrar yükle") {
                Task { await model.subscription.loadProducts() }
            }
            .buttonStyle(.pill)
        }
    }

    private func buy(_ product: Product) {
        isWorking = true
        message = nil
        Task {
            defer { isWorking = false }
            do {
                switch try await model.subscription.handle(purchase(product)) {
                case .purchased:
                    model.events.track(.subscriptionPurchased, value: product.id)
                    dismiss()
                case .pending:
                    message = "Satın alma onay bekliyor. Onaylandığında Premium kendiliğinden açılır."
                case .cancelled:
                    break
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func restore() {
        isWorking = true
        message = nil
        Task {
            defer { isWorking = false }
            do {
                try await model.subscription.restore()
                if model.subscription.isPremium {
                    model.events.track(.purchasesRestored)
                    dismiss()
                } else {
                    message = "Bu Apple hesabında etkin bir Premium abonelik bulunamadı."
                }
            } catch StoreKitError.userCancelled {
                // App Store girişinden vazgeçildi.
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

private struct Benefit: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(Palette.rose)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(text)
                .font(.ui(17, relativeTo: .body))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    PaywallView(reason: .quota)
        .environment(AppModel())
}
