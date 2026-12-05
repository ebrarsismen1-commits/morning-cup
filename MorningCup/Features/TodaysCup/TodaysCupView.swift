import SwiftUI

struct TodaysCupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var isReading = false
    @State private var isShowingPaywall = false

    var body: some View {
        Group {
            switch model.issueState {
            case .ready(let issue):
                content(for: issue)
            case .delayed:
                IssueStatusView(
                    symbol: nil,
                    title: String(localized: "Bugünün sayısı\nbiraz gecikti."),
                    message: String(localized: "Bugün için onaylanmış içerikler henüz hazır değil. Hazır olduğunda sayın burada olacak.")
                ) { model.retryLoading() }
            case .failed(let error):
                IssueStatusView(
                    symbol: "exclamationmark.triangle",
                    title: String(localized: "Sayı yüklenemedi."),
                    message: error
                ) { model.retryLoading() }
            case .loading:
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { model.loadTodaysIssueIfNeeded() }
        .onChange(of: model.isContinueReadingRequested, initial: true) { _, _ in openReaderIfRequested() }
        .onChange(of: model.issue?.id) { _, _ in openReaderIfRequested() }
        .onChange(of: scenePhase) { _, phase in
            // Uygulama gece açık kaldıysa yeni günün sayısına geçilir.
            if phase == .active { model.loadTodaysIssueIfNeeded() }
        }
    }

    private func content(for issue: Issue) -> some View {
        let progress = model.progress.progress(for: issue.id)
        let pages = issue.pages
        let access = model.access(to: issue)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(for: issue)
                    .padding(.horizontal, 24)

                // Sahne ve kart yan güvenli alanlara da uzanır (iPhone Duo'da kamera sütunu).
                MorningScene()
                    .frame(height: 150)
                    .ignoresSafeArea(edges: .horizontal)
                    .padding(.top, 8)

                VStack(alignment: .leading, spacing: 4) {
                    if model.isWeeklyRecapFeatured {
                        NavigationLink {
                            WeeklyRecapView()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "sparkles")
                                    .scaledFont(16, relativeTo: .callout)
                                    .foregroundStyle(Palette.rose)
                                Text("Haftalık özetin hazır")
                                    .font(.ui(17, weight: .semibold, relativeTo: .headline))
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.forward")
                                    .scaledFont(14, weight: .medium, relativeTo: .subheadline)
                                    .foregroundStyle(Palette.coffeeSecondary)
                                    .accessibilityHidden(true)
                            }
                            .foregroundStyle(Palette.coffee)
                            .padding(18)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)
                        .padding(.bottom, 8)
                    }
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                        ContentRow(
                            page: page,
                            isDone: progress.isCompleted || index < progress.currentPageIndex
                        )
                        .entrance(index)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 24)
                .background(
                    UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                        .fill(Palette.card)
                        .ignoresSafeArea(edges: [.horizontal, .bottom])
                )
                .offset(y: -28)
                .padding(.bottom, -28)
            }
        }
        .background(alignment: .bottom) {
            Palette.card.frame(height: 200).ignoresSafeArea()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let note = accessNote(access) {
                    Text(note)
                        .font(.ui(13, relativeTo: .footnote))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .multilineTextAlignment(.center)
                }
                Button {
                    startReading(issue)
                } label: {
                    if case .locked = access {
                        ArrowLabel(title: String(localized: "Premium ile oku"))
                    } else {
                        ArrowLabel(title: primaryActionTitle(progress, pageCount: pages.count))
                    }
                }
                .buttonStyle(.pill)
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .background(Palette.card.ignoresSafeArea(edges: [.horizontal, .bottom]))
        }
        .fullScreenCover(isPresented: $isReading) {
            ReaderView(issue: issue)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
        .sheet(isPresented: $isShowingPaywall, onDismiss: {
            // Premium alındıysa okuma kaldığı yerden, ek dokunuş gerekmeden başlar.
            if model.subscription.isPremium { startReading(issue) }
        }) {
            PaywallView(reason: .quota)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
    }

    private func startReading(_ issue: Issue) {
        guard model.beginReading(issue) else {
            isShowingPaywall = true
            return
        }
        if model.progress.progress(for: issue.id).isCompleted {
            model.progress.setPage(0, of: issue.pages.count, for: issue.id)
        }
        isReading = true
    }

    private func accessNote(_ access: IssueAccess) -> String? {
        switch access {
        case .open:
            return nil
        case .freeAvailable(let remaining):
            return String(localized: "Bu hafta \(remaining) ücretsiz sayın kaldı. Başladığın sayı hep açık kalır.")
        case .locked(let renewsOn):
            let day = renewsOn.formatted(.dateTime.weekday(.wide).locale(AppLocale.current))
            return String(localized: "Bu haftaki ücretsiz sayıların bitti. Haklar \(day) yenilenir.")
        }
    }

    private func header(for issue: Issue) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(issue.date.issueDateLine)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                Spacer(minLength: 12)
                StreakBadge(streak: model.readingStreak)
            }
            .padding(.top, 20)

            // Serifin satır aralığı geniş; iki satırı tasarımdaki gibi sıkı tutmak için ayrı yazılır.
            // Ekranın tek italik başlığı: diğer başlıklar yarı kalın, selamlama onlardan ayrışır.
            VStack(alignment: .leading, spacing: -12) {
                Text("Good")
                Text("morning.")
            }
            .displayItalicFont(60, relativeTo: .largeTitle)
            .padding(.top, 16)

            Text("Your cup is ready.")
                .displayFont(26, relativeTo: .title2)
                .foregroundStyle(Palette.coffee.opacity(0.85))
                .padding(.top, 8)

            Group {
                if model.progress.progress(for: issue.id).isCompleted {
                    Text("\(issue.estimatedMinutes) dakika · \(issue.pages.count) bölüm · ")
                        + Text("Bitti").foregroundStyle(Palette.sageDeep)
                } else {
                    Text("\(issue.estimatedMinutes) dakika · \(issue.pages.count) bölüm")
                }
            }
            .font(.ui(17, relativeTo: .body))
            .foregroundStyle(Palette.coffee)
            .padding(.top, 16)
        }
    }

    /// Widget'tan gelindiyse sayı hazır olur olmaz okuma kaldığı yerden açılır.
    private func openReaderIfRequested() {
        guard model.isContinueReadingRequested, model.issue != nil else { return }
        model.isContinueReadingRequested = false
        isReading = true
    }

    private func primaryActionTitle(_ progress: IssueProgress, pageCount: Int) -> String {
        if progress.isCompleted { return String(localized: "Tekrar oku") }
        if progress.isStarted { return String(localized: "Devam et · \(min(progress.currentPageIndex + 1, pageCount))/\(pageCount)") }
        return String(localized: "Sayıyı başlat")
    }
}

