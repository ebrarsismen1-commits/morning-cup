import SwiftUI

/// Sayfa sayfa okuma: sağa dokununca ilerler, sol kenara dokununca geri gider.
/// Konum her sayfa değişiminde kaydedilir; kapatıp açınca kaldığı yerden devam eder.
struct ReaderView: View {
    let issue: Issue

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var pageIndex = 0
    @State private var isShowingEnd = false
    @State private var sessionStart: Date?
    /// Açık sayfaya giriş zamanı; story sayfasından ayrılırken okuma davranışı sinyaline çevrilir.
    @State private var pageEnteredAt: Date?
    @State private var narrator = IssueNarrator()
    /// Okur dinlemeyi açtı: sayfa değişince yeni sayfa da okunur, sayfa bitince sıradakine geçilir.
    @State private var isListening = false
    @State private var isShowingListenPaywall = false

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
                        PageView(page: pages[pageIndex], issue: issue)
                            .padding(.horizontal, 26)
                            .padding(.top, 16)
                            .padding(.bottom, 48)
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
            model.updateWidget()
            // Editör bir story'yi kaldırdıysa sayfa sayısı azalmış olabilir; konum sınırlandırılır.
            pageIndex = min(model.progress.progress(for: issue.id).currentPageIndex, pages.count - 1)
            trackPageView()
            beginSession()
            narrator.onPageFinished = { listenToNextPage() }
        }
        .onDisappear {
            if !isShowingEnd { finishPage(pageIndex) }
            endSession()
            stopListening()
        }
        .onChange(of: isShowingEnd) { _, isShowingEnd in
            if isShowingEnd { stopListening() }
        }
        .sheet(isPresented: $isShowingListenPaywall, onDismiss: {
            if model.subscription.isPremium { toggleListening() }
        }) {
            PaywallView(reason: .listening)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
        .onChange(of: scenePhase) { _, phase in
            phase == .active ? beginSession() : endSession()
        }
        .onChange(of: pageIndex) { oldValue, newValue in
            finishPage(oldValue)
            model.progress.setPage(newValue, of: pages.count, for: issue.id)
            model.updateWidget()
            trackPageView()
            if isListening { speakCurrentPage() }
        }
    }

    // MARK: - Sesli dinleme

    private var listenButton: some View {
        Button(action: toggleListening) {
            Image(systemName: listenSymbol)
                .scaledFont(17, weight: .medium, relativeTo: .title3)
                .foregroundStyle(isListening ? Palette.rose : Palette.coffee)
                .frame(width: 44, height: 36)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(listenLabel)
    }

    private var listenSymbol: String {
        switch narrator.state {
        case .speaking: "pause.fill"
        case .paused: "play.fill"
        case .idle: "headphones"
        }
    }

    private var listenLabel: Text {
        switch narrator.state {
        case .speaking: Text("Dinlemeyi duraklat")
        case .paused: Text("Dinlemeye devam et")
        case .idle: Text("Sesli dinle")
        }
    }

    /// Sesli dinleme Premium'a dahildir; ücretsiz okura üyelik ekranı gösterilir.
    private func toggleListening() {
        guard model.subscription.isPremium else {
            isShowingListenPaywall = true
            return
        }
        switch narrator.state {
        case .speaking:
            narrator.pause()
        case .paused:
            narrator.resume()
        case .idle:
            isListening = true
            speakCurrentPage()
        }
    }

    private func speakCurrentPage() {
        narrator.speak(NarrationScript(page: pages[pageIndex], fallbackLanguage: model.preferences.readingLanguage))
    }

    /// Sayfa sonuna kadar dinlendi: sıradaki sayfaya geçilir. Son sayfada dinleme biter; sayı
    /// kendiliğinden bitirilmez.
    private func listenToNextPage() {
        guard isListening, !isShowingEnd, pageIndex < pages.count - 1 else {
            isListening = false
            return
        }
        pageIndex += 1
    }

    private func stopListening() {
        isListening = false
        narrator.stop()
    }

    private var header: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(index <= pageIndex || isShowingEnd ? Palette.rose : Palette.beige)
                        .frame(height: 4)
                }
            }
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                        .scaledFont(18, weight: .medium, relativeTo: .title3)
                        .foregroundStyle(Palette.coffee)
                        .frame(width: 44, height: 36, alignment: .leading)
                }
                .accessibilityLabel("Today’s Cup’a dön")
                Spacer()
                if !isShowingEnd { listenButton }
                Text(isShowingEnd ? "Sayının sonu" : "\(pageIndex + 1) / \(pages.count)")
                    .font(.ui(15, relativeTo: .subheadline).monospacedDigit())
                    .foregroundStyle(Palette.coffeeSecondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            if case .story(let story) = pages[pageIndex] {
                StoryActions(story: story)
            } else {
                Button(action: goBack) {
                    Label("Geri", systemImage: "chevron.backward")
                        .font(.ui(15, relativeTo: .subheadline))
                }
                .foregroundStyle(Palette.coffeeSecondary)
            }

            Spacer(minLength: 8)

            Button(action: goForward) {
                HStack(spacing: 6) {
                    if pageIndex == pages.count - 1 {
                        Text("Bitir")
                    }
                    Image(systemName: "arrow.forward")
                        .scaledFont(15, weight: .semibold, relativeTo: .subheadline)
                }
                .font(.ui(15, weight: .medium, relativeTo: .subheadline))
                .foregroundStyle(.white)
                .padding(.horizontal, pageIndex == pages.count - 1 ? 20 : 16)
                .frame(height: 46)
                .background(Capsule().fill(Palette.rose))
            }
            .accessibilityLabel(pageIndex == pages.count - 1 ? "Sayıyı bitir" : "Sonraki bölüm")
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Palette.beige.ignoresSafeArea(edges: [.horizontal, .bottom]))
    }

    private func goForward() {
        if pageIndex < pages.count - 1 {
            pageIndex += 1
        } else {
            if !model.progress.progress(for: issue.id).isCompleted {
                model.events.track(.issueCompleted, issueID: issue.id)
            }
            model.progress.complete(issue.id)
            finishPage(pageIndex)
            model.updateWidget()
            // Bugün okundu; bu sabahın hatırlatması gerekmez, ücretsiz hak bittiyse haftanın kalanı da.
            Task { await model.refreshReminders() }
            isShowingEnd = true
        }
    }

    private func goBack() {
        guard pageIndex > 0 else { return }
        pageIndex -= 1
    }

    private func trackPageView() {
        pageEnteredAt = .now
        model.events.track(.pageViewed, issueID: issue.id, storyID: pages[pageIndex].id, value: String(pageIndex))
        // Okunan story'ler sonraki sayılarda tekrar seçilmesin diye işaretlenir.
        if case .story(let story) = pages[pageIndex] { model.markRead(story.id) }
    }

    /// Story sayfasında geçen süreyi öğrenilmiş ilgiye işler (sonuna kadar okundu ya da hızla geçildi).
    private func finishPage(_ index: Int) {
        guard let enteredAt = pageEnteredAt, pages.indices.contains(index), case .story(let story) = pages[index] else { return }
        pageEnteredAt = nil
        model.recordReading(story, seconds: Date.now.timeIntervalSince(enteredAt))
    }

    /// Aktif ana okuma süresi: Reader ön plandayken geçen süre.
    private func beginSession() {
        if sessionStart == nil { sessionStart = .now }
    }

    private func endSession() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        let seconds = Int(Date.now.timeIntervalSince(start))
        guard seconds > 0 else { return }
        model.events.track(.readingSession, issueID: issue.id, value: String(seconds))
    }
}

