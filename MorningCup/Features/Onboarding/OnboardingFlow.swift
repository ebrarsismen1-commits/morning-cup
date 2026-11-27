import SwiftUI

/// Hoş geldin → (okuma dili) → okuma amacı → ilgi alanları → gündemle ilişki → sürpriz → ilk sayının önizlemesi.
/// Okuma dili adımı yalnızca içeriği hazır birden fazla dil varken gösterilir.
/// Cevaplar seçildikçe kaydedilir; geri dönüldüğünde önceki seçim görünür.
struct OnboardingFlow: View {
    static let questionCount = 4

    @Environment(AppModel.self) private var model
    @State private var path: [OnboardingStep] = []

    var body: some View {
        @Bindable var preferences = model.preferences

        NavigationStack(path: $path) {
            WelcomeView { path.append(AppLocale.availableContentLanguages.count > 1 ? .language : .motivation) }
                .navigationDestination(for: OnboardingStep.self) { step in
                    switch step {
                    case .language:
                        ReadingLanguageView(mode: .onboarding { path.append(.motivation) })
                    case .motivation:
                        QuestionScreen(
                            question: String(localized: "Bir yazıda seni en çok ne yakalar?"),
                            reason: String(localized: "Sayındaki yazıları bu açıdan seçeceğiz. İstediğin zaman Profil'den değiştirebilirsin."),
                            mode: .onboarding(step: 1, total: Self.questionCount) { path.append(.interests) },
                            selection: motivationBinding
                        )
                    case .interests:
                        InterestsView(mode: .onboarding(step: 2, total: Self.questionCount)) {
                            path.append(.newsAppetite)
                        }
                    case .newsAppetite:
                        QuestionScreen(
                            question: String(localized: "Gündemle aran nasıl?"),
                            reason: String(localized: "Her sayıda iki önemli gelişme var. Hangi tonda olacağını sen belirle."),
                            mode: .onboarding(step: 3, total: Self.questionCount) { path.append(.surprise) },
                            selection: $preferences.newsAppetite
                        )
                    case .surprise:
                        QuestionScreen(
                            question: String(localized: "Seni ne kadar şaşırtalım?"),
                            reason: String(localized: "Morning Cup seni yalnızca bildiğin konulara kapatmaz. Ne kadar keşif istediğini söyle."),
                            mode: .onboarding(step: 4, total: Self.questionCount) { path.append(.preview) },
                            selection: $preferences.surprise
                        )
                    case .preview:
                        FirstIssuePreviewView {
                            model.completeOnboarding()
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
    case language
    case motivation
    case interests
    case newsAppetite
    case surprise
    case preview
}
