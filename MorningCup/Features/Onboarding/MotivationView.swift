import SwiftUI

/// Okuma amacı sorusu: birden fazla seçenek seçilebilir. Onboarding'de seçim yapılmadan da
/// geçilebilir ("Şimdilik geç"); Profil'den açıldığında "Kaydet" ile kaydedilir.
struct MotivationView: View {
    enum Mode {
        case onboarding(step: Int, total: Int, onContinue: () -> Void)
        case edit
    }

    let mode: Mode

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Set<ReadingMotivation> = []

    private var isOnboarding: Bool {
        if case .onboarding = mode { return true }
        return false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if case .onboarding(let step, let total, _) = mode {
                    OnboardingProgress(step: step, total: total)
                        .padding(.top, 8)
                }

                QuestionHeader(
                    question: isOnboarding
                        ? String(localized: "Seni en çok ne yakalar?")
                        : String(localized: "Bir yazıda seni en çok ne yakalar?"),
                    reason: String(localized: "Birden fazlasını seçebilirsin. Yazılarını buna göre seçeriz.")
                )

                VStack(spacing: 10) {
                    ForEach(ReadingMotivation.allCases) { motivation in
                        ChoiceCard(
                            title: motivation.title,
                            detail: motivation.detail,
                            isSelected: selection.contains(motivation)
                        ) {
                            toggle(motivation)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            bottomBar
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .bottomBarBackground(Palette.cream)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { selection = model.preferences.motivations }
    }

    @ViewBuilder
    private var bottomBar: some View {
        switch mode {
        case .onboarding(_, _, let onContinue):
            if selection.isEmpty {
                Button {
                    model.preferences.motivations = []
                    onContinue()
                } label: {
                    Text("Şimdilik geç")
                        .font(.ui(16, weight: .medium, relativeTo: .body))
                        .foregroundStyle(Palette.rose)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Capsule().fill(Palette.powder))
                        .contentShape(Capsule())
                }
                .buttonStyle(.pressable)
            } else {
                Button {
                    model.preferences.motivations = selection
                    onContinue()
                } label: {
                    ArrowLabel(title: String(localized: "Devam et"))
                }
                .buttonStyle(.pill)
            }
        case .edit:
            Button("Kaydet") {
                model.preferences.motivations = selection
                dismiss()
            }
            .buttonStyle(.pill)
            .disabled(selection == model.preferences.motivations)
        }
    }

    private func toggle(_ motivation: ReadingMotivation) {
        if selection.contains(motivation) {
            selection.remove(motivation)
        } else {
            selection.insert(motivation)
        }
    }
}

#Preview {
    NavigationStack { MotivationView(mode: .onboarding(step: 1, total: 4) {}) }
        .environment(AppModel())
}
