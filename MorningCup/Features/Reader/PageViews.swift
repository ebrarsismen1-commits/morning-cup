import SwiftUI

struct StoryPageView: View {
    let story: Story
    /// Sayıdan açıldığında seçim gerekçeleri; kayıtlardan açılan story'de yoktur.
    var reasons: SelectionReasons? = nil

    @State private var isShowingDeepDive = false
    @State private var isShowingReasons = false

    var body: some View {
        VStack(alignment: .leading, spacing: 40) {
            VStack(alignment: .leading, spacing: 12) {
                StoryCover(story: story, height: 200, drifts: true)
                    .entrance(0)
                TitleField(
                    title: story.title,
                    meta: "\(story.kindLabel) · \(story.readingSeconds.readingDurationText)",
                    color: IssuePage.story(story).fieldColor
                )
                .entrance(1)

                if reasons != nil {
                    Button {
                        isShowingReasons = true
                    } label: {
                        Label("Bu yazı neden karşımda?", systemImage: "questionmark.circle")
                            .font(.ui(15, relativeTo: .subheadline))
                            .foregroundStyle(Palette.coffeeSecondary)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .entrance(1)
                }
            }

            StorySection(heading: String(localized: "Ne oldu?"), text: story.whatHappened)
                .entrance(2)
            StorySection(heading: String(localized: "Bağlam"), text: story.context)
                .entrance(3)
            StorySection(heading: String(localized: "Neden önemli?"), text: story.whyItMatters)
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

/// Sayfanın başlığı, türün düz renk alanında: görseli olmayan story'nin kapağı.
struct TitleField: View {
    let title: String
    let meta: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            DisplayTitle(text: title)
            Text(meta)
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffee)
        }
        .padding(.horizontal, 22)
        .padding(.top, 28)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(color))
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

private struct StorySection: View {
    let heading: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(heading)
            Text(text)
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee)
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
        }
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
                color: IssuePage.todayILearned(til).fieldColor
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
                color: IssuePage.question(question).fieldColor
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
