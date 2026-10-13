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
                .font(.display(42, relativeTo: .largeTitle))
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
                        .listRowSeparatorTint(Palette.hairline)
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

    var body: some View {
        HStack(spacing: 14) {
            PageArtwork(page: .story(item.story), cornerRadius: 10)
                .frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.kind == .deepDive ? item.story.deepDive?.title ?? item.story.title : item.story.title)
                    .font(.display(19, relativeTo: .headline))
                    .lineLimit(2)
                Text(item.savedAt.formatted(.relative(presentation: .named).locale(Locale(identifier: "tr_TR"))))
                    .font(.ui(12, relativeTo: .caption))
                    .foregroundStyle(Palette.coffeeSecondary)
            }
            Spacer(minLength: 0)
            Button(action: onRemove) {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(Palette.rose)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Kayıtlardan kaldır")
        }
        .padding(.vertical, 12)
    }
}

private struct SavedEmptyState: View {
    let kind: SavedItem.Kind
    let onGoToToday: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            ZStack {
                Circle()
                    .fill(Palette.powder.opacity(0.45))
                    .frame(width: 150, height: 150)
                Image(systemName: "books.vertical")
                    .font(.system(size: 52, weight: .light))
                    .foregroundStyle(Palette.rose)
                    .offset(x: -14, y: 10)
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(Palette.sageDeep)
                    .offset(x: 30, y: -22)
            }
            .accessibilityHidden(true)

            Text(kind == .story ? "Henüz kaydedilmiş\nbir içerik yok." : "Henüz kaydedilmiş\nbir derin okuma yok.")
                .font(.display(30, relativeTo: .title2))
                .multilineTextAlignment(.center)
            Text(kind == .story
                 ? "İlginç bulduğun story’leri kaydet, daha sonra burada tekrar oku."
                 : "Derin okumaları kaydettiğinde burada toplanır.")
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
            Button("Bugünün sayısına git", action: onGoToToday)
                .buttonStyle(.pill)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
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
