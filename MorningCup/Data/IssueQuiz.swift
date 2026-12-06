import Foundation

/// Mini sınavın bir sorusu: bir yazıya bağlı, tek doğru cevaplı.
struct QuizQuestion: Identifiable, Hashable {
    /// Sorunun bağlı olduğu yazının kimliği.
    let id: String
    let prompt: String
    let options: [String]
    let answerIndex: Int
}

/// Sayı sonundaki mini sınav: bugünkü yazılardan en fazla üç soru.
///
/// Editörün soru yazdığı yazılar (`Story.quiz`) önce gelir. Kalan yerler, yazının "Akılda kalsın"
/// cümlesini sayıdaki diğer yazılarınkiler arasından seçtiren sorularla dolar; böylece sınav yeni
/// içerik beklemeden her dilde çalışır. Aynı sayı her açılışta aynı sınavı verir.
struct IssueQuiz: Equatable {
    static let questionCount = 3

    let questions: [QuizQuestion]

    var isEmpty: Bool { questions.isEmpty }

    init(issue: Issue) {
        let stories = issue.stories
        let authored = stories.filter { $0.quiz?.isValid == true }
        // Yer tutucu ("—") ya da boş ana fikirler soru olmaz.
        let withIdea = stories.filter { Self.isUsable($0.keyIdea) }
        let derivable = withIdea.count >= 3 ? withIdea.filter { $0.quiz?.isValid != true } : []

        // Üretilen sorularda hangi yazıların sorulacağı sayıya göre değişir ama sabittir.
        let derivedOrder = derivable.sorted {
            IssueComposer.stableFraction("quiz|\(issue.id)|\($0.id)") < IssueComposer.stableFraction("quiz|\(issue.id)|\($1.id)")
        }
        let chosen = Array((authored + derivedOrder).prefix(Self.questionCount))
        // Sorular okuma sırasıyla sorulur.
        let order = Dictionary(uniqueKeysWithValues: stories.enumerated().map { ($1.id, $0) })
        questions = chosen
            .sorted { order[$0.id, default: 0] < order[$1.id, default: 0] }
            .compactMap { story in
                if let quiz = story.quiz, quiz.isValid {
                    return Self.authoredQuestion(for: story, quiz: quiz, issueID: issue.id)
                }
                return Self.derivedQuestion(for: story, among: withIdea, issueID: issue.id)
            }
    }

    private static func isUsable(_ keyIdea: String) -> Bool {
        keyIdea.trimmingCharacters(in: .whitespacesAndNewlines).count > 3
    }

    /// Editör doğru cevabı çoğu zaman ilk sıraya yazar; seçenekler sabit bir sırayla karıştırılır.
    private static func authoredQuestion(for story: Story, quiz: StoryQuiz, issueID: String) -> QuizQuestion {
        let answer = quiz.options[quiz.answerIndex]
        let options = shuffled(quiz.options, key: "\(issueID)|\(story.id)")
        return QuizQuestion(id: story.id, prompt: quiz.question, options: options, answerIndex: options.firstIndex(of: answer) ?? 0)
    }

    private static func derivedQuestion(for story: Story, among stories: [Story], issueID: String) -> QuizQuestion? {
        let key = "\(issueID)|\(story.id)"
        let others = stories.filter { $0.id != story.id && $0.keyIdea != story.keyIdea }.map(\.keyIdea)
        let distractors = Array(shuffled(Array(Set(others)).sorted(), key: key).prefix(2))
        guard distractors.count == 2 else { return nil }
        let options = shuffled([story.keyIdea] + distractors, key: key + "|options")
        let bundle = AppLocale.bundle(forContentLanguage: story.language)
        return QuizQuestion(
            id: story.id,
            prompt: String(localized: "«\(story.title)» yazısının ana fikri hangisiydi?", bundle: bundle),
            options: options,
            answerIndex: options.firstIndex(of: story.keyIdea) ?? 0
        )
    }

    private static func shuffled(_ items: [String], key: String) -> [String] {
        items.sorted {
            IssueComposer.stableFraction("\(key)|\($0)") < IssueComposer.stableFraction("\(key)|\($1)")
        }
    }
}
