import StoreKit
import SwiftUI

/// Alt menüdeki "Profil" sekmesi: okur profili, seçkiyi belirleyen tercihler ve üyelik.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var isShowingPaywall = false
    @State private var isManagingSubscription = false
    @State private var isRedeemingCode = false
    @State private var isRestoring = false
    @State private var restoreMessage: String?

    var body: some View {
        @Bindable var preferences = model.preferences

        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                Text("Profil")
                    .displayFont(42, relativeTo: .largeTitle)
                    .padding(.top, 24)

                VStack(alignment: .leading, spacing: 10) {
                    readerCard

                    NavigationLink {
                        ArchiveView()
                    } label: {
                        ProfileRow(title: String(localized: "Geçmiş sayılar"), detail: String(localized: "Son 30 günün sayıları"))
                    }
                    .buttonStyle(.pressable)

                    NavigationLink {
                        WeeklyRecapView()
                    } label: {
                        ProfileRow(title: String(localized: "Haftalık özet"), detail: String(localized: "Okudukların, konuların ve serin"))
                    }
                    .buttonStyle(.pressable)
                }

                if !model.suggestedInterests.isEmpty {
                    suggestions
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeading(String(localized: "Seçkin"))
                        .padding(.bottom, 4)

                    if AppLocale.availableContentLanguages.count > 1 {
                        NavigationLink {
                            ReadingLanguageView(mode: .edit)
                        } label: {
                            ProfileRow(title: String(localized: "Okuma dili"), detail: AppLocale.nativeName(of: model.preferences.readingLanguage))
                        }
                    }

                    NavigationLink {
                        InterestsView(mode: .edit)
                    } label: {
                        ProfileRow(title: String(localized: "İlgi alanları"), detail: interestsSummary)
                    }
                    NavigationLink {
                        MotivationView(mode: .edit)
                    } label: {
                        ProfileRow(title: String(localized: "Okuma amacın"), detail: motivationSummary)
                    }
                    NavigationLink {
                        QuestionScreen(
                            question: String(localized: "Gündemle aran nasıl?"),
                            reason: String(localized: "Her sayıdaki iki önemli gelişmenin tonunu belirler."),
                            mode: .edit,
                            selection: $preferences.newsAppetite
                        )
                    } label: {
                        ProfileRow(title: String(localized: "Gündemle aran"), detail: model.preferences.newsAppetite.title)
                    }
                    NavigationLink {
                        QuestionScreen(
                            question: String(localized: "Seni ne kadar şaşırtalım?"),
                            reason: String(localized: "İlgi alanların, komşu konular ve keşif arasındaki dengeyi belirler."),
                            mode: .edit,
                            selection: $preferences.surprise
                        )
                    } label: {
                        ProfileRow(title: String(localized: "Sürprizler"), detail: model.preferences.surprise.title)
                    }
                    NavigationLink {
                        HowWeChooseView()
                    } label: {
                        ProfileRow(title: String(localized: "Seçkini nasıl yapıyoruz?"), detail: String(localized: "Hangi yazının neden karşına çıktığını sade bir dille anlattık."))
                    }

                    Text("Değişiklikler yarın sabahki sayından itibaren geçerli; bugünün sayısı aynı kalır.")
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
                .buttonStyle(.pressable)

                ReminderSection()

                membership

                AccountSection()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(reason: .profile)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
        .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
        .offerCodeRedemption(isPresented: $isRedeemingCode)
    }

    // MARK: - Okur

    private var readerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.preferences.motivation?.readerType ?? "Okur profilin")
                .displayFont(30, relativeTo: .title2)
                .lineSpacing(0)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(readingSummary)
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.sage))
    }

    /// Okurun seçmediği ama okurken ilgilendiği konular; tek dokunuşla ilgi alanına eklenir.
    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(String(localized: "Son zamanlarda ilgini çekenler"))
            Text("Okurken bu konulara daha çok zaman ayırdın. Eklersen her gün doğrudan sayına girer.")
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .fixedSize(horizontal: false, vertical: true)
            FlowLayout(spacing: 10, lineSpacing: 10) {
                ForEach(model.suggestedInterests) { interest in
                    Button {
                        withAnimation { model.addInterest(interest) }
                    } label: {
                        Label(interest.title, systemImage: "plus")
                            .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                            .foregroundStyle(Palette.coffee)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Palette.beige))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(interest.title) konusunu ilgi alanlarına ekle")
                }
            }
        }
    }

    private var readingSummary: String {
        let completed = model.progress.completedCount
        let read = model.dailyIssues.readStoryIDs.count
        let saved = model.saved.items.count
        guard completed + read + saved > 0 else {
            return String(localized: "İlk sayını bitirdiğinde okuma geçmişin burada görünür.")
        }
        return String(localized: "Şimdiye kadar \(completed) sayı bitirdin, \(read) yazı okudun, \(saved) içerik kaydettin.")
    }

    private var interestsSummary: String {
        let titles = Interest.allCases.filter(model.preferences.interests.contains).map(\.title)
        guard !titles.isEmpty else { return String(localized: "Seçilmedi") }
        if titles.count <= 3 { return titles.joined(separator: ", ") }
        let more = String(localized: "\(titles.count - 3) konu daha")
        return (Array(titles.prefix(3)) + [more]).formatted(.list(type: .and).locale(AppLocale.current))
    }

    /// Seçilen okuma amaçları; birden fazlaysa ilki ve kaç tane daha olduğu.
    private var motivationSummary: String {
        let titles = ReadingMotivation.sorted(model.preferences.motivations).map(\.title)
        guard let first = titles.first else { return String(localized: "Seçilmedi") }
        guard titles.count > 1 else { return first }
        return String(localized: "\(first) ve \(titles.count - 1) amaç daha")
    }

    // MARK: - Üyelik

    private var membership: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(String(localized: "Üyelik"))
                .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 12) {
                Text(model.subscription.isPremium ? "Premium üyesin" : "Ücretsiz plan")
                    .displayFont(30, relativeTo: .title2)
                    .lineSpacing(0)
                    .accessibilityAddTraits(.isHeader)
                Text(model.subscription.isPremium
                     ? "Her sabah yeni bir sayı seni bekliyor."
                     : "Bu hafta \(model.remainingFreeIssuesThisWeek)/\(IssueAccessStore.weeklyFreeIssues) ücretsiz sayın kaldı. Haklar pazartesi yenilenir.")
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffee)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.powder))

            if model.subscription.isPremium {
                Button("Aboneliği yönet") { isManagingSubscription = true }
                    .buttonStyle(.pill)
            } else {
                Button("Premium'a geç") { isShowingPaywall = true }
                    .buttonStyle(.pill)

                // Kampanya kodları App Store'un kendi ekranında kullanılır; abonelik `Transaction.updates` ile gelir.
                Button {
                    isRedeemingCode = true
                } label: {
                    Text("Teklif kodu kullan").underline()
                }
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.rose)
                .frame(maxWidth: .infinity, minHeight: 44)
            }

            Button(action: restore) {
                if isRestoring {
                    ProgressView()
                } else {
                    Text("Satın alımları geri yükle")
                        .underline()
                }
            }
            .font(.ui(15, relativeTo: .subheadline))
            .foregroundStyle(Palette.rose)
            .frame(maxWidth: .infinity, minHeight: 44)
            .disabled(isRestoring)

            if let restoreMessage {
                Text(restoreMessage)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func restore() {
        isRestoring = true
        restoreMessage = nil
        Task {
            defer { isRestoring = false }
            do {
                try await model.subscription.restore()
                if model.subscription.isPremium {
                    model.events.track(.purchasesRestored)
                    restoreMessage = String(localized: "Premium aboneliğin geri yüklendi.")
                } else {
                    restoreMessage = String(localized: "Bu Apple hesabında etkin bir Premium abonelik bulunamadı.")
                }
            } catch StoreKitError.userCancelled {
                // App Store girişinden vazgeçildi.
            } catch {
                restoreMessage = error.localizedDescription
            }
        }
    }
}

private struct ProfileRow: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.ui(17, weight: .semibold, relativeTo: .headline))
                Text(detail)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .scaledFont(14, weight: .medium, relativeTo: .subheadline)
                .foregroundStyle(Palette.coffeeSecondary)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Palette.coffee)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack { ProfileView() }
        .environment(AppModel())
}
