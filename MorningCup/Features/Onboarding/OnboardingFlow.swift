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
                            question: String(localized: "Seni en çok ne yakalar?"),
                            reason: String(localized: "Yazılarını buna göre seçeriz."),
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
                            reason: String(localized: "Her sayıda 2 önemli gelişme var. Tonunu sen seç."),
                            mode: .onboarding(step: 3, total: Self.questionCount) { path.append(.surprise) },
                            selection: $preferences.newsAppetite
                        )
                    case .surprise:
                        QuestionScreen(
                            question: String(localized: "Seni ne kadar şaşırtalım?"),
                            reason: String(localized: "Arada seçmediğin konulardan da yazı gelir. Ne sıklıkla olsun?"),
                            mode: .onboarding(step: 4, total: Self.questionCount) { path.append(.preview) },
                            selection: $preferences.surprise
                        )
                    case .preview:
                        FirstIssuePreviewView {
                            if model.shouldOfferTrialAfterOnboarding {
                                path.append(.trialOffer)
                            } else {
                                model.completeOnboarding()
                            }
                        }
                    case .trialOffer:
                        // Atlanabilir deneme teklifi: denemeyi başlatan da "ücretsiz planla devam" diyen de
                        // Bugün ekranına geçer. Gösterildiği an kaydedilir; bir daha sunulmaz.
                        PaywallView(reason: .onboarding) {
                            model.completeOnboarding()
                        }
                        .toolbar(.hidden, for: .navigationBar)
                        .onAppear { model.preferences.hasSeenTrialOffer = true }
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
    case trialOffer
}
