import SwiftUI

struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            WelcomeView()
                .navigationDestination(for: OnboardingStep.self) { step in
                    switch step {
                    case .interests:
                        InterestsView(mode: .onboarding) {
                            model.preferences.hasCompletedOnboarding = true
                        }
                    }
                }
        }
    }
}

enum OnboardingStep: Hashable {
    case interests
}
