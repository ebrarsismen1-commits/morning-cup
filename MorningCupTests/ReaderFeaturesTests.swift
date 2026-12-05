import Foundation
import Testing
import UIKit
@testable import MorningCup

private let source = Source(title: "Kaynak", url: URL(string: "https://example.org")!)

private func makeDefaults() -> UserDefaults {
    let suite = "test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

private func makeStory(language: String? = nil) -> Story {
    Story(
        id: "s1", kind: .curiosity, title: "Başlık", whatHappened: "Ne oldu.", context: " Bağlam. ", whyItMatters: "",
        keyIdea: "Akılda kalsın.", sources: [source], tags: ["science"], readingSeconds: 60, imageName: nil, deepDive: nil,
        language: language
    )
}

/// Sesli dinleme: hangi metin, hangi sırayla ve hangi dilin sesiyle okunur.
struct NarrationScriptTests {
    @Test func storyIsReadInPageOrderWithoutEmptyParts() {
        let script = NarrationScript(page: .story(makeStory(language: "tr")), fallbackLanguage: "en")
        // Boş bölüm atlanır, baştaki ve sondaki boşluklar temizlenir.
        #expect(Array(script.segments.dropFirst()) == ["Başlık", "Ne oldu.", "Bağlam.", "Akılda kalsın."])
        #expect(script.segments.count == 5)
        #expect(script.language == "tr")
    }

    @Test func languageFallsBackToTheReadingLanguage() {
        let script = NarrationScript(page: .story(makeStory()), fallbackLanguage: "de")
        #expect(script.language == "de")
    }

    @Test func questionReadsPromptAndOptions() {
        let question = DailyQuestion(prompt: "Hangisi?", detail: nil, options: ["Bir", "İki"], readingSeconds: 30, language: "tr")
        let script = NarrationScript(page: .question(question), fallbackLanguage: "tr")
        #expect(Array(script.segments.suffix(3)) == ["Hangisi?", "Bir", "İki"])
    }

    @Test func everyContentLanguageHasAVoiceLanguage() {
        for language in AppLocale.contentLanguages {
            let voice = NarrationScript.voiceLanguage(for: language)
            #expect(voice.contains("-"), "\(language) için bölge kodlu ses dili yok")
            #expect(voice.hasPrefix(language))
        }
        #expect(NarrationScript.voiceLanguage(for: "pt") == "pt-BR")
    }
}

/// Paylaşım kartı: "Akılda kalsın" cümlesi sabit boyutlu bir görsele çevrilir.
struct KeyIdeaCardTests {
    @Test func cardRendersAsAFourByFiveImage() throws {
        let data = try #require(KeyIdeaCard(story: makeStory(language: "tr")).pngData())
        let image = try #require(UIImage(data: data))
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height * image.scale == 1350)
    }

    @Test func longKeyIdeasAndArabicStillRender() {
        var story = makeStory(language: "ar")
        story = Story(
            id: story.id, kind: story.kind, title: story.title, whatHappened: story.whatHappened, context: story.context,
            whyItMatters: story.whyItMatters, keyIdea: String(repeating: "كلمة طويلة ", count: 16), sources: story.sources,
            tags: story.tags, readingSeconds: story.readingSeconds, imageName: nil, deepDive: nil, language: "ar"
        )
        #expect(KeyIdeaCard(story: story).pngData() != nil)
    }
}

struct IssueDayKeyTests {
    @Test func keyRoundTrips() throws {
        let day = try #require(IssueDay(key: "2026-12-05"))
        #expect(day.key == "2026-12-05")
        #expect(day == IssueDay(day.date))
    }

    @Test func brokenKeysAreRejected() {
        #expect(IssueDay(key: "2026-12") == nil)
        #expect(IssueDay(key: "bugün") == nil)
        #expect(IssueDay(key: "2026-13-45") == nil)
    }
}

