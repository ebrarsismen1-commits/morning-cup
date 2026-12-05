import SwiftUI

/// Sayı sonundaki mini sınav: bugünkü yazılardan en fazla üç soru, her biri tek dokunuşla cevaplanır.
/// İsteğe bağlıdır; sonuç yalnızca cihazda (ve hesap eşitlemesinde) tutulur.
struct MiniQuizView: View {
    let issue: Issue
    let quiz: IssueQuiz

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    @State private var selection: Int?
    @State private var correctCount = 0
    @State private var isFinished = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Mini sınav")
                    .font(.ui(15, weight: .semibold, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .scaledFont(15, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(Palette.coffee)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Kapat"))
            }

            if isFinished {
                result
            } else if quiz.questions.indices.contains(index) {
                question(quiz.questions[index])
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.cream.ignoresSafeArea())
    }

    private func question(_ question: QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Soru \(index + 1)/\(quiz.questions.count)")
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffeeSecondary)
                    Text(question.prompt)
                        .displayFont(28, relativeTo: .title2)
                        .lineSpacing(0)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)

                    VStack(spacing: 10) {
                        ForEach(Array(question.options.enumerated()), id: \.offset) { offset, option in
                            QuizOptionRow(
                                text: option,
                                state: optionState(offset, in: question)
                            ) {
                                answer(offset, in: question)
                            }
                            .disabled(selection != nil)
                        }
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if selection != nil {
                Button {
                    advance()
                } label: {
                    ArrowLabel(title: index + 1 < quiz.questions.count ? String(localized: "Sonraki soru") : String(localized: "Sonucu gör"))
                }
                .buttonStyle(.pill)
                .transition(.opacity)
            }
        }
        .id(question.id)
    }

    private var result: some View {
        VStack(spacing: 14) {
            Spacer()
            CupMark(size: 96)
            Text("\(correctCount)/\(quiz.questions.count) doğru")
                .displayFont(44, relativeTo: .largeTitle)
                .lineSpacing(0)
            Text(correctCount == quiz.questions.count
                 ? "Hepsini bildin. Bugünün sayısı aklında."
                 : "Güzel bir tekrar oldu. Yarın yeni sorularla görüşürüz.")
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Kapat") { dismiss() }
                .buttonStyle(.pill)
        }
        .frame(maxWidth: .infinity)
    }

    private func optionState(_ offset: Int, in question: QuizQuestion) -> QuizOptionRow.State {
        guard let selection else { return .open }
        if offset == question.answerIndex { return .correct }
        return offset == selection ? .wrong : .dimmed
    }

    private func answer(_ offset: Int, in question: QuizQuestion) {
        guard selection == nil else { return }
        withAnimation(.easeOut(duration: 0.2)) { selection = offset }
        if offset == question.answerIndex { correctCount += 1 }
    }

    private func advance() {
        withAnimation(.easeOut(duration: 0.25)) {
            if index + 1 < quiz.questions.count {
                index += 1
                selection = nil
            } else {
                model.progress.recordQuiz(correct: correctCount, for: issue.id)
                isFinished = true
            }
        }
    }
}

/// Bir cevap seçeneği. Cevaplandıktan sonra doğru olan yeşil, yanlış seçilen gül rengiyle işaretlenir;
/// durum yalnızca renkle değil simgeyle de gösterilir.
private struct QuizOptionRow: View {
    enum State { case open, correct, wrong, dimmed }

    let text: String
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(text)
                    .font(.ui(17, relativeTo: .body))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let symbol {
                    Image(systemName: symbol)
                        .scaledFont(15, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(state == .correct ? Palette.sageDeep : Palette.rose)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(Palette.coffee)
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill))
            .opacity(state == .dimmed ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityValue(accessibilityValue)
    }

    private var symbol: String? {
        switch state {
        case .correct: "checkmark"
        case .wrong: "xmark"
        case .open, .dimmed: nil
        }
    }

    private var fill: Color {
        switch state {
        case .correct: Palette.sage
        case .wrong: Palette.powder
        case .open, .dimmed: Palette.beige
        }
    }

    private var accessibilityValue: Text {
        switch state {
        case .correct: Text("Doğru cevap")
        case .wrong: Text("Yanlış cevap")
        case .open, .dimmed: Text(verbatim: "")
        }
    }
}
