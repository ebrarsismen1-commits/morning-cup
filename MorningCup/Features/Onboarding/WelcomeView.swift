import SwiftUI

struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                CupMark(size: 56)
                Text("Morning Cup")
                    .font(.display(30, relativeTo: .title))
            }
            .padding(.top, 24)

            Text("Her sabah 8 dakika.\nBitince gerçekten biter.")
                .font(.display(36, relativeTo: .largeTitle))
                .lineSpacing(0)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 36)

            Text("Biz seçiyoruz, sen okuyorsun. Sana göre seçilmiş, kaynakları belli, bitirilebilir bir günlük sayı.")
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)

            MorningScene()
                .frame(maxWidth: .infinity)
                .frame(minHeight: 160, maxHeight: 280)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.vertical, 24)

            Spacer(minLength: 0)

            VStack(spacing: 12) {
                Button(action: onStart) {
                    ArrowLabel(title: String(localized: "Sayımı hazırla"))
                }
                .buttonStyle(.pill)
                Text("4 kısa soru, yaklaşık bir dakika.")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

#Preview {
    NavigationStack { WelcomeView {} }
}