/// Geçmiş sayılar: arşiv, sayıyı kaydından yeniden seçim yapmadan açar.
struct ArchiveTests {
    private func date(_ dayOfMonth: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: dayOfMonth, hour: 9))!
    }

    @Test func pastIssueOpensFromItsRecord() async throws {
        let store = DailyIssueStore(defaults: makeDefaults())
        let service = IssueService(poolProvider: BundledContentPoolProvider(), store: store)
        guard case .ready(let original) = try await service.todaysIssue(on: date(3), interests: [.science], tagAffinity: [:]) else {
            Testing.Issue.record("Paketteki havuz bir sayı çıkarmalı")
            return
        }
        let record = try #require(store.record(for: IssueDay(date(3))))
        let reopened = try #require(try await service.pastIssue(for: record))
        #expect(reopened.id == original.id)
        #expect(reopened.stories.map(\.id) == original.stories.map(\.id))
    }

    @Test func archiveListsOnlyEarlierDaysNewestFirst() async throws {
        let defaults = makeDefaults()
        let store = DailyIssueStore(defaults: defaults)
        let service = IssueService(poolProvider: BundledContentPoolProvider(), store: store)
        for day in [2, 3, 5] {
            _ = try await service.todaysIssue(on: date(day), interests: [.science], tagAffinity: [:])
        }
        let model = AppModel(
            preferences: PreferencesStore(defaults: defaults),
            progress: ReadingProgressStore(defaults: defaults),
            dailyIssues: store,
            now: { self.date(5) }
        )
        #expect(model.pastIssueRecords.map(\.dayKey) == ["2026-12-03", "2026-12-02"])
    }

    @Test func rereadingAnOldIssueDoesNotExtendTheStreak() {
        var clock = date(5)
        let progress = ReadingProgressStore(defaults: makeDefaults(), now: { clock })
        // 3 Aralık'ın sayısı arşivden 5 Aralık'ta bitirildi.
        progress.complete("issue-2026-12-03")
        #expect(progress.streak(on: date(5)) == .none)
        clock = date(5)
        progress.complete("issue-2026-12-05")
        #expect(progress.streak(on: date(5)) == ReadingStreak(days: 1, includesToday: true))
    }
}

/// Haftalık özet: pazartesiden bugüne okunanlar.
struct WeeklyRecapTests {
    private var calendar: Calendar {
        var calendar = IssueAccessStore.weekCalendar
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    /// 2026-11-30 pazartesi, 2026-12-06 pazar.
    private func date(_ dayOfMonth: Int, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: dayOfMonth, hour: 9))!
    }

    private func completed(on date: Date) -> IssueProgress {
        IssueProgress(currentPageIndex: 6, startedAt: date, completedAt: date)
    }

    @Test func countsOnlyThisWeek() {
        let progress = [
            "issue-2026-11-29": completed(on: date(29, month: 11)), // geçen hafta (pazar)
            "issue-2026-11-30": completed(on: date(30, month: 11)), // bu haftanın pazartesisi
            "issue-2026-12-04": completed(on: date(4)),
            "issue-2026-12-05": IssueProgress(currentPageIndex: 2, startedAt: date(5)),
        ]
        let signals = [
            InterestSignal(kind: .readThrough, tags: ["history"], at: date(29, month: 11)),
            InterestSignal(kind: .readThrough, tags: ["science", "space"], at: date(1)),
            InterestSignal(kind: .readThrough, tags: ["science"], at: date(4)),
            InterestSignal(kind: .deepDive, tags: ["space"], at: date(4)),
            InterestSignal(kind: .skipped, tags: ["economy"], at: date(4)),
        ]
        let recap = WeeklyRecap(
            progress: progress, signals: signals, streak: ReadingStreak(days: 2, includesToday: true),
            now: date(5), calendar: calendar
        )
        #expect(recap.issuesCompleted == 2)
        #expect(recap.storiesRead == 2)
        // Bilim ve uzay ikişer kez; eşitlikte konuların sabit sırası. Geçilen yazı sayılmaz.
        #expect(recap.topInterests == [.science, .space])
        #expect(recap.streakDays == 2)
        #expect(!recap.isEmpty)
        #expect(calendar.isDate(recap.weekStart, inSameDayAs: date(30, month: 11)))
    }

    @Test func emptyWeekIsEmpty() {
        let recap = WeeklyRecap(progress: [:], signals: [], streak: .none, now: date(5), calendar: calendar)
        #expect(recap.isEmpty)
        #expect(recap.topInterests.isEmpty)
    }
}

/// Mini sınav: editörün sorusu varsa o, yoksa "Akılda kalsın" cümlelerinden üretilen soru.
struct IssueQuizTests {
    private func story(_ id: String, keyIdea: String, quiz: StoryQuiz? = nil) -> Story {
        Story(id: id, kind: .curiosity, title: "Başlık \(id)", whatHappened: "", context: "", whyItMatters: "",
              keyIdea: keyIdea, sources: [], tags: [], readingSeconds: 60, imageName: nil, deepDive: nil, quiz: quiz)
    }

