import SwiftUI

/// Onboarding'in ilk ekranı: uygulamanın ne olduğunu tek bakışta anlatır.
/// Bir sayının içinde ne olduğunu, ne kadar sürdüğünü ve okudukça kişiselleştiğini söyler.
struct WelcomeView: View {
    let onStart: () -> Void

    /// Bir sayının sabit düzeni (`IssueComposer.slots` ile aynı sıra); renkler içindekiler listesiyle aynı.
    private var contents: [(text: String, color: Color)] {
        [
            (String(localized: "2 önemli gelişme"), Palette.rose),
            (String(localized: "İlgi alanlarından 1 yazı"), Palette.sageDeep),
            (String(localized: "1 merak yazısı"), Palette.sageDeep),
            (String(localized: "1 kültür molası"), Palette.rose),
            (String(localized: "Bugün ne öğrendim"), Palette.sageDeep),
            (String(localized: "Günün sorusu"), Palette.rose),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    CupMark(size: 56)
                    Text("Morning Cup")
                        .font(.display(30, relativeTo: .title))
                }
                .padding(.top, 24)

                Text("Her sabah sana özel\nkısa bir sayı.")
                    .font(.display(36, relativeTo: .largeTitle))
                    .lineSpacing(0)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 32)

                Text("7–10 dakikada okunur ve biter. Sonsuz akış yok.")
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffee)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeading(String(localized: "Her sayıda"))
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(contents, id: \.text) { item in
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(item.color)
                                    .frame(width: 8, height: 8)
                                    .accessibilityHidden(true)
                                Text(item.text)
                                    .font(.ui(17, relativeTo: .body))
                                    .foregroundStyle(Palette.coffee)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.card))
                }
                .padding(.top, 28)

                Text("Okudukça sana daha çok benzer.")
                    .font(.displayItalic(22, relativeTo: .title3))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 24)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button(action: onStart) {
                    ArrowLabel(title: String(localized: "Sayımı hazırla"))
                }
                .buttonStyle(.pill)
                Text("Birkaç kısa soru, bir dakika.")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .bottomBarBackground(Palette.cream)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

#Preview {
    NavigationStack { WelcomeView {} }
}
