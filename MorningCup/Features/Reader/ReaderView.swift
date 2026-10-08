import SwiftUI

/// Sayfa sayfa okuma: sağa dokununca ilerler, sol kenara dokununca geri gider.
/// Konum her sayfa değişiminde kaydedilir; kapatıp açınca kaldığı yerden devam eder.
struct ReaderView: View {
    let issue: Issue

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var pageIndex = 0
    @State private var isShowingEnd = false

    private var pages: [IssuePage] { issue.pages }

    var body: some View {
        VStack(spacing: 0) {
            header

            if isShowingEnd {
                EndOfIssueView(issue: issue) { dismiss() }
                    .transition(.opacity)
            } else {
                GeometryReader { proxy in
                    ScrollView {
                        PageView(page: pages[pageIndex], issueID: issue.id)
                            .padding(.horizontal, 24)
                            .padding(.top, 12)
                            .padding(.bottom, 32)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .id(pageIndex)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        if location.x < proxy.size.width * 0.3 { goBack() } else { goForward() }
                    }
                }
                .transition(.opacity)

                footer
            }
        }
        .background(Palette.cream.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.2), value: pageIndex)
        .animation(.easeInOut(duration: 0.2), value: isShowingEnd)
        .onAppear {
            model.progress.start(issue.id)
            pageIndex = model.progress.progress(for: issue.id).currentPageIndex
        }
        .onChange(of: pageIndex) { _, newValue in
            model.progress.setPage(newValue, of: pages.count, for: issue.id)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(index <= pageIndex || isShowingEnd ? Palette.rose : Palette.hairline)
                        .frame(height: 3)
                }
            }
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Palette.coffee)
                        .frame(width: 44, height: 36, alignment: .leading)
                }
                .accessibilityLabel("Today’s Cup’a dön")
                Spacer()
                Text(isShowingEnd ? "Sayının sonu" : "\(pageIndex + 1) / \(pages.count)")
                    .font(.ui(13, relativeTo: .footnote).monospacedDigit())
                    .foregroundStyle(Palette.coffeeSecondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var footer: some View {
        HStack {
            Button(action: goBack) {
                Label("Geri", systemImage: "chevron.left")
                    .font(.ui(15, relativeTo: .subheadline))
            }
            .foregroundStyle(Palette.coffeeSecondary)
            .opacity(pageIndex == 0 ? 0.35 : 1)
            .disabled(pageIndex == 0)

            Spacer()

            Button(action: goForward) {
                HStack(spacing: 6) {
                    Text(pageIndex == pages.count - 1 ? "Bitir" : "İleri")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .medium))
                }
                .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 11)
                .background(Capsule().fill(Palette.rose))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Palette.cream)
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.hairline).frame(height: 1)
        }
    }

    private func goForward() {
        if pageIndex < pages.count - 1 {
            pageIndex += 1
        } else {
            model.progress.complete(issue.id)
            isShowingEnd = true
        }
    }

    private func goBack() {
        guard pageIndex > 0 else { return }
        pageIndex -= 1
    }
}

private struct PageView: View {
    let page: IssuePage
    let issueID: String

    var body: some View {
        switch page {
        case .story(let story): StoryPageView(story: story)
        case .todayILearned(let til): TodayILearnedPageView(til: til)
        case .question(let question): QuestionPageView(question: question, issueID: issueID)
        }
    }
}

#Preview {
    if let issue = try? BundledIssueProvider().todaysIssue(for: []) {
        ReaderView(issue: issue)
            .environment(AppModel())
    }
}
