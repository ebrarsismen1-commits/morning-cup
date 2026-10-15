import SwiftUI

/// Açık tamamlanma ekranı. Otomatik yeni içerik başlatmaz.
struct EndOfIssueView: View {
    let issue: Issue
    let onClose: () -> Void

    @Environment(AppModel.self) private var model

    private var learned: Bool? {
        model.progress.progress(for: issue.id).learnedSomethingNew
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            CupMark(size: 120)

            Text("That’s it\nfor today.")
                .font(.display(52, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
                .padding(.top, 16)

            Text("Bugünün sayısını bitirdin.\nYeni sayın yarın sabah hazır olacak.")
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 12)

            learnedCard
                .padding(.top, 32)

            Spacer()

            Button(action: onClose) {
                Label("Ana ekrana dön", systemImage: "house")
            }
            .buttonStyle(.pill)
        }
        .padding(24)
        .background(alignment: .bottom) {
            HStack {
                Image(systemName: "camera.macro")
                Spacer()
                Image(systemName: "camera.macro")
            }
            .font(.system(size: 40))
            .foregroundStyle(Palette.pink.opacity(0.35))
            .padding(.horizontal, 8)
            .padding(.bottom, 110)
            .accessibilityHidden(true)
        }
        .animation(.default, value: learned)
    }

    private var learnedCard: some View {
        VStack(spacing: 14) {
            Text("Bugün yeni bir şey öğrendin mi?")
                .font(.display(26, relativeTo: .title3))
                .multilineTextAlignment(.center)
            if let learned {
                Text(learned ? "Harika, bunu duymak güzel." : "Teşekkürler, yarın daha iyisini hedefliyoruz.")
                    .font(.ui(14, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
            } else {
                HStack(spacing: 10) {
                    answerButton("Evet", value: true)
                    answerButton("Pek değil", value: false)
                }
                Text("İsteğe bağlı")
                    .font(.ui(12, relativeTo: .caption))
                    .foregroundStyle(Palette.coffeeSecondary.opacity(0.8))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.card))
    }

    private func answerButton(_ title: String, value: Bool) -> some View {
        Button(title) {
            model.progress.recordLearned(value, for: issue.id)
            model.events.track(.learnedAnswered, issueID: issue.id, value: String(value))
        }
            .font(.ui(15, weight: .medium, relativeTo: .subheadline))
            .foregroundStyle(Palette.rose)
            .padding(.horizontal, 22)
            .padding(.vertical, 10)
            .background(Capsule().fill(Palette.powder.opacity(0.45)))
    }
}
