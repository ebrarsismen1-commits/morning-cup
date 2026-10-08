import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.preferences.hasCompletedOnboarding {
                NavigationStack {
                    TodaysCupView()
                }
            } else {
                OnboardingFlow()
            }
        }
        .font(.ui(17))
        .foregroundStyle(Palette.coffee)
        .tint(Palette.rose)
        .animation(.default, value: model.preferences.hasCompletedOnboarding)
    }
}

#Preview {
    RootView()
        .environment(AppModel())
}
