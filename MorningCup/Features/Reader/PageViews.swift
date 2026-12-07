import SwiftUI

struct StoryPageView: View {
    let story: Story
    /// Sayıdan açıldığında seçim gerekçeleri; kayıtlardan açılan story'de yoktur.
    var reasons: SelectionReasons? = nil

    @State private var isShowingDeepDive = false
    @State private var isShowingReasons = false

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 20) {
                // Kapak yalnızca editör görsel eklediyse durur; renk geçişi okumayı aşağı iterdi.
                if story.coverImageURL != nil {
                    StoryCover(story: story, height: 200, drifts: true)
                        .entrance(0)
                }
                TitleField(
                    title: story.title,
                    meta: "\(story.headerLabel) · \(story.readingSeconds.readingDurationText)",
                    color: IssuePage.story(story).accentColor
                ) {
                    if reasons != nil {
                        Button {
                            isShowingReasons = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .scaledFont(18, relativeTo: .subheadline)
                                .foregroundStyle(Palette.coffeeSecondary)
                                .frame(width: 44, height: 44, alignment: .trailing)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Bu yazı neden karşımda?")
                    }
                }
                .entrance(1)
            }

            StorySection(heading: String(localized: "Ne oldu?"), text: story.whatHappened, story: story)
                .entrance(2)
            StorySection(heading: String(localized: "Bağlam"), text: story.context, story: story)
                .entrance(3)
            StorySection(heading: String(localized: "Neden önemli?"), text: story.whyItMatters, story: story)
                .entrance(4)

            VStack(alignment: .leading, spacing: 14) {
                SectionHeading(String(localized: "Akılda kalsın"))
                Text(story.keyIdea)
                    .displayItalicFont(26, relativeTo: .title3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .entrance(5)

            if let deepDive = story.deepDive {
                GoDeeperCard(deepDive: deepDive) { isShowingDeepDive = true }
                    .entrance(6)
            }

            SourcesList(sources: story.sources)
                .entrance(7)
        }
        .sheet(isPresented: $isShowingDeepDive) {
            if let deepDive = story.deepDive {
                DeepDiveView(story: story, deepDive: deepDive)
            }
        }
        .sheet(isPresented: $isShowingReasons) {
            if let reasons {
                WhyThisStoryView(story: story, reasons: reasons)
            }
        }
    }
}

/// Sayfanın başlığı, dergi sayfası gibi doğrudan zeminde: türün renginde kısa bir çizgi ve tür
/// satırı, altında başlık, en altta ince bir ayraç. Gövde metniyle aynı hizadadır.
struct TitleField<Accessory: View>: View {
    let title: String
    let meta: String
    /// Türün rengi (`IssuePage.accentColor`).
    let color: Color
    /// Tür satırının sonundaki isteğe bağlı eylem.
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Capsule()
                    .fill(color)
                    .frame(width: 22, height: 4)
                    .accessibilityHidden(true)
                Text(meta)
                    .font(.ui(14, weight: .medium, relativeTo: .footnote))
                    .foregroundStyle(Palette.coffeeSecondary)
                Spacer(minLength: 8)
                accessory
                    .padding(.vertical, -8)
            }
            .frame(minHeight: 28)
            DisplayTitle(text: title)
            Rectangle()
                .fill(Palette.beige)
                .frame(height: 1)
                .padding(.top, 8)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension TitleField where Accessory == EmptyView {
    init(title: String, meta: String, color: Color) {
        self.init(title: title, meta: meta, color: color) { EmptyView() }
    }
}

/// Ana okumayı bölmeden derin okumaya açılan giriş.
private struct GoDeeperCard: View {
    let deepDive: DeepDive
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeading(String(localized: "Go Deeper"))
                    Text(deepDive.title)
                        .displayFont(24, relativeTo: .title3)
                        .lineSpacing(0)
                        .foregroundStyle(Palette.coffee)
                        .multilineTextAlignment(.leading)
                    Text("\(deepDive.readingSeconds.readingDurationText), isteğe bağlı")
                        .font(.ui(15, relativeTo: .subheadline))
                        .foregroundStyle(Palette.coffee)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.forward")
                    .scaledFont(17, weight: .medium, relativeTo: .body)
                    .foregroundStyle(Palette.coffee)
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.sage))
        }
        .buttonStyle(.pressable)
        .accessibilityHint("Derin okumayı açar; kapatınca okumaya kaldığın yerden devam edersin.")
    }
}

