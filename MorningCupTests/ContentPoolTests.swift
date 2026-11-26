import Foundation
import Testing
@testable import MorningCup

/// Paketteki örnek havuzun yayın kurallarına uyduğunu ve her gün tam bir sayı çıkarabildiğini doğrular.
struct ContentPoolTests {
    private let pool: ContentPool

    init() async throws {
        pool = try await BundledContentPoolProvider().pool(for: IssueDay(.now), language: "tr")
    }

    private var approvedStories: [PoolStory] { pool.stories.filter { $0.status == .approved } }

    @Test func idsAreUnique() {
        #expect(Set(pool.stories.map(\.id)).count == pool.stories.count)
        #expect(Set(pool.todayILearned.map(\.id)).count == pool.todayILearned.count)
        #expect(Set(pool.questions.map(\.id)).count == pool.questions.count)
    }

    @Test func everyApprovedStoryIsSourced() {
        for entry in approvedStories {
            #expect(!entry.story.sources.isEmpty, "\(entry.id) kaynaksız")
        }
    }

    /// Paketteki onaylı içerik kalite kontrolünden uyarısız geçmeli.
    @Test func approvedContentPassesQualityChecks() {
        for entry in approvedStories {
            #expect(ContentQuality.check(entry).isEmpty, "\(ContentQuality.check(entry))")
        }
        for entry in pool.todayILearned where entry.status == .approved {
            #expect(ContentQuality.check(entry).isEmpty, "\(ContentQuality.check(entry))")
        }
    }

    @Test func tagsMatchKnownInterests() {
        let known = Set(Interest.allCases.map(\.rawValue))
        for entry in pool.stories {
            #expect(Set(entry.story.tags).isSubset(of: known), "\(entry.id) bilinmeyen etiket taşıyor")
        }
    }

    @Test func everySlotHasMoreThanOneCandidate() {
        for slot in IssueComposer.slots {
            let candidates = approvedStories.filter { $0.story.kind == slot.kind }
            #expect(candidates.count > slot.count, "\(slot.kind) için seçim yapılacak aday yok")
        }
    }

    @Test func deepDivesAreSourcedAndFitDuration() {
        let dives = pool.stories.compactMap(\.story.deepDive)
        #expect(!dives.isEmpty)
        for dive in dives {
            #expect((180...300).contains(dive.readingSeconds), "\(dive.title) 3–5 dk olmalı")
            #expect(!dive.sources.isEmpty)
            #expect(!dive.sections.isEmpty)
        }
    }

    /// Her ilgi alanı birleşimi için bir hafta boyunca tam ve hedef süreye uyan sayı çıkmalı.
    @Test func composesFullIssueForAnyInterestsAcrossAWeek() throws {
        let composer = IssueComposer()
        let start = Date(timeIntervalSince1970: 1_790_000_000)
        let interestSets: [Set<Interest>] = [[], [.technology], [.health, .psychology], Set(Interest.allCases)]
        for interests in interestSets {
            for offset in 0..<7 {
                let day = IssueDay(start.addingTimeInterval(Double(offset) * 86_400))
                let result = composer.compose(from: pool, context: SelectionContext(day: day, interests: interests))
                guard case .composed(let record) = result else {
                    Testing.Issue.record("\(day) için sayı çıkmadı: \(result)")
                    continue
                }
                let issue = try #require(composer.resolve(record, in: pool, day: day))
                #expect(issue.stories.count == 5)
                #expect(issue.pages.count == 7)
                #expect((7...10).contains(issue.estimatedMinutes), "\(day) sayısı \(issue.estimatedMinutes) dk")
            }
        }
    }
}

/// Bugün ekranındaki güneş günün saatine göre durur.
struct MorningSceneTests {
    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 23, hour: hour, minute: minute))!
    }

    @Test func sunPeaksAtNoonAndStaysLowAtNight() {
        #expect(MorningScene.elevation(at: at(12)) == 1)
        #expect(MorningScene.elevation(at: at(3)) == 0.12)
        #expect(MorningScene.elevation(at: at(22)) == 0.12)
    }

    @Test func sunRisesThroughTheMorning() {
        #expect(MorningScene.elevation(at: at(7)) < MorningScene.elevation(at: at(9)))
        #expect(MorningScene.elevation(at: at(9)) < MorningScene.elevation(at: at(11, 30)))
    }
}
