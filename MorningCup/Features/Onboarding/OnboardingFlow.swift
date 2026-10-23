import SwiftUI

/// Hoş geldin → okuma amacı → ilgi alanları → gündemle ilişki → sürpriz → ilk sayının önizlemesi.
/// Cevaplar seçildikçe kaydedilir; geri dönüldüğünde önceki seçim görünür.
struct OnboardingFlow: View {
    static let questionCount = 4

    @Environment(AppModel.self) private var model
    @State private var path: [OnboardingStep] = []

    var body: some View {
        @Bindable var preferences = model.preferences

        NavigationStack(path: $path) {
            WelcomeView { path.append(.motivation) }
                .navigationDestination(for: OnboardingStep.self) { step in
                    switch step {
                    case .motivation:
                        QuestionScreen(
                            question: "Bir yazıda seni en çok ne yakalar?",
                            reason: "Sayındaki yazıları bu açıdan seçeceğiz. İstediğin zaman Profil'den değiştirebilirsin.",
                            mode: .onboarding(step: 1, total: Self.questionCount) { path.append(.interests) },
                            selection: motivationBinding
                        )
                    case .interests:
                        InterestsView(mode: .onboarding(step: 2, total: Self.questionCount)) {
                            path.append(.newsAppetite)
                        }
                    case .newsAppetite:
                        QuestionScreen(
                            question: "Gündemle aran nasıl?",
                            reason: "Her sayıda iki önemli gelişme var. Hangi tonda olacağını sen belirle.",
                            mode: .onboarding(step: 3, total: Self.questionCount) { path.append(.surprise) },
                            selection: $preferences.newsAppetite
                        )
                    case .surprise:
                        QuestionScreen(
                            question: "Seni ne kadar şaşırtalım?",
                            reason: "Morning Cup seni yalnızca bildiğin konulara kapatmaz. Ne kadar keşif istediğini söyle.",
                            mode: .onboarding(step: 4, total: Self.questionCount) { path.append(.preview) },
                            selection: $preferences.surprise
                        )
                    case .preview:
                        FirstIssuePreviewView {
                            model.preferences.hasCompletedOnboarding = true
                        }
                    }
                }
        }
    }

    /// Okuma amacı isteğe bağlıdır; okur geçerse boş kalır ve seçimi etkilemez.
    private var motivationBinding: Binding<ReadingMotivation> {
        Binding(
            get: { model.preferences.motivation ?? .stayInformed },
            set: { model.preferences.motivation = $0 }
        )
    }
}

enum OnboardingStep: Hashable {
    case motivation
    case interests
    case newsAppetite
    case surprise
    case preview
}