    private func issue(_ stories: [Story]) -> MorningCup.Issue {
        MorningCup.Issue(
            id: "issue-2026-12-05", date: .now, title: "", stories: stories,
            todayILearned: TodayILearned(title: "", text: "", source: Source(title: "", url: URL(string: "https://example.org")!), readingSeconds: 20),
            question: DailyQuestion(prompt: "", detail: nil, options: [], readingSeconds: 30)
        )
    }

    @Test func derivesThreeQuestionsFromKeyIdeas() {
        let stories = (1...5).map { story("s\($0)", keyIdea: "Ana fikir \($0) burada.") }
        let quiz = IssueQuiz(issue: issue(stories))
        #expect(quiz.questions.count == 3)
        for question in quiz.questions {
            let source = stories.first { $0.id == question.id }!
            #expect(question.options.count == 3)
            #expect(Set(question.options).count == 3)
            #expect(question.options[question.answerIndex] == source.keyIdea)
            #expect(question.prompt.contains(source.title))
        }
        // Aynı sayı her açılışta aynı sınavı verir.
        #expect(quiz == IssueQuiz(issue: issue(stories)))
    }

    @Test func authoredQuestionsComeFirstAndKeepTheirAnswer() {
        let authored = StoryQuiz(question: "Voyager 1 hangi yıl fırlatıldı?", options: ["1977", "1969", "1989", "1999"], answerIndex: 0)
        var stories = (1...5).map { story("s\($0)", keyIdea: "Ana fikir \($0) burada.") }
        stories[4] = story("s5", keyIdea: "Ana fikir 5 burada.", quiz: authored)
        let quiz = IssueQuiz(issue: issue(stories))
        #expect(quiz.questions.count == 3)
        let question = quiz.questions.first { $0.id == "s5" }
        #expect(question?.prompt == authored.question)
        #expect(question.map { $0.options[$0.answerIndex] } == "1977")
        #expect(question.map { Set($0.options) } == Set(authored.options))
    }

    @Test func placeholdersAndBrokenQuestionsAreSkipped() {
        // Ana fikirler yer tutucu: üretilecek soru yok, sınav gösterilmez.
        #expect(IssueQuiz(issue: issue((1...5).map { story("s\($0)", keyIdea: "—") })).isEmpty)
        // Doğru cevabı seçeneklerin dışında kalan soru kullanılmaz.
        let broken = StoryQuiz(question: "Soru?", options: ["a", "b"], answerIndex: 5)
        #expect(!broken.isValid)
        #expect(IssueQuiz(issue: issue([story("s1", keyIdea: "—", quiz: broken)])).isEmpty)
        #expect(!StoryQuiz(question: "Soru?", options: ["a", "a"], answerIndex: 0).isValid)
    }

    @Test func malformedQuizDoesNotBreakDecoding() throws {
        let json = #"{"question": "Soru?", "options": "yanlış biçim"}"#
        let quiz = try JSONDecoder().decode(StoryQuiz.self, from: Data(json.utf8))
        #expect(!quiz.isValid)
    }
}

/// Keşfet: yalnızca yayımlanabilir yazılar, konulara göre.
struct ExploreCatalogTests {
    @Test func bundledPoolIsGroupedByTopic() async throws {
        let pool = try await BundledContentPoolProvider().pool(for: IssueDay(.now), language: "tr")
        let catalog = ExploreCatalog(pool: pool, language: "tr")

        let publishable = pool.stories.filter(ContentQuality.isPublishable)
        #expect(!catalog.isEmpty)
        #expect(catalog.stories.map(\.id) == publishable.map(\.id))
        // Taslak ve yayından kaldırılan yazılar hiçbir konuda görünmez.
        #expect(catalog.stories.allSatisfy { story in pool.story(id: story.id)?.status == .approved })
        #expect(catalog.stories.allSatisfy { $0.language == "tr" })

        for group in catalog.families {
            #expect(!group.topics.isEmpty)
            for topic in group.topics {
                let stories = catalog.stories(for: topic.interest)
                #expect(topic.interest.family == group.family)
                #expect(stories.count == topic.count)
                #expect(stories.allSatisfy { $0.tags.contains(topic.interest.rawValue) })
                // Asıl konusu bu olanlar önce gelir.
                let firstOther = stories.firstIndex { $0.primaryInterest != topic.interest } ?? stories.count
                #expect(stories[firstOther...].allSatisfy { $0.primaryInterest != topic.interest })
            }
        }
    }

    @Test func emptyTopicsAreHidden() {
        #expect(ExploreCatalog.empty.families.isEmpty)
        #expect(ExploreCatalog.empty.stories(for: .space).isEmpty)
    }
}