/// Yazının bir bölümü. Cümlelere dokunulabilir: dokunulan cümle vurgulanabilir ve not eklenebilir;
/// vurgulanan cümleler renkli zeminle gösterilir.
private struct StorySection: View {
    let heading: String
    let text: String
    let story: Story

    @Environment(AppModel.self) private var model
    @State private var target: HighlightSheet.Target?

    private static let linkScheme = "morningcup-highlight"

    var body: some View {
        let pieces = Highlight.sentencePieces(in: text)
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(heading)
            Text(attributed(pieces))
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                // Cümleler bağlantı olarak işaretlenir; bağlantı rengi metinle aynı kalsın.
                .tint(Palette.coffee)
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { url in
                    guard url.scheme == Self.linkScheme,
                          let index = Int(url.lastPathComponent), pieces.indices.contains(index) else { return .systemAction }
                    target = HighlightSheet.Target(storyID: story.id, storyTitle: story.title, language: story.language, sentence: pieces[index])
                    return .handled
                })
        }
        .sheet(item: $target) { target in
            HighlightSheet(target: target)
        }
    }

    private func attributed(_ pieces: [String]) -> AttributedString {
        let highlighted = model.highlights.texts(in: story.id)
        var result = AttributedString()
        for (index, piece) in pieces.enumerated() {
            var part = AttributedString(piece)
            part.link = URL(string: "\(Self.linkScheme):///\(index)")
            if highlighted.contains(Highlight.normalized(piece)) {
                part.backgroundColor = Palette.powder
            }
            result += part
        }
        return result
    }
}

struct SourcesList: View {
    let sources: [Source]

    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(String(localized: "Kaynaklar"))
            ForEach(sources, id: \.url) { source in
                Link(destination: source.url) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(source.title)
                            .font(.ui(15, relativeTo: .subheadline))
                            .multilineTextAlignment(.leading)
                        Image(systemName: "arrow.up.right")
                            .scaledFont(12, weight: .medium, relativeTo: .caption)
                    }
                    .foregroundStyle(Palette.rose)
                    .frame(minHeight: 32, alignment: .leading)
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))
        .environment(\.openURL, OpenURLAction { url in
            model.events.track(.sourceOpened, issueID: model.issue?.id, value: url.absoluteString)
            return .systemAction
        })
    }
}

struct TodayILearnedPageView: View {
    let til: TodayILearned

    var body: some View {
        VStack(alignment: .leading, spacing: 40) {
            TitleField(
                title: til.title,
                meta: "\(IssuePage.todayILearned(til).kicker) · \(til.readingSeconds.readingDurationText)",
                color: IssuePage.todayILearned(til).accentColor
            )
            .entrance(0)

            Text(til.text)
                .font(.ui(18, relativeTo: .body))
                .lineSpacing(9)
                .foregroundStyle(Palette.coffee)
                .fixedSize(horizontal: false, vertical: true)
                .entrance(1)

            SourcesList(sources: [til.source])
                .entrance(2)
        }
    }
}

struct QuestionPageView: View {
    let question: DailyQuestion
    let issueID: String

    @Environment(AppModel.self) private var model
    @State private var pendingIndex: Int?

    private var answeredIndex: Int? {
        model.progress.progress(for: issueID).questionAnswerIndex
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            TitleField(
                title: question.prompt,
                meta: String(localized: "Günün sorusu"),
                color: IssuePage.question(question).accentColor
            )
            .entrance(0)

            if let detail = question.detail {
                Text(detail)
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(Palette.coffee)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 10) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    OptionRow(
                        text: option,
                        isSelected: (answeredIndex ?? pendingIndex) == index
                    ) {
                        guard answeredIndex == nil else { return }
                        pendingIndex = index
                    }
                }
            }
            .padding(.top, 4)

            if answeredIndex != nil {
                Text("Yanıtın kaydedildi.")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
            } else if !question.options.isEmpty {
                Button("Yanıtla") {
                    if let pendingIndex {
                        model.progress.recordAnswer(pendingIndex, for: issueID)
                        model.events.track(.questionAnswered, issueID: issueID, value: String(pendingIndex))
                    }
                }
                .buttonStyle(.pill)
                .disabled(pendingIndex == nil)
                .padding(.top, 4)
            }
        }
    }
}

private struct OptionRow: View {
    let text: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(text)
                    .font(.ui(17, relativeTo: .body))
                    .foregroundStyle(isSelected ? .white : Palette.coffee)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .scaledFont(15, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? Palette.rose : Palette.beige)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
