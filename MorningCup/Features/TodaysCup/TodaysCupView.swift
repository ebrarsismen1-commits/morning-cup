import SwiftUI

struct TodaysCupView: View {
    @Environment(AppModel.self) private var model
    @State private var isReading = false

    var body: some View {
        Group {
            if let issue = model.issue {
                content(for: issue)
            } else if let error = model.loadError {
                ContentUnavailableView {
                    Label("Sayı yüklenemedi", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(error)
                } actions: {
                    Button("Tekrar dene") { model.retryLoading() }
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { model.loadTodaysIssueIfNeeded() }
    }

    private func content(for issue: Issue) -> some View {
        let progress = model.progress.progress(for: issue.id)
        let pages = issue.pages

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(for: issue)
                    .padding(.horizontal, 24)

                MorningScene()
                    .frame(height: 150)
                    .mask(LinearGradient(colors: [.clear, .black, .black], startPoint: .top, endPoint: .init(x: 0.5, y: 0.35)))
                    .padding(.top, 8)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                        ContentRow(
                            number: index + 1,
                            page: page,
                            isDone: progress.isCompleted || index < progress.currentPageIndex,
                            isLast: index == pages.count - 1
                        )
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 32)
                .padding(.bottom, 24)
                .background(
                    UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                        .fill(Palette.card)
                        .ignoresSafeArea(edges: .bottom)
                )
                .offset(y: -28)
                .padding(.bottom, -28)
            }
        }
        .background(alignment: .bottom) {
            Palette.card.frame(height: 200).ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                if progress.isCompleted {
                    model.progress.setPage(0, of: pages.count, for: issue.id)
                }
                isReading = true
            } label: {
                ArrowLabel(title: primaryActionTitle(progress, pageCount: pages.count))
            }
            .buttonStyle(.pill)
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(alignment: .top) {
                // Listenin butonun altında kesilmesi yerine yumuşakça kaybolması için.
                VStack(spacing: 0) {
                    LinearGradient(colors: [Palette.card.opacity(0), Palette.card], startPoint: .top, endPoint: .bottom)
                        .frame(height: 24)
                    Palette.card
                }
                .offset(y: -24)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .fullScreenCover(isPresented: $isReading) {
            ReaderView(issue: issue)
                .font(.ui(17))
                .foregroundStyle(Palette.coffee)
        }
    }

    private func header(for issue: Issue) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(issue.date.issueDateLine)
                    .font(.ui(12, relativeTo: .caption))
                    .tracking(1.5)
                    .foregroundStyle(Palette.coffeeSecondary)
                Spacer()
                Image(systemName: "sun.max")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(Palette.pink)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            }
            .padding(.top, 8)

            // Instrument Serif'in satır aralığı geniş; iki satırı tasarımdaki gibi sıkı tutmak için ayrı yazılır.
            VStack(alignment: .leading, spacing: -14) {
                Text("Good")
                Text("morning.")
            }
            .font(.display(56, relativeTo: .largeTitle))
            .padding(.top, 12)

            Text("Your cup is ready.")
                .font(.display(26, relativeTo: .title2))
                .foregroundStyle(Palette.coffee.opacity(0.85))
                .padding(.top, 8)

            HStack(spacing: 14) {
                Label("\(issue.estimatedMinutes) dk", systemImage: "clock")
                Rectangle().fill(Palette.hairline).frame(width: 1, height: 16)
                Label("\(issue.pages.count) bölüm", systemImage: "square.stack.3d.up")
                if model.progress.progress(for: issue.id).isCompleted {
                    Rectangle().fill(Palette.hairline).frame(width: 1, height: 16)
                    Label("Bitti", systemImage: "checkmark.circle")
                        .foregroundStyle(Palette.sageDeep)
                }
            }
            .font(.ui(15, relativeTo: .subheadline))
            .foregroundStyle(Palette.coffee)
            .padding(.top, 20)
        }
    }

    private func primaryActionTitle(_ progress: IssueProgress, pageCount: Int) -> String {
        if progress.isCompleted { return "Tekrar oku" }
        if progress.isStarted { return "Devam et · \(progress.currentPageIndex + 1)/\(pageCount)" }
        return "Sayıyı başlat"
    }
}

private struct ContentRow: View {
    let number: Int
    let page: IssuePage
    let isDone: Bool
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                NumberBadge(number: number, color: page.accentColor, isDone: isDone)
                    .padding(.top, 2)
                if !isLast {
                    Rectangle()
                        .fill(Palette.hairline)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Kicker(text: page.kicker, color: page.accentColor, locale: page.kickerLocale)
                Text(page.title)
                    .font(.display(21, relativeTo: .headline))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Text(page.readingSeconds.readingDurationText)
                    .font(.ui(12, relativeTo: .caption))
                    .foregroundStyle(Palette.coffeeSecondary)
            }
            .padding(.bottom, 30)

            Spacer(minLength: 0)

            PageArtwork(page: page)
                .frame(width: 60, height: 60)
        }
        .opacity(isDone ? 0.6 : 1)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    let model = AppModel()
    model.preferences.hasCompletedOnboarding = true
    return NavigationStack { TodaysCupView() }
        .environment(model)
}
