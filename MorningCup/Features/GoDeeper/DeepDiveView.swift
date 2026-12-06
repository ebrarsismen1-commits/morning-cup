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
        .lineSpacing(Theme.lineSpacing)
        .foregroundStyle(Palette.coffee)
        .tint(Palette.rose)
        .onAppear {
            model.events.track(.deepDiveOpened, issueID: model.issue?.id, storyID: story.id)
            model.recordDeepDive(story)
        }
    }
}

struct DeepDiveContent: View {
    let story: Story
    let deepDive: DeepDive

    @State private var expanded: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            if story.coverImageURL != nil {
                StoryCover(story: story, height: 160, drifts: true)
            }

            TitleField(
                title: deepDive.title,
                meta: String(localized: "Derin okuma · \(deepDive.readingSeconds.readingDurationText)"),
                color: Palette.sageDeep
            )

            Text(deepDive.intro)
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                ForEach(deepDive.sections, id: \.title) { section in
                    DisclosureRow(title: section.title, isExpanded: binding(for: section.title)) {
                        Text(section.body)
                            .font(.ui(17, relativeTo: .body))
                            .foregroundStyle(Palette.coffee)
                            .lineSpacing(8)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            SourcesList(sources: deepDive.sources + story.sources)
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
}

private struct DisclosureRow<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Text(title)
                        .displayFont(24, relativeTo: .title3)
                        .lineSpacing(0)
                        .foregroundStyle(Palette.coffee)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .scaledFont(13, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(Palette.coffeeSecondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .padding(.vertical, 14)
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