/// Okuma serisi: art arda okunan gün sayısı. Bugün henüz okunmadıysa soluk görünür.
private struct StreakBadge: View {
    let streak: ReadingStreak

    var body: some View {
        if streak.days > 0 {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .scaledFont(13, relativeTo: .footnote)
                Text("\(streak.days) gün")
                    .font(.ui(14, weight: .semibold, relativeTo: .footnote))
            }
            .foregroundStyle(streak.includesToday ? Palette.rose : Palette.coffeeSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Palette.beige))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Okuma serisi"))
            .accessibilityValue(Text("\(streak.days) gün"))
        }
    }
}

/// Sayının içindekiler satırı: başlık, altında tür ve süre, yanında story görseli. Okunanlar onayla işaretlenir.
private struct ContentRow: View {
    let page: IssuePage
    let isDone: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        dynamicTypeSize.storyRowLayout {
            if stacked, let story = page.story {
                StoryThumbnail(story: story)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(page.title)
                    .displayFont(24, relativeTo: .headline)
                    .lineSpacing(0)
                    .fixedSize(horizontal: false, vertical: true)
                meta
                    .font(.ui(15, relativeTo: .subheadline))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !stacked {
                Spacer(minLength: 0)
                if let story = page.story {
                    StoryThumbnail(story: story)
                }
            }
        }
        .padding(.vertical, 20)
        .opacity(isDone ? 0.6 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "Okundu" : "")
    }

    private var meta: Text {
        let base = Text(page.kicker).foregroundStyle(page.accentColor)
            + Text(" · \(page.readingSeconds.readingDurationText)").foregroundStyle(Palette.coffeeSecondary)
        guard isDone else { return base }
        return base + Text("  ") + Text(Image(systemName: "checkmark")).foregroundStyle(Palette.sageDeep)
    }
}

#Preview {
    let model = AppModel()
    model.preferences.hasCompletedOnboarding = true
    return NavigationStack { TodaysCupView() }
        .environment(model)
}

/// Gecikme ve hata durumları: ne olduğunu açıkça söyler, tekrar denemeyi sunar.
private struct IssueStatusView: View {
    let symbol: String?
    let title: String
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            if let symbol {
                Image(systemName: symbol)
                    .scaledFont(44, weight: .light, relativeTo: .largeTitle)
                    .foregroundStyle(Palette.rose)
            } else {
                CupMark(size: 110)
            }
            Text(title)
                .displayFont(38, relativeTo: .largeTitle)
                .lineSpacing(0)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            Spacer()
            Button("Tekrar dene", action: onRetry)
                .buttonStyle(.pill)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
    }
}
