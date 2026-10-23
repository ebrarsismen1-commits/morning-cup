import SwiftUI

struct StoryPageView: View {
    let story: Story

    @State private var isShowingDeepDive = false

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 6) {
                PageArtwork(page: .story(story), cornerRadius: 18, symbolScale: 0.3)
                    .frame(height: 200)
                if let image = story.image {
                    ImageCredit(image: image)
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                KickerPill(text: "\(story.kind.label) · \(story.readingSeconds.readingDurationText)")
                Text(story.title)
                    .font(.display(40, relativeTo: .largeTitle))
                    .fixedSize(horizontal: false, vertical: true)
            }

            StorySection(heading: "Ne oldu?", text: story.whatHappened)
            StorySection(heading: "Bağlam", text: story.context)
            StorySection(heading: "Neden önemli?", text: story.whyItMatters)

            VStack(alignment: .leading, spacing: 8) {
                Kicker(text: "Akılda kalsın", color: Palette.sageDeep)
                Text(story.keyIdea)
                    .font(.displayItalic(24, relativeTo: .title3))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 16)
            .overlay(alignment: .leading) {
                Rectangle().fill(Palette.sage).frame(width: 2)
            }

            if let deepDive = story.deepDive {
                GoDeeperCard(deepDive: deepDive) { isShowingDeepDive = true }
            }

            SourcesList(sources: story.sources)
        }
        .sheet(isPresented: $isShowingDeepDive) {
            if let deepDive = story.deepDive {
                DeepDiveView(story: story, deepDive: deepDive)
            }
        }
    }
}

/// Ana okumayı bölmeden derin okumaya açılan giriş.
private struct GoDeeperCard: View {
    let deepDive: DeepDive
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "water.waves")
                    .font(.system(size: 20))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.sageDeep))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Go Deeper")
                        .font(.ui(12, weight: .medium, relativeTo: .caption))
                        .tracking(1)
                        .foregroundStyle(Palette.sageDeep)
                    Text(deepDive.title)
                        .font(.display(20, relativeTo: .headline))
                        .foregroundStyle(Palette.coffee)
                        .multilineTextAlignment(.leading)
                    Text("\(deepDive.readingSeconds.readingDurationText) · isteğe bağlı")
                        .font(.ui(12, relativeTo: .caption))
                        .foregroundStyle(Palette.coffeeSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.coffeeSecondary)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.sage.opacity(0.3)))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Derin okumayı açar; kapatınca okumaya kaldığın yerden devam edersin.")
    }
}

private struct StorySection: View {
    let heading: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(heading)
                .font(.ui(13, weight: .semibold, relativeTo: .headline))
                .tracking(0.5)
                .foregroundStyle(Palette.rose)
            Text(text)
                .font(.ui(17, relativeTo: .body))
                .foregroundStyle(Palette.coffee.opacity(0.88))
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct SourcesList: View {
    let sources: [Source]

    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Kicker(text: "Kaynaklar", color: Palette.coffeeSecondary)
            ForEach(sources, id: \.url) { source in
                Link(destination: source.url) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .medium))
                        Text(source.title)
                            .font(.ui(14, relativeTo: .footnote))
                            .multilineTextAlignment(.leading)
                    }
                    .foregroundStyle(Palette.rose)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.beige.opacity(0.6)))
        .environment(\.openURL, OpenURLAction { url in
            model.events.track(.sourceOpened, issueID: model.issue?.id, value: url.absoluteString)
            return .systemAction
        })
    }
}

struct TodayILearnedPageView: View {
    let til: TodayILearned

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "laurel.leading")
                    .font(.system(size: 20))
                    .foregroundStyle(Palette.sageDeep)
                KickerPill(text: "Today I learned")
            }
            .padding(.top, 24)

            Text(til.title)
                .font(.display(40, relativeTo: .largeTitle))

            Text(til.text)
                .font(.ui(18, relativeTo: .body))
                .lineSpacing(9)
                .foregroundStyle(Palette.coffee.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

            SourcesList(sources: [til.source])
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
        VStack(alignment: .leading, spacing: 18) {
            KickerPill(text: "Günün sorusu")
                .padding(.top, 24)

            Text(question.prompt)
                .font(.display(38, relativeTo: .largeTitle))
                .fixedSize(horizontal: false, vertical: true)

            if let detail = question.detail {
                Text(detail)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 10) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                    OptionRow(
                        letter: String(UnicodeScalar(UInt8(65 + index))),
                        text: option,
                        isSelected: (answeredIndex ?? pendingIndex) == index
                    ) {
                        guard answeredIndex == nil else { return }
                        pendingIndex = index
                    }
                }
            }
            .padding(.top, 4)

            if let answeredIndex {
                Label("Yanıtın kaydedildi: \(question.options[answeredIndex])", systemImage: "checkmark.circle.fill")
                    .font(.ui(14, relativeTo: .footnote))
                    .foregroundStyle(Palette.sageDeep)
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
    let letter: String
    let text: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(letter)
                    .font(.ui(13, weight: .medium, relativeTo: .footnote))
                    .foregroundStyle(isSelected ? .white : Palette.rose)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(isSelected ? Palette.rose : Palette.card))
                    .overlay(Circle().strokeBorder(Palette.powder, lineWidth: isSelected ? 0 : 1))
                Text(text)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffee)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Palette.powder.opacity(0.45) : Palette.beige.opacity(0.6))
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
