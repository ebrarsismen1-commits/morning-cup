import Foundation
import Testing
@testable import MorningCup

private func story(
    id: String = "s",
    title: String = "Ahtapotun üç kalbi var",
    body: String = String(repeating: "Ahtapotlar kanı vücutlarına üç ayrı kalple pompalar. ", count: 3),
    keyIdea: String = "Farklı bedenler farklı çözümler bulur.",
    sources: [Source] = [Source(title: "Kaynak", url: URL(string: "https://example.org/a")!)],
    tags: [String] = ["science"],
    readingSeconds: Int = 60,
    status: PublicationStatus = .approved
) -> PoolStory {
    PoolStory(
        status: status,
        isEvergreen: true,
        story: Story(
            id: id, kind: .curiosity, title: title, whatHappened: body, context: body, whyItMatters: body,
            keyIdea: keyIdea, sources: sources, tags: tags, readingSeconds: readingSeconds, imageName: nil, deepDive: nil
        )
    )
}

private func messages(_ entry: PoolStory, _ severity: ContentQuality.Finding.Severity) -> [String] {
    ContentQuality.check(entry).filter { $0.severity == severity }.map(\.message)
}

struct ContentQualityTests {
    @Test func wellFormedStoryPasses() {
        #expect(ContentQuality.check(story()).isEmpty)
        #expect(ContentQuality.isPublishable(story()))
    }

    @Test func emptySectionsAndMissingSourcesBlock() {
        #expect(messages(story(body: " "), .blocking).contains("Ne oldu? boş"))
        #expect(messages(story(sources: []), .blocking).contains("Kaynak yok"))
        #expect(messages(story(tags: []), .blocking).contains("Etiket yok"))
        #expect(!ContentQuality.isPublishable(story(sources: [])))
    }

    @Test func nonWebSourceBlocksAndHttpWarns() {
        let file = Source(title: "Dosya", url: URL(string: "file:///tmp/x")!)
        let http = Source(title: "Eski site", url: URL(string: "http://example.org")!)
        #expect(!messages(story(sources: [file]), .blocking).isEmpty)
        #expect(messages(story(sources: [http]), .blocking).isEmpty)
        #expect(!messages(story(sources: [http]), .warning).isEmpty)
    }

    @Test func duplicateSourcesWarn() {
        let source = Source(title: "Kaynak", url: URL(string: "https://example.org/a")!)
        #expect(messages(story(sources: [source, source]), .warning).contains { $0.hasPrefix("Aynı kaynak") })
    }

    @Test func keyIdeaShouldBeOneShortSentence() {
        #expect(messages(story(keyIdea: "Isınma 1.5 derecede sınırlanmalı."), .warning).isEmpty)
        #expect(!messages(story(keyIdea: "Birinci fikir. İkinci fikir."), .warning).isEmpty)
    }

    @Test func readingTimeMustMatchText() {
        #expect(messages(story(readingSeconds: 15), .warning).contains { $0.hasPrefix("Okuma süresi") })
        #expect(messages(story(readingSeconds: 700), .blocking).contains { $0.hasPrefix("Okuma süresi") })
    }

    @Test func draftsAreNeverPublishable() {
        #expect(!ContentQuality.isPublishable(story(status: .draft)))
        #expect(!ContentQuality.isPublishable(story(status: .withdrawn)))
    }

    @Test func composerSkipsApprovedStoryThatFailsQuality() {
        let til = PoolTodayILearned(
            id: "til", status: .approved, isEvergreen: true,
            item: TodayILearned(title: "Kısa bilgi", text: "Metin", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
        )
        let question = QuestionTemplate(id: "q", status: .approved, prompt: "Soru?", detail: nil, readingSeconds: 40)
        let broken = story(id: "broken", sources: [])
        let fine = story(id: "fine")
        func kinded(_ entry: PoolStory, _ kind: StoryKind, id: String) -> PoolStory {
            let s = entry.story
            return PoolStory(status: entry.status, isEvergreen: entry.isEvergreen, story: Story(
                id: id, kind: kind, title: s.title, whatHappened: s.whatHappened, context: s.context, whyItMatters: s.whyItMatters,
                keyIdea: s.keyIdea, sources: s.sources, tags: s.tags, readingSeconds: s.readingSeconds, imageName: nil, deepDive: nil
            ))
        }
        let others = [
            kinded(fine, .development, id: "d1"), kinded(fine, .development, id: "d2"),
            kinded(fine, .interest, id: "i1"), kinded(fine, .culture, id: "c1"),
        ]
        let onlyBroken = ContentPool(stories: others + [kinded(broken, .curiosity, id: "cur-broken")], todayILearned: [til], questions: [question])
        let result = IssueComposer().compose(from: onlyBroken, context: SelectionContext(day: IssueDay(.now)))
        #expect(result == .insufficient(missing: [StoryKind.curiosity.reportName]))
    }

    /// scripts/quality.py `word_count` ile aynı sonuç: Japonca/Çincede iki karakter bir kelime.
    @Test func wordCountHandlesLanguagesWithoutSpaces() {
        #expect(ContentQuality.wordCount("Bugünün sayısı hazır.") == 3)
        #expect(ContentQuality.wordCount("今日の号ができました。7〜10分で読めます。") == 10)
        #expect(ContentQuality.wordCount("Mixed 日本語 text") == 3)
    }
}
