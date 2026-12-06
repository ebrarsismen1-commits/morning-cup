import SwiftUI

/// Açık tamamlanma ekranı. Otomatik yeni içerik başlatmaz.
struct EndOfIssueView: View {
    let issue: Issue
    let onClose: () -> Void

    @Environment(AppModel.self) private var model
    /// Hatırlatma bir kez, "Yeni bir şey öğrendin mi?" cevaplandıktan sonra önerilir.
    @State private var offersReminder = false
    @State private var isShowingQuiz = false

    /// Bugünkü yazılardan üretilen mini sınav; sayı için sabittir.
    private var quiz: IssueQuiz { IssueQuiz(issue: issue) }

    private var learned: Bool? {
        model.progress.progress(for: issue.id).learnedSomethingNew
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            CupMark(size: 120)
                .entrance(0)

            Text("That’s it\nfor today.")
                .displayFont(52, relativeTo: .largeTitle)
                .lineSpacing(0)
                .multilineTextAlignment(.center)
                .padding(.top, 16)

            Text("Bugünün sayısını bitirdin.\nYeni sayın yarın sabah hazır olacak.")
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .multilineTextAlignment(.center)
                .padding(.top, 12)

            Group {
                if offersReminder, learned != nil {
                    // Cevaptan sonra kart kaybolunca yerini boş bırakmaz; öğrenme kartı gelir.
                    ReminderOfferCard {
                        withAnimation(.easeOut(duration: 0.4)) { offersReminder = false }
                    }
                } else {
                    learnedCard
                }
            }
            .padding(.top, 32)

            Spacer()

            if !quiz.isEmpty {
                Button {
                    isShowingQuiz = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checklist")
                            .scaledFont(15, weight: .medium, relativeTo: .subheadline)
                        if let score = model.progress.progress(for: issue.id).quizCorrectCount {
                            Text("Mini sınav · \(score)/\(quiz.questions.count) doğru")
                        } else {
                            Text("Mini sınavı çöz")
                        }
                    }
                    .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .padding(.bottom, 6)
            }

            Button(action: onClose) {
                Label("Ana ekrana dön", systemImage: "house")
            }
            .buttonStyle(.pill)
        }
        .padding(24)
        .animation(.default, value: learned)
        .sheet(isPresented: $isShowingQuiz) {
            MiniQuizView(issue: issue, quiz: quiz)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
        .onAppear {
            let reminders = model.reminders
            offersReminder = !reminders.isEnabled && !reminders.wasOffered && reminders.authorization != .denied
        }
    }

    private var learnedCard: some View {
        VStack(spacing: 18) {
            Text("Bugün yeni bir şey öğrendin mi?")
                .displayFont(26, relativeTo: .title3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let learned {
                Text(learned ? "Harika, bunu duymak güzel." : "Teşekkürler, yarın daha iyisini hedefliyoruz.")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffee)
            } else {
                HStack(spacing: 10) {
                    answerButton(String(localized: "Evet"), value: true)
                    answerButton(String(localized: "Pek değil"), value: false)
                }
                Text("İsteğe bağlı")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
    }

    private func answerButton(_ title: String, value: Bool) -> some View {
        Button(title) {
            model.progress.recordLearned(value, for: issue.id)
            model.events.track(.learnedAnswered, issueID: issue.id, value: String(value))
        }
            .font(.ui(15, weight: .medium, relativeTo: .subheadline))
            .foregroundStyle(Palette.rose)
            .padding(.horizontal, 24)
            .frame(minHeight: 44)
            .background(Capsule().fill(Palette.powder))
            .buttonStyle(.pressable)
    }
}
