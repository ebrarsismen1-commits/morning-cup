import Foundation
import Testing
@testable import MorningCup

private func story(_ id: String, _ kind: StoryKind, _ tags: [String]) -> PoolStory {
    PoolStory(
        status: .approved,
        isEvergreen: true,
        story: Story(
            id: id, kind: kind, title: id, whatHappened: "Ne oldu.", context: "Bağlam.", whyItMatters: "Neden önemli.", keyIdea: "Fikir.",
            sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
            tags: tags, readingSeconds: 90, imageName: nil, deepDive: nil
        )
    )
}

private let til = PoolTodayILearned(
    id: "til", status: .approved, isEvergreen: true,
    item: TodayILearned(title: "Kısa bilgi", text: "Metin.", source: Source(title: "Kaynak", url: URL(string: "https://example.org")!), readingSeconds: 20)
)
private let question = QuestionTemplate(id: "q", status: .approved, prompt: "Soru?", detail: nil, readingSeconds: 40)
private let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

private func pool(interest: [PoolStory]) -> ContentPool {
    ContentPool(
        stories: [story("dev-1", .development, ["health"]), story("dev-2", .development, ["environment"])]
            + interest
            + [story("cur", .curiosity, ["food"]), story("cul", .culture, ["arts"])],
        todayILearned: [til],
        questions: [question]
    )
}

private func compose(_ pool: ContentPool, _ profile: ReaderProfile, interests: Set<Interest> = [.books]) -> IssueRecord? {
    guard case .composed(let record) = IssueComposer().compose(
        from: pool,
        context: SelectionContext(day: day, interests: interests, profile: profile)
    ) else { return nil }
    return record
}

private func makeDefaults() -> UserDefaults {
    let name = "MotivationAndCustomInterestTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

struct MultipleMotivationTests {
    @Test func everyChosenMotivationCounts() {
        // "Merak" (uzay) ve "hayatıma dokunan" (psikoloji): ikisi de seçiliyse ikisi de puan alır.
        let profile = ReaderProfile(motivations: [.wonder, .everyday])
        #expect(profile.favoredTopics.isSuperset(of: [.space, .psychology]))
        #expect(profile.motivation == .wonder)

        let composer = IssueComposer()
        let slot = IssueComposer.slots[1]
        let context = SelectionContext(day: day, interests: [.books], profile: profile)
        let psych = composer.breakdown(story("p", .interest, ["psychology"]), slot: slot, context: context, selectedTags: [])
        let space = composer.breakdown(story("s", .interest, ["space"]), slot: slot, context: context, selectedTags: [])
        #expect(psych.motivation > 0)
        #expect(space.motivation > 0)
    }

    @Test func reasonNamesTheMotivationThatMatched() throws {
        let record = try #require(compose(pool(interest: [story("int-psych", .interest, ["psychology"])]), ReaderProfile(motivations: [.wonder, .everyday])))
        #expect(record.reasons?["int-psych"]?.motivation == ReadingMotivation.everyday.rawValue)
    }

    @Test func storeKeepsSeveralMotivationsAndReadsTheOldSingleValue() {
        let defaults = makeDefaults()
        defaults.set("understand", forKey: "preferences.motivation")
        #expect(PreferencesStore(defaults: defaults).motivations == [.understand])

        let store = PreferencesStore(defaults: defaults)
        store.motivations = [.wonder, .stayInformed]
        #expect(PreferencesStore(defaults: defaults).motivations == [.wonder, .stayInformed])
    }

    @Test func syncedPreferencesCarryEveryMotivation() {
        let store = PreferencesStore(defaults: makeDefaults())
        store.applySynced(.init(
            interests: [], motivation: "understand", newsAppetite: "essentials", surprise: "balanced",
            hasCompletedOnboarding: true, updatedAt: Date(), motivations: ["understand", "everyday"], customInterests: ["Satranç"]
        ))
        #expect(store.motivations == [.understand, .everyday])
        #expect(store.customInterests == ["Satranç"])

        // Eski sürümün belgesinde yalnızca tek amaç vardır.
        store.applySynced(.init(interests: [], motivation: "wonder", newsAppetite: "essentials", surprise: "balanced", hasCompletedOnboarding: true, updatedAt: Date()))
        #expect(store.motivations == [.wonder])
    }
}

struct CustomInterestTests {
    @Test func keyIgnoresCaseAccentsAndPunctuation() {
        #expect(CustomInterest.key("Satranç ") == "satranc")
        #expect(CustomInterest.key("Formula 1") == "formula-1")
        #expect(CustomInterest.key("İstanbul tarihi") == "istanbul-tarihi")
        #expect(CustomInterest.key("Yapay  zekâ") == "yapay-zeka")
        #expect(CustomInterest.key("  Çocuk-Gelişimi!") == "cocuk-gelisimi")
        #expect(CustomInterest.tag("Satranç") == "custom:satranc")
    }

    @Test func addingCleansAndLimits() {
        var list: [String] = []
        list = CustomInterest.adding("  satranç   tarihi ", to: list)
        #expect(list == ["satranç tarihi"])
        list = CustomInterest.adding("Satranç Tarihi", to: list)
        #expect(list.count == 1)
        list = CustomInterest.adding("a", to: list)
        #expect(list.count == 1)
        list = CustomInterest.adding("Bonsai", to: list)
        list = CustomInterest.adding("Formula 1", to: list)
        list = CustomInterest.adding("Origami", to: list)
        #expect(list == ["satranç tarihi", "Bonsai", "Formula 1"])
    }

    @Test func storyWrittenForTheReadersOwnInterestWins() throws {
        let candidates = pool(interest: [
            story("int-books", .interest, ["books"]),
            story("int-chess", .interest, ["culture", "custom:satranc"]),
        ])
        var profile = ReaderProfile()
        #expect(compose(candidates, profile)?.storyIDs.contains("int-books") == true)

        profile.customInterests = ["Satranç"]
        let record = try #require(compose(candidates, profile))
        #expect(record.storyIDs.contains("int-chess"))
        #expect(record.reasons?["int-chess"]?.customInterest == "Satranç")
    }

    @Test func customInterestsCountOnlyForPremium() {
        let store = PreferencesStore(defaults: makeDefaults())
        store.customInterests = ["Satranç"]
        #expect(store.profile(isPremium: false).customInterests.isEmpty)
        #expect(store.profile(isPremium: true).customInterests == ["Satranç"])
    }

    @Test func customTagsAreNotUnknownTags() {
        let entry = story("x", .interest, ["culture", "custom:satranc"])
        #expect(!ContentQuality.check(entry).contains { $0.message.contains("Bilinmeyen etiket") })
    }
}
