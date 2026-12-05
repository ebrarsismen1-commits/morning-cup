import SwiftUI

/// Alt menüdeki "Keşfet" sekmesi: günün havuzundaki yazılar konulara göre. Konulara ve başlıklara
/// herkes bakabilir; yazıyı açmak Premium'dur (okurun daha önce okuduğu yazılar hep açık kalır).
struct ExploreView: View {
    @Environment(AppModel.self) private var model
    @State private var state: LoadState = .loading

    enum LoadState {
        case loading
        case loaded(ExploreCatalog)
        case failed(String)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Keşfet")
                        .displayFont(42, relativeTo: .largeTitle)
                    Text("Konulara göre bütün yazılar.")
                        .font(.ui(17, relativeTo: .body))
                        .foregroundStyle(Palette.coffeeSecondary)
                }
                .padding(.top, 24)

                switch state {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 200)
                case .failed(let message):
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Yazılar yüklenemedi.")
                            .displayFont(26, relativeTo: .title3)
                        Text(message)
                            .font(.ui(15, relativeTo: .subheadline))
                            .foregroundStyle(Palette.coffeeSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Tekrar dene") { Task { await load() } }
                            .buttonStyle(.pill)
                    }
                case .loaded(let catalog):
                    if catalog.isEmpty {
                        Text("Şu an keşfedilecek yazı yok. Yeni yazılar geldikçe burada görünür.")
                            .font(.ui(17, relativeTo: .body))
                            .foregroundStyle(Palette.coffeeSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(catalog.families) { group in
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeading(group.family.title)
                                ForEach(group.topics) { topic in
                                    NavigationLink {
                                        ExploreTopicView(interest: topic.interest, stories: catalog.stories(for: topic.interest))
                                    } label: {
                                        TopicRow(interest: topic.interest, count: topic.count)
                                    }
                                    .buttonStyle(.pressable)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        // Okuma dili değişince havuz da değişir.
        .task(id: model.preferences.readingLanguage) { await load() }
    }

    private func load() async {
        if case .loaded = state {} else { state = .loading }
        do {
            state = .loaded(try await model.exploreCatalog())
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}

/// Bir konu: konunun rengi ve simgesi, adı ve yazı sayısı.
private struct TopicRow: View {
    let interest: Interest
    let count: Int

    var body: some View {
        HStack(spacing: 14) {
            StoryCover(story: .cover(for: interest), height: 56, cornerRadius: 12)
                .frame(width: 56)
            Text(interest.title)
                .font(.ui(17, weight: .semibold, relativeTo: .headline))
                .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            // Sayı adından ayrı durduğu için çoğul biçim gerekmez.
            Text(count, format: .number)
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
            Image(systemName: "chevron.forward")
                .scaledFont(14, weight: .medium, relativeTo: .subheadline)
                .foregroundStyle(Palette.coffeeSecondary)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Palette.coffee)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private extension Story {
    /// Yalnızca konunun kapağını çizmek için içeriksiz yazı.
    static func cover(for interest: Interest) -> Story {
        Story(id: "topic-\(interest.rawValue)", kind: .interest, title: "", whatHappened: "", context: "", whyItMatters: "",
              keyIdea: "", sources: [], tags: [interest.rawValue], readingSeconds: 0, imageName: nil, deepDive: nil)
    }
}

/// Bir konunun yazıları.
struct ExploreTopicView: View {
    let interest: Interest
    let stories: [Story]

    @Environment(AppModel.self) private var model
    @State private var isShowingPaywall = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text(interest.title)
                    .displayFont(38, relativeTo: .largeTitle)
                    .lineSpacing(0)
                    .padding(.bottom, 8)

                ForEach(stories) { story in
                    let isRead = model.dailyIssues.readStoryIDs.contains(story.id)
                    if model.subscription.isPremium || isRead {
                        NavigationLink {
                            ExploreStoryView(story: story)
                        } label: {
                            ExploreStoryRow(story: story, isRead: isRead, isLocked: false)
                        }
                        .buttonStyle(.pressable)
                    } else {
                        Button {
                            isShowingPaywall = true
                        } label: {
                            ExploreStoryRow(story: story, isRead: false, isLocked: true)
                        }
                        .buttonStyle(.pressable)
                        .accessibilityHint(Text("Premium ile açılır"))
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(reason: .explore)
                .font(.ui(17))
                .lineSpacing(Theme.lineSpacing)
                .foregroundStyle(Palette.coffee)
        }
    }
}

private struct ExploreStoryRow: View {
    let story: Story
    let isRead: Bool
    let isLocked: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        dynamicTypeSize.storyRowLayout {
            if stacked {
                StoryThumbnail(story: story)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(story.title)
                    .displayFont(24, relativeTo: .headline)
                    .lineSpacing(0)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                meta
                    .font(.ui(15, relativeTo: .subheadline))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !stacked {
                Spacer(minLength: 0)
                StoryThumbnail(story: story)
            }
        }
        .foregroundStyle(Palette.coffee)
        .padding(.vertical, 18)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(isRead ? Text("Okundu") : Text(verbatim: ""))
    }

    private var meta: Text {
        let base = Text(story.kindLabel).foregroundStyle(IssuePage.story(story).accentColor)
            + Text(" · \(story.readingSeconds.readingDurationText)").foregroundStyle(Palette.coffeeSecondary)
        if isLocked {
            return base + Text("  ") + Text(Image(systemName: "lock.fill")).foregroundStyle(Palette.coffeeSecondary)
        }
        if isRead {
            return base + Text("  ") + Text(Image(systemName: "checkmark")).foregroundStyle(Palette.sageDeep)
        }
        return base
    }
}

/// Keşfet'ten açılan tek yazı: sayıdan bağımsız okunur, kaydedilebilir.
struct ExploreStoryView: View {
    let story: Story

    @Environment(AppModel.self) private var model
    @State private var openedAt = Date.now

    var body: some View {
        ScrollView {
            StoryPageView(story: story)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let isSaved = model.saved.isSaved(story.id, kind: .story)
                Button {
                    model.toggleSaved(story)
                } label: {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(isSaved ? "Kayıtlardan kaldır" : "Kaydet")
            }
        }
        .onAppear { openedAt = .now }
        .onDisappear { model.finishExploring(story, seconds: Date.now.timeIntervalSince(openedAt)) }
    }
}
