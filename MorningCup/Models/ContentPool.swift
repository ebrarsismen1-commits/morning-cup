import Foundation

/// Editoryal yayın durumu. Yapay zekâ taslakları `draft` olarak gelir; yalnızca editörün
/// onayladığı (`approved`) içerik kullanıcılara seçilebilir. `withdrawn`, yayından kaldırılan içeriktir.
enum PublicationStatus: String, Codable {
    case draft
    case approved
    case withdrawn
}

/// Ortak günlük havuzdaki bir story. İçerik bir kez hazırlanır, kullanıcılara bu havuzdan seçilir.
struct PoolStory: Codable, Identifiable, Hashable {
    let status: PublicationStatus
    /// Zamansız içerik: günün havuzu yetersizse kullanılabilir, belirli bir güne bağlı değildir.
    let isEvergreen: Bool
    let story: Story

    var id: String { story.id }
}

struct PoolTodayILearned: Codable, Identifiable, Hashable {
    let id: String
    let status: PublicationStatus
    let isEvergreen: Bool
    let item: TodayILearned
}

/// Günün sorusu kalıbı. Seçenekler, sayıya seçilen story'lerden oluşturulur.
struct QuestionTemplate: Codable, Identifiable, Hashable {
    let id: String
    let status: PublicationStatus
    let prompt: String
    let detail: String?
    let readingSeconds: Int
}

struct ContentPool: Codable {
    let stories: [PoolStory]
    let todayILearned: [PoolTodayILearned]
    let questions: [QuestionTemplate]
    /// Onaylı mini seriler. Eski sunucu yanıtlarında ve uygulamadaki havuzda yoktur.
    var series: [Series]? = nil

    func story(id: String) -> PoolStory? { stories.first { $0.id == id } }

    /// Yazıya seri adını işler (seri bölümü değilse ya da seri havuzda yoksa dokunmaz).
    func withSeriesTitle(_ story: Story) -> Story {
        guard let id = story.series?.id, let title = series?.first(where: { $0.id == id })?.title else { return story }
        var story = story
        story.seriesTitle = title
        return story
    }
    func til(id: String) -> PoolTodayILearned? { todayILearned.first { $0.id == id } }
    func question(id: String) -> QuestionTemplate? { questions.first { $0.id == id } }
}

/// Takvim günü anahtarı ("2026-10-13"). Aynı gün içinde sayı değişmez.
struct IssueDay: Hashable, Codable, Comparable, CustomStringConvertible {
    let key: String
    let date: Date

    init(_ date: Date, calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        key = String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
        self.date = calendar.startOfDay(for: date)
    }

    /// Gün anahtarından ("2026-10-13") günü kurar; anahtar bozuksa `nil`.
    init?(key: String, calendar: Calendar = .current) {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
        self.init(date, calendar: calendar)
        guard self.key == key else { return nil }
    }

    var description: String { key }

    static func < (lhs: IssueDay, rhs: IssueDay) -> Bool { lhs.key < rhs.key }
}
