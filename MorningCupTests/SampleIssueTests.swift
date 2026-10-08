import Foundation
import Testing
@testable import MorningCup

/// Örnek sayının MVP'deki sayı yapısına ve yayın kurallarına uyduğunu doğrular.
struct SampleIssueTests {
    private let issue: MorningCup.Issue

    init() throws {
        let url = try #require(Bundle.main.url(forResource: "SampleIssue", withExtension: "json"))
        issue = try BundledIssueProvider.decode(Data(contentsOf: url))
    }

    @Test func hasFiveMainStoriesInExpectedMix() {
        #expect(issue.stories.count == 5)
        #expect(issue.stories.filter { $0.kind == .development }.count == 2)
        #expect(issue.stories.filter { $0.kind == .interest }.count == 1)
        #expect(issue.stories.filter { $0.kind == .curiosity }.count == 1)
        #expect(issue.stories.filter { $0.kind == .culture }.count == 1)
    }

    @Test func pagesIncludeShortSections() {
        #expect(issue.pages.count == 7)
        #expect(issue.pages.last == .question(issue.question))
    }

    @Test func mainReadFitsTargetDuration() {
        #expect((7...10).contains(issue.estimatedMinutes))
    }

    @Test func everyStoryIsSourced() {
        for story in issue.stories {
            #expect(!story.sources.isEmpty, "\(story.id) kaynaksız")
        }
    }

    @Test func storyIDsAreUnique() {
        #expect(Set(issue.stories.map(\.id)).count == issue.stories.count)
    }

    @Test func questionOffersChoices() {
        #expect((2...4).contains(issue.question.options.count))
    }

    @Test func readingDurationFormatting() {
        #expect(150.readingDurationText == "2 dk 30 sn")
        #expect(60.readingDurationText == "1 dk")
        #expect(45.readingDurationText == "45 sn")
    }
}
