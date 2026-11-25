import SwiftUI

/// Onboarding'in son adımı: cevaplara göre seçilen ilk sayının içindekiler sayfası.
/// Okur dört sorunun karşılığını hemen görür; sayının kendisi de Bugün ekranında aynen açılır.
struct FirstIssuePreviewView: View {
    let onStart: () -> Void

    @Environment(AppModel.self) private var model
    @State private var state: LoadState = .loading

    private enum LoadState {
        case loading
        case ready(Issue)
        case unavailable
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                switch state {
                case .loading:
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sayın hazırlanıyor…")
                            .font(.display(38, relativeTo: .largeTitle))
                        ProgressView()
                    }
                    .padding(.top, 40)
                case .ready(let issue):
                    content(for: issue)
                case .unavailable:
                    QuestionHeader(
                        question: String(localized: "Tercihlerin kaydedildi."),
                        reason: String(localized: "Bugünün sayısı henüz hazırlanıyor. Hazır olduğunda seni Bugün ekranında bekliyor olacak.")
                    )
                    .padding(.top, 40)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button(action: onStart) {
                ArrowLabel(title: String(localized: "Sayıma başla"))
            }
            .buttonStyle(.pill)
            .disabled(isLoading)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .bottomBarBackground(Palette.cream)
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // Seçimin bir an "hazırlandığı" hissedilsin diye kısa bir bekleme; seçim anında biter.
            async let issue = model.previewFirstIssue()
            try? await Task.sleep(for: .milliseconds(700))
            if let issue = await issue {
                withAnimation(.easeOut(duration: 0.3)) { state = .ready(issue) }
            } else {
                state = .unavailable
            }
        }
    }

    private var isLoading: Bool {
        if case .loading = state { return true }
        return false
    }

    @ViewBuilder
    private func content(for issue: Issue) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("İlk sayın hazır.")
                .font(.display(44, relativeTo: .largeTitle))
                .lineSpacing(0)
                .accessibilityAddTraits(.isHeader)
                .entrance(0)
            Text(summary(for: issue))
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .fixedSize(horizontal: false, vertical: true)
                .entrance(1)
        }
        .padding(.top, 24)

        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(issue.pages.enumerated()), id: \.element.id) { index, page in
                VStack(alignment: .leading, spacing: 8) {
                    Text(page.title)
                        .font(.display(22, relativeTo: .headline))
                        .lineSpacing(0)
                        .fixedSize(horizontal: false, vertical: true)
                    (Text(page.kicker).foregroundStyle(page.accentColor)
                        + Text(" · \(page.readingSeconds.readingDurationText)").foregroundStyle(Palette.coffeeSecondary))
                        .font(.ui(15, relativeTo: .subheadline))
                }
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .entrance(index + 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.card))

        Text("Her sabah yeni bir sayı. Bitirdiğinde gerçekten bitiyor; sonsuz akış yok.")
            .font(.displayItalic(24, relativeTo: .title3))
            .fixedSize(horizontal: false, vertical: true)
            .entrance(issue.pages.count + 2)
    }

    private func summary(for issue: Issue) -> String {
        let minutes = issue.estimatedMinutes
        let sections = issue.pages.count
        guard let motivation = model.preferences.motivation else {
            return String(localized: "\(minutes) dakikalık, \(sections) bölümlük bir seçki.")
        }
        return String(localized: "\(motivation.readerType) bir okur için \(minutes) dakikalık, \(sections) bölümlük bir seçki.")
    }
}
