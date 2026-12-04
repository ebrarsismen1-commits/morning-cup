import SwiftUI

/// Onboarding'de sorulan ve Profil'den değiştirilebilen tek seçimli tercihler.
nonisolated protocol ProfileChoice: CaseIterable, Identifiable, Hashable where AllCases: RandomAccessCollection {
    var title: String { get }
    var detail: String { get }
}

extension ReadingMotivation: ProfileChoice {}
extension NewsAppetite: ProfileChoice {}
extension SurpriseLevel: ProfileChoice {}

/// Onboarding'in üstündeki ilerleme: kaçıncı sorudasın, kaç soru kaldı.
struct OnboardingProgress: View {
    let step: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...total, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? Palette.rose : Palette.beige)
                    .frame(height: 4)
            }
        }
        .animation(.easeOut(duration: 0.3), value: step)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Soru \(step) / \(total)")
    }
}

/// Bir sorunun başlığı ve neden sorulduğu.
struct QuestionHeader: View {
    let question: String
    let reason: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(question)
                .displayFont(38, relativeTo: .largeTitle)
                .lineSpacing(0)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(reason)
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Seçeneğin kartı: başlık, altında ne anlama geldiği. Seçiliyken gül rengine döner.
struct ChoiceCard: View {
    let title: String
    let detail: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.ui(17, weight: .semibold, relativeTo: .headline))
                    Text(detail)
                        .font(.ui(15, relativeTo: .subheadline))
                        .opacity(0.85)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .scaledFont(15, weight: .semibold, relativeTo: .subheadline)
                    .opacity(isSelected ? 1 : 0)
            }
            .foregroundStyle(isSelected ? .white : Palette.coffee)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? Palette.rose : Palette.beige)
            )
            .animation(.easeOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.pressable)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Tek seçimli soru ekranı. Onboarding'de seçim yapılınca kısa bir duraksamayla sonraki soruya geçer;
/// Profil'den açıldığında seçim kaydedilir ve ekran kapanır.
struct QuestionScreen<Choice: ProfileChoice>: View {
    enum Mode {
        case onboarding(step: Int, total: Int, onContinue: () -> Void)
        case edit
    }

    let question: String
    let reason: String
    let mode: Mode
    @Binding var selection: Choice

    /// Onboarding'de okurun bu soruda bir şey seçip seçmediği; seçmeden geçerse varsayılan kalır.
    @State private var hasChosen = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if case .onboarding(let step, let total, _) = mode {
                    OnboardingProgress(step: step, total: total)
                        .padding(.top, 8)
                }

                QuestionHeader(question: question, reason: reason)

                VStack(spacing: 10) {
                    ForEach(Array(Choice.allCases)) { choice in
                        ChoiceCard(
                            title: choice.title,
                            detail: choice.detail,
                            isSelected: isShowingSelected(choice)
                        ) {
                            choose(choice)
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
            if case .onboarding(_, _, let onContinue) = mode {
                Button(action: onContinue) {
                    Text("Şimdilik geç")
                        .font(.ui(16, weight: .medium, relativeTo: .body))
                        .foregroundStyle(Palette.rose)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Capsule().fill(Palette.powder))
                        .contentShape(Capsule())
                }
                .buttonStyle(.pressable)
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .bottomBarBackground(Palette.cream)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Onboarding'de varsayılan değer okur seçmeden işaretli görünmez; Profil'de mevcut tercih görünür.
    private func isShowingSelected(_ choice: Choice) -> Bool {
        switch mode {
        case .onboarding: hasChosen && selection == choice
        case .edit: selection == choice
        }
    }

    private func choose(_ choice: Choice) {
        selection = choice
        hasChosen = true
        switch mode {
        case .onboarding(_, _, let onContinue):
            // Seçimin görülmesi için kısa bir an bekler, sonra geçer.
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                onContinue()
            }
        case .edit:
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                dismiss()
            }
        }
    }
}
