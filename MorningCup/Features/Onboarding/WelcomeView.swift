import SwiftUI

struct WelcomeView: View {
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                CupMark(size: 84)
                Text("Morning Cup")
                    .font(.display(40, relativeTo: .largeTitle))
                Text("We do the choosing.\nYou do the reading.")
                    .font(.ui(16, relativeTo: .callout))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 32)

            MorningScene()
                .frame(maxWidth: .infinity)
                .frame(minHeight: 200, maxHeight: 320)
                .mask(LinearGradient(colors: [.clear, .black, .black, .clear], startPoint: .top, endPoint: .bottom))

            Text("Her gün,\ngerçekten yeni bir şey\nöğrenmek için.")
                .font(.display(26, relativeTo: .title2))
                .multilineTextAlignment(.center)
                .padding(.bottom, 28)

            NavigationLink(value: OnboardingStep.interests) {
                ArrowLabel(title: "Başla")
            }
            .buttonStyle(.pill)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

#Preview {
    NavigationStack { WelcomeView() }
}
