import SwiftUI

/// Haftalık özet: bu hafta okunanlar. Profil'den her zaman, pazar günü Bugün ekranından da açılır.
struct WeeklyRecapView: View {
    @Environment(AppModel.self) private var model
    @State private var isShowingPaywall = false

    var body: some View {
        let recap = model.weeklyRecap

        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                QuestionHeader(
                    question: String(localized: "Bu hafta ne öğrendin?"),
                    reason: String(localized: "Pazartesiden bugüne okudukların.")
                )

                if recap.isEmpty {
                    Text("Bu hafta henüz bir sayı bitirmedin. İlk sayını bitirdiğinde özetin burada görünür.")
                        .font(.ui(17, relativeTo: .body))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    stats(for: recap)

                    if !recap.topInterests.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeading(String(localized: "En çok okuduğun konular"))
                            FlowLayout(spacing: 10, lineSpacing: 10) {
                                ForEach(recap.topInterests) { interest in
                                    Text(interest.title)
                                        .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                                        .foregroundStyle(Palette.coffee)
                                        .padding(.horizontal, 16)
                                        .frame(minHeight: 40)
                                        .background(Capsule().fill(Palette.sage))
                                }
                            }
                        }
                    }
                }

                if !model.subscription.isPremium {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Her sabah yeni bir sayı için Premium'a geç.")
                            .font(.ui(17, relativeTo: .body))
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Premium'a geç") { isShowingPaywall = true }
                            .buttonStyle(.pill)
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(reason: .weeklyRecap)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
    }

    private func stats(for recap: WeeklyRecap) -> some View {
        VStack(spacing: 10) {
            StatRow(value: recap.issuesCompleted, label: String(localized: "Biten sayı"), symbol: "cup.and.saucer")
            StatRow(value: recap.storiesRead, label: String(localized: "Okunan yazı"), symbol: "text.book.closed")
            StatRow(value: recap.streakDays, label: String(localized: "Günlük seri"), symbol: "flame")
        }
    }
}

/// Bir sayı ve ne olduğu. Sayı ile etiket ayrı durduğu için çoğul biçim gerekmez.
private struct StatRow: View {
    let value: Int
    let label: String
    let symbol: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .scaledFont(18, relativeTo: .title3)
                .foregroundStyle(Palette.rose)
                .frame(width: 28)
                .accessibilityHidden(true)
            Text(label)
                .font(.ui(17, relativeTo: .body))
            Spacer(minLength: 8)
            Text(value, format: .number)
                .displayFont(30, relativeTo: .title2)
        }
        .foregroundStyle(Palette.coffee)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.card))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { WeeklyRecapView() }
        .environment(AppModel())
}
