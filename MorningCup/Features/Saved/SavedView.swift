import SwiftUI

struct SavedView: View {
    /// Boş durumdan bugünün sayısına geçiş.
    var onGoToToday: () -> Void = {}

    @Environment(AppModel.self) private var model
    @State private var kind: SavedItem.Kind = .story

    private var items: [SavedItem] { model.saved.items(of: kind) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Kaydedilenler")
                .displayFont(42, relativeTo: .largeTitle)
                .padding(.horizontal, 24)
                .padding(.top, 24)

            Picker("Tür", selection: $kind) {
                Text("Story’ler").tag(SavedItem.Kind.story)
                Text("Derin okumalar").tag(SavedItem.Kind.deepDive)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 24)

            if items.isEmpty {
                SavedEmptyState(kind: kind, onGoToToday: onGoToToday)
            } else {
                List {
                    ForEach(items) { item in
                        NavigationLink(value: item) {
                            SavedRow(item: item) { model.toggleSaved(item.story, kind: item.kind) }
                        }
                        .listRowBackground(Palette.cream)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 16))
                    }
                    .onDelete { offsets in
                        for item in offsets.map({ items[$0] }) {
                            model.toggleSaved(item.story, kind: item.kind)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Palette.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: SavedItem.self) { item in
            SavedDetailView(item: item)
        }
    }
}

private struct SavedRow: View {
    let item: SavedItem
    let onRemove: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        HStack(alignment: stacked ? .top : .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                if stacked {
                    StoryThumbnail(story: item.story)
                }
                Text(item.kind == .deepDive ? item.story.deepDive?.title ?? item.story.title : item.story.title)
                    .displayFont(24, relativeTo: .headline)
                    .lineSpacing(0)
                    .lineLimit(stacked ? nil : 3)
                    .fixedSize(horizontal: false, vertical: true)
                (Text(item.story.kind.label).foregroundStyle(IssuePage.story(item.story).accentColor)
                    + Text(" · " + item.savedAt.formatted(.relative(presentation: .named).locale(AppLocale.current)))
                    .foregroundStyle(Palette.coffeeSecondary))
                    .font(.ui(15, relativeTo: .subheadline))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if !stacked {
                StoryThumbnail(story: item.story)
            }
            Button(action: onRemove) {
                Image(systemName: "bookmark.fill")
                    .scaledFont(17, relativeTo: .body)
                    .foregroundStyle(Palette.rose)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kayıtlardan kaldır")
        }
        .padding(.vertical, 18)
    }
}

private struct SavedEmptyState: View {
    let kind: SavedItem.Kind
    let onGoToToday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(kind == .story ? "Henüz kaydettiğin bir story yok." : "Henüz kaydettiğin bir derin okuma yok.")
                .displayFont(30, relativeTo: .title2)
                .lineSpacing(0)
                .fixedSize(horizontal: false, vertical: true)
            Text(kind == .story
                 ? "Okurken alttaki Kaydet’e dokun; story burada kalır ve sayı değişse de tekrar okuyabilirsin."
                 : "Go Deeper’ı açtığında sağ üstteki işaretle derin okumayı buraya kaydedebilirsin.")
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 24)
            // Boş rafın yerini sabah sahnesi tutar; ekranın tek bilinçli boşluğu.
            MorningScene(showsCup: false)
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Spacer(minLength: 24)
            Button("Bugünün sayısına git", action: onGoToToday)
                .buttonStyle(.pill)
                .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Kaydedilen bir içeriği sayıdan bağımsız olarak yeniden okuma ekranı.
struct SavedDetailView: View {
    let item: SavedItem

    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            Group {
                switch item.kind {
                case .story:
                    StoryPageView(story: item.story)
                case .deepDive:
                    if let deepDive = item.story.deepDive {
                        DeepDiveContent(story: item.story, deepDive: deepDive)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .background(Palette.cream.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let isSaved = model.saved.isSaved(item.story.id, kind: item.kind)
                Button {
                    model.toggleSaved(item.story, kind: item.kind)
                } label: {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(isSaved ? "Kayıtlardan kaldır" : "Kaydet")
            }
        }
    }
}
