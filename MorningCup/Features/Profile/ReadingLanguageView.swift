import SwiftUI

/// "Hangi dilde okumak istersin?": sayıdaki yazıların dili. Yalnızca içeriği hazır diller
/// (`AppLocale.availableContentLanguages`) listelenir; tek dil varken bu ekran hiç gösterilmez.
///
/// Menü dili ayrıdır ve iOS'un uygulama başına dil ayarında kalır; ekrandaki düğme o sayfayı açar.
/// Profil'den yapılan değişiklik bugünün sayısına da hemen uygulanır (`AppModel.changeReadingLanguage`).
struct ReadingLanguageView: View {
    enum Mode {
        case onboarding(onContinue: () -> Void)
        case edit
    }

    let mode: Mode

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                QuestionHeader(question: String(localized: "Hangi dilde okumak istersin?"), reason: reason)
                    .padding(.top, 8)

                VStack(spacing: 10) {
                    ForEach(AppLocale.availableContentLanguages, id: \.self) { language in
                        ChoiceCard(
                            title: AppLocale.nativeName(of: language),
                            detail: localizedName(of: language),
                            isSelected: model.preferences.readingLanguage == language
                        ) {
                            choose(language)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Menüler telefonunun dilinde. Değiştirmek için iOS Ayarlar'da Morning Cup → Dil'i aç.")
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Menü dilini değiştir") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .underline()
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reason: String {
        switch mode {
        case .onboarding:
            String(localized: "Sayındaki yazılar bu dilde olacak. İstediğin zaman Profil'den değiştirebilirsin.")
        case .edit:
            String(localized: "Bugünün sayısı da hemen bu dilde hazırlanır; okuman baştan başlar.")
        }
    }

    /// Menü dilindeki adı; dilin kendi adıyla aynıysa boş bırakılır.
    private func localizedName(of language: String) -> String {
        let name = AppLocale.current.localizedString(forLanguageCode: language)?.capitalized(with: AppLocale.current) ?? ""
        return name == AppLocale.nativeName(of: language) ? "" : name
    }

    private func choose(_ language: String) {
        switch mode {
        case .onboarding: model.preferences.contentLanguage = language
        case .edit: model.changeReadingLanguage(to: language)
        }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            switch mode {
            case .onboarding(let onContinue): onContinue()
            case .edit: dismiss()
            }
        }
    }
}
