import StoreKit
import SwiftUI

/// Premium teklif ekranı. Ücretsiz haklar bittiğinde ya da Profil'den açılır.
struct PaywallView: View {
    enum Reason: String {
        /// Haftanın ücretsiz sayıları bitti.
        case quota
        case profile
        /// Ücretsiz okur sesli dinlemeyi açmak istedi.
        case listening
        /// Ücretsiz okur geçmiş bir sayıyı açmak istedi.
        case archive
        /// Ücretsiz okur Keşfet'te bir yazıyı açmak istedi.
        case explore
        /// Ücretsiz okur ilgi alanlarında "Diğer" ile kendi konusunu yazmak istedi.
        case customInterest
        /// Onboarding'in sonunda herkese bir kez sunulan, atlanabilir deneme teklifi.
        case onboarding
        /// Ücretsiz okur sayıyı bitirdiği ekrandan açtı.
        case endOfIssue
        /// Ücretsiz okur haftalık özetten açtı.
        case weeklyRecap
        /// Ücretsiz okur bir mini serinin ikinci bölümüne geldi.
        case series
    }

    let reason: Reason
    /// Ekran bir sayfa olarak değil akışın adımı olarak gösterildiğinde (onboarding) kapanınca çağrılır:
    /// satın alma, geri yükleme ve "ücretsiz planla devam et" aynı yere çıkar.
    var onFinish: (() -> Void)? = nil

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchase
    @State private var isWorking = false
    @State private var message: String?
    @State private var selectedID = SubscriptionStore.yearlyProductID

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CupMark(size: 96)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)

                headline
                    .displayFont(40, relativeTo: .largeTitle)
                    .lineSpacing(0)
                    .padding(.top, 20)

                Text(pitch)
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffee)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)

                VStack(alignment: .leading, spacing: 20) {
                    Benefit(symbol: "sun.max", text: String(localized: "Her gün sana özel yeni bir sayı"))
                    Benefit(symbol: "headphones", text: String(localized: "Sayını sesli dinle"))
                    Benefit(symbol: "clock.arrow.circlepath", text: String(localized: "Geçmiş sayıların hep elinin altında"))
                    Benefit(symbol: "square.grid.2x2", text: String(localized: "Konulara göre bütün yazılar"))
                    Benefit(symbol: "list.number", text: String(localized: "Mini serilerin bütün bölümleri"))
                    Benefit(symbol: "plus.circle", text: String(localized: "Listede olmayan konuları kendin ekle"))
                    Benefit(symbol: "books.vertical", text: String(localized: "Go Deeper, kaydetme ve geri bildirim her gün"))
                    Benefit(symbol: "calendar", text: String(localized: "İstediğin zaman App Store'dan iptal et"))
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
                .padding(.top, 28)

                if let plans = model.subscription.plans, plans.yearly != nil {
                    VStack(spacing: 12) {
                        ForEach(plans.all, id: \.id) { product in
                            PlanOption(
                                product: product,
                                plans: plans,
                                isSelected: product.id == selected(in: plans).id
                            ) {
                                selectedID = product.id
                            }
                        }
                    }
                    .padding(.top, 28)
                }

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
                close()
            } label: {
                Image(systemName: "xmark")
                    .scaledFont(15, weight: .medium, relativeTo: .subheadline)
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

                if reason == .onboarding {
                    // İkincil ama açıkça görünen düğme: "Şimdilik geç" ile aynı görünüm.
                    Button(action: close) {
                        Text("Ücretsiz planla devam et")
                            .font(.ui(16, weight: .medium, relativeTo: .body))
                            .foregroundStyle(Palette.rose)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Capsule().fill(Palette.powder))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.pressable)
                    .disabled(isWorking)
                }

                Button("Satın alımları geri yükle", action: restore)
                    .font(.ui(14, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .underline()
                    .disabled(isWorking)

                Text(renewalTerms)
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
            if model.subscription.plans == nil {
                Task { await model.subscription.loadProducts() }
            }
        }
        .onChange(of: model.subscription.isPremium) { _, isPremium in
            // Onay bekleyen ya da başka cihazda yapılan satın alma gelince de ekran kapanır.
            if isPremium { close() }
        }
    }

    private var headline: Text {
        switch reason {
        case .quota: Text("Bu haftanın\nfincanları bitti.")
        case .series: Text("Serinin devamı\nPremium'da.")
        default: Text("Her sabah\nyeni bir fincan.")
        }
    }

    /// Başlığın altındaki cümle, okurun ekrana neden geldiğine göre değişir.
    private var pitch: LocalizedStringKey {
        switch reason {
        case .quota, .endOfIssue:
            "Ücretsiz planda haftada \(IssueAccessStore.weeklyFreeIssues) yeni sayı okursun. Premium ile her sabah sana özel sayın hazır."
        case .listening:
            "Premium ile sayını yolda, yürürken ya da kahveni hazırlarken dinlersin."
        case .archive:
            "Premium ile kaçırdığın ya da yeniden okumak istediğin geçmiş sayıları açarsın."
        case .explore:
            "Premium ile günün bütün yazılarını konularına göre okursun."
        case .series:
            "İlk bölümü okudun. Premium ile serinin her bölümü sabahları sayına gelir, istediğin bölüme seri sayfasından dönebilirsin."
        case .customInterest:
            "Premium ile listede olmayan konuları kendin yazarsın; sayın onlara göre seçilir."
        case .profile, .onboarding, .weeklyRecap:
            "Premium ile her sabah ilgi alanlarına göre seçilmiş yeni bir sayı seni bekler."
        }
    }

    private func close() {
        if let onFinish { onFinish() } else { dismiss() }
    }

    @ViewBuilder
    private var purchaseButton: some View {
        switch model.subscription.productState {
        case .loaded(let plans):
            let product = selected(in: plans)
            let trial = plans.trial(for: product)
            VStack(spacing: 8) {
                Button {
                    buy(product)
                } label: {
                    if isWorking {
                        ProgressView().tint(.white)
                    } else if let trial, reason == .onboarding {
                        Text("\(SubscriptionStore.durationText(value: trial.period.value, unit: trial.period.unit)) ücretsiz dene")
                    } else if let trial {
                        Text("\(SubscriptionStore.durationText(value: trial.period.value, unit: trial.period.unit)) ücretsiz başla")
                    } else {
                        Text("Premium'a geç")
                    }
                }
                .buttonStyle(.pill)
                .disabled(isWorking)

                // Denemeden sonra ödenecek tutar butonun hemen altında açıkça yazılır (App Store kuralı 3.1.2).
                Text(trial.map { "\(SubscriptionStore.durationText(value: $0.period.value, unit: $0.period.unit)) ücretsiz, sonra \(priceText(product))" }
                     ?? priceText(product))
                    .font(.ui(14, weight: .medium, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffee)
            }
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

    private func selected(in plans: SubscriptionStore.Plans) -> Product {
        plans.all.first { $0.id == selectedID } ?? plans.monthly
    }

    private func priceText(_ product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return product.displayPrice }
        return "\(product.displayPrice)/\(SubscriptionStore.periodText(period))"
    }

    private var renewalTerms: String {
        guard let plans = model.subscription.plans else {
            return String(localized: "Abonelik otomatik yenilenir. Yenilenmeden en az 24 saat önce App Store hesap ayarlarından iptal edebilirsin.")
        }
        let product = selected(in: plans)
        let period = product.subscription.map { SubscriptionStore.periodText($0.subscriptionPeriod) } ?? String(localized: "dönem")
        if plans.trial(for: product) != nil {
            return String(localized: "Deneme bitmeden en az 24 saat önce iptal etmezsen abonelik \(priceText(product)) ile başlar ve her \(period) otomatik yenilenir. App Store hesap ayarlarından istediğin zaman iptal edebilirsin.")
        }
        return String(localized: "Abonelik her \(period) otomatik yenilenir. Yenilenmeden en az 24 saat önce App Store hesap ayarlarından iptal edebilirsin.")
    }

    private func buy(_ product: Product) {
        isWorking = true
        message = nil
        Task {
            defer { isWorking = false }
            do {
                switch try await model.subscription.handle(purchase(product)) {
                case .purchased:
                    // Değer: ürün | ekranın açılma nedeni | deneme mi doğrudan ödeme mi.
                    let start = model.subscription.plans?.trial(for: product) != nil ? "trial" : "paid"
                    model.events.track(.subscriptionPurchased, value: "\(product.id)|\(reason.rawValue)|\(start)")
                    close()
                case .pending:
                    message = String(localized: "Satın alma onay bekliyor. Onaylandığında Premium kendiliğinden açılır.")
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
                    close()
                } else {
                    message = String(localized: "Bu Apple hesabında etkin bir Premium abonelik bulunamadı.")
                }
            } catch StoreKitError.userCancelled {
                // App Store girişinden vazgeçildi.
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

/// Paywall'daki plan seçeneği: fiyat, dönem ve yıllık planda aylık karşılığı ile tasarruf.
private struct PlanOption: View {
    let product: Product
    let plans: SubscriptionStore.Plans
    let isSelected: Bool
    let action: () -> Void

    private var isYearly: Bool { product.id == SubscriptionStore.yearlyProductID }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .scaledFont(22, weight: .regular, relativeTo: .title2)
                    .foregroundStyle(isSelected ? Palette.rose : Palette.coffeeSecondary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(isYearly ? "Yıllık" : "Aylık")
                            .font(.ui(17, weight: .semibold, relativeTo: .headline))
                        if isYearly, let percent = plans.yearlySavingsPercent, percent > 0 {
                            Text("%\(percent) tasarruf")
                                .font(.ui(12, weight: .semibold, relativeTo: .caption))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Palette.rose))
                        }
                    }
                    if isYearly {
                        Text("Aylık \((product.price / 12).formatted(product.priceFormatStyle))'ye gelir")
                            .font(.ui(14, relativeTo: .subheadline))
                            .foregroundStyle(Palette.coffeeSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(product.displayPrice)
                    .font(.ui(17, weight: .medium, relativeTo: .body))
            }
            .foregroundStyle(Palette.coffee)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Palette.beige)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Palette.rose, lineWidth: isSelected ? 2 : 0)
            )
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.pressable)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct Benefit: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .scaledFont(17, weight: .light, relativeTo: .body)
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
