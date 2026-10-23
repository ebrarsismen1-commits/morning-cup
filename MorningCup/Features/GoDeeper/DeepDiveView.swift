import SwiftUI

/// Story içinden açılan derin okuma. Ayrı bir katmanda açılır; kapatınca okuma kaldığı sayfadan sürer.
struct DeepDiveView: View {
    let story: Story
    let deepDive: DeepDive

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                DeepDiveContent(story: story, deepDive: deepDive)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .background(Palette.cream.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                    }
                    .accessibilityLabel("Okumaya dön")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    let isSaved = model.saved.isSaved(story.id, kind: .deepDive)
                    Button {
                        model.toggleSaved(story, kind: .deepDive)
                    } label: {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                    }
                    .accessibilityLabel(isSaved ? "Kayıtlardan kaldır" : "Derin okumayı kaydet")
                }
            }
        }
        .font(.ui(17))
        .foregroundStyle(Palette.coffee)
        .tint(Palette.rose)
        .onAppear {
            model.events.track(.deepDiveOpened, issueID: model.issue?.id, storyID: story.id)
        }
    }
}

struct DeepDiveContent: View {
    let story: Story
    let deepDive: DeepDive

    @State private var expanded: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 6) {
                PageArtwork(page: .story(story), cornerRadius: 18, symbolScale: 0.3)
                    .frame(height: 180)
                if let image = story.image {
                    ImageCredit(image: image)
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                KickerPill(text: "Derin okuma · \(deepDive.readingSeconds.readingDurationText)")
                Text(deepDive.title)
                    .font(.display(38, relativeTo: .largeTitle))
                    .fixedSize(horizontal: false, vertical: true)
                Text(deepDive.intro)
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffee.opacity(0.88))
                    .lineSpacing(8)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 0) {
                ForEach(deepDive.sections, id: \.title) { section in
                    DisclosureRow(
                        title: section.title,
                        symbol: symbol(for: section.title),
                        isExpanded: binding(for: section.title)
                    ) {
                        Text(section.body)
                            .font(.ui(17, relativeTo: .body))
                            .foregroundStyle(Palette.coffee.opacity(0.88))
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Divider().overlay(Palette.hairline)
                }
                DisclosureRow(title: "Kaynaklar", symbol: "book.closed", isExpanded: binding(for: "Kaynaklar")) {
                    SourcesList(sources: deepDive.sources + story.sources)
                }
            }
        }
        .onAppear {
            // İlk bölüm açık başlar; okumaya hemen girilsin.
            if expanded.isEmpty, let first = deepDive.sections.first { expanded.insert(first.title) }
        }
    }

    private func binding(for key: String) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(key) },
            set: { if $0 { expanded.insert(key) } else { expanded.remove(key) } }
        )
    }

    private func symbol(for title: String) -> String {
        switch deepDive.sections.firstIndex(where: { $0.title == title }) {
        case 0: "clock.arrow.circlepath"
        case 1: "house"
        default: "questionmark.circle"
        }
    }
}

private struct DisclosureRow<Content: View>: View {
    let title: String
    let symbol: String
    @Binding var isExpanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: symbol)
                        .foregroundStyle(Palette.rose)
                        .frame(width: 22)
                    Text(title)
                        .font(.ui(16, weight: .medium, relativeTo: .headline))
                        .foregroundStyle(Palette.coffee)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.coffeeSecondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .padding(.vertical, 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isExpanded ? .isSelected : [])

            if isExpanded {
                content
                    .padding(.bottom, 16)
                    .transition(.opacity)
            }
        }
    }
}