/// Story sayfasının alt eylemleri: kaydet, daha fazla/daha az buna benzer, paylaş.
private struct StoryActions: View {
    let story: Story

    @Environment(AppModel.self) private var model

    var body: some View {
        let isSaved = model.saved.isSaved(story.id)
        let signal = model.feedback.signal(for: story.id)

        ActionButton(title: String(localized: "Kaydet"), symbol: isSaved ? "bookmark.fill" : "bookmark", isActive: isSaved) {
            model.toggleSaved(story)
        }
        .accessibilityLabel(isSaved ? "Kayıtlardan kaldır" : "Kaydet")

        ActionButton(title: String(localized: "Daha fazla"), symbol: signal == .more ? "hand.thumbsup.fill" : "hand.thumbsup", isActive: signal == .more) {
            model.toggleFeedback(.more, for: story)
        }
        .accessibilityLabel("Daha fazla buna benzer")

        ActionButton(title: String(localized: "Daha az"), symbol: signal == .less ? "hand.thumbsdown.fill" : "hand.thumbsdown", isActive: signal == .less) {
            model.toggleFeedback(.less, for: story)
        }
        .accessibilityLabel("Daha az buna benzer")

        // Paylaşılan şey yazının "Akılda kalsın" kartıdır; yanında uygulamanın bağlantısı gider.
        ShareLink(
            item: KeyIdeaShare(story: story),
            subject: Text(story.title),
            message: Text(verbatim: "\(story.title)\n\(LegalLinks.appStore.absoluteString)"),
            preview: SharePreview(story.title, image: Image(systemName: "cup.and.saucer.fill"))
        ) {
            ActionLabel(title: String(localized: "Paylaş"), symbol: "square.and.arrow.up", isActive: false)
        }
        .accessibilityLabel(String(localized: "Paylaş"))
    }
}

private struct ActionButton: View {
    let title: String
    let symbol: String
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ActionLabel(title: title, symbol: symbol, isActive: isActive)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isActive)
    }
}

/// Alt çubuktaki eylem. Erişilebilirlik metin boyutlarında yazılar sığmaz ve kesilirdi; o zaman
/// yalnızca simge kalır (çubuklarda iOS'un yaptığı gibi), basılı tutunca büyük içerik görüntüleyicisi
/// adı gösterir. VoiceOver her boyutta butonun erişilebilirlik adını okur.
private struct ActionLabel: View {
    let title: String
    let symbol: String
    let isActive: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .scaledFont(18, relativeTo: .title3)
                .frame(minHeight: 22)
            if !dynamicTypeSize.isAccessibilitySize {
                Text(title)
                    .font(.ui(11, relativeTo: .caption2))
                    .lineLimit(1)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .foregroundStyle(isActive ? Palette.rose : Palette.coffeeSecondary)
        .frame(minWidth: 58, minHeight: 46)
        .contentShape(Rectangle())
        .accessibilityShowsLargeContentViewer {
            Label(title, systemImage: symbol)
        }
    }
}

private struct PageView: View {
    let page: IssuePage
    let issue: Issue

    var body: some View {
        switch page {
        case .story(let story): StoryPageView(story: story, reasons: issue.reasons?[story.id])
        case .todayILearned(let til): TodayILearnedPageView(til: til)
        case .question(let question): QuestionPageView(question: question, issueID: issue.id)
        }
    }
}

#Preview {
    @Previewable @State var model = AppModel()
    Group {
        if let issue = model.issue {
            ReaderView(issue: issue)
        } else {
            ProgressView()
        }
    }
    .environment(model)
    .task { model.loadTodaysIssueIfNeeded() }
}