/// Vurgular ve notlar.
struct HighlightStoreTests {
    private func makeDefaults() -> UserDefaults {
        let name = "highlight-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func sentencePiecesRebuildTheText() {
        let text = "Bal bozulmaz. Çünkü içinde çok az su vardır!  Peki ya nem?"
        let pieces = Highlight.sentencePieces(in: text)
        #expect(pieces.count == 3)
        #expect(pieces.joined() == text)
        #expect(Highlight.normalized(pieces[1]) == "Çünkü içinde çok az su vardır!")
        #expect(Highlight.sentencePieces(in: "").isEmpty)
        // Japonca gibi boşluksuz dillerde de cümle sınırı bulunur.
        #expect(Highlight.sentencePieces(in: "蜂蜜は腐りません。水分が少ないからです。").count == 2)
    }

    @Test func savingNotingAndRemoving() {
        var clock = Date(timeIntervalSince1970: 1_800_000_000)
        let defaults = makeDefaults()
        let store = HighlightStore(defaults: defaults, now: { clock })
        #expect(store.updatedAt == nil)

        store.save(" Bal bozulmaz. ", note: "  ", storyID: "honey", storyTitle: "Bal", language: "tr")
        #expect(store.items.count == 1)
        #expect(store.items.first?.text == "Bal bozulmaz.")
        #expect(store.items.first?.note == nil)
        #expect(store.texts(in: "honey") == ["Bal bozulmaz."])
        #expect(store.texts(in: "other").isEmpty)

        // Aynı cümle yeniden kaydedilince çoğalmaz, notu güncellenir.
        clock = clock.addingTimeInterval(60)
        store.save("Bal bozulmaz.", note: "Annemin kavanozu", storyID: "honey", storyTitle: "Bal", language: "tr")
        #expect(store.items.count == 1)
        #expect(store.highlight("Bal bozulmaz. ", in: "honey")?.note == "Annemin kavanozu")
        #expect(store.updatedAt == clock)

        // Kalıcıdır.
        #expect(HighlightStore(defaults: defaults).items == store.items)

        store.remove(Highlight.id(storyID: "honey", text: "Bal bozulmaz."))
        #expect(store.items.isEmpty)
    }

    @Test func syncedHighlightsDoNotCountAsLocalChanges() {
        let store = HighlightStore(defaults: makeDefaults())
        let stamp = Date(timeIntervalSince1970: 1_700_000_000)
        let highlight = Highlight(storyID: "s", storyTitle: "Başlık", text: "Cümle.", note: nil, createdAt: stamp, language: "tr")
        store.applySynced([highlight], updatedAt: stamp)
        #expect(store.items == [highlight])
        #expect(store.updatedAt == stamp)
    }

    @Test func newestHighlightsWinWhenDevicesMerge() {
        let old = Date(timeIntervalSince1970: 1_700_000_000)
        let new = old.addingTimeInterval(3_600)
        let highlight = Highlight(storyID: "s", storyTitle: "Başlık", text: "Cümle.", note: "not", createdAt: old, language: "tr")
        var phone = ReaderStateDocument()
        phone.highlights = .init(value: [highlight], updatedAt: old)
        var tablet = ReaderStateDocument()
        tablet.highlights = .init(value: [], updatedAt: new)
        // Tablette silinen vurgu geri gelmez.
        #expect(phone.merged(with: tablet).highlights?.value.isEmpty == true)
        #expect(tablet.merged(with: phone).highlights?.value.isEmpty == true)
        // Vurgu alanı olmayan eski belgeyle birleşince vurgular korunur.
        #expect(phone.merged(with: ReaderStateDocument()).highlights?.value == [highlight])
    }
}

/// Onboarding sonundaki deneme teklifi herkese bir kez sunulur.
struct TrialOfferTests {
    @Test func offeredOncePerDeviceAndSurvivesSignOut() {
        let name = "trial-offer-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let preferences = PreferencesStore(defaults: defaults)
        let model = AppModel(preferences: preferences, widget: NoWidget())
        #expect(model.shouldOfferTrialAfterOnboarding)

        preferences.hasSeenTrialOffer = true
        #expect(!model.shouldOfferTrialAfterOnboarding)
        // Teklifi görmek tercih değişikliği sayılmaz; hesapla eşitlenmez.
        #expect(preferences.updatedAt == nil)

        // Çıkış onboarding'i baştan başlatır ama teklif yeniden gösterilmez.
        preferences.reset()
        #expect(PreferencesStore(defaults: defaults).hasSeenTrialOffer)
        #expect(!model.shouldOfferTrialAfterOnboarding)
    }
}
