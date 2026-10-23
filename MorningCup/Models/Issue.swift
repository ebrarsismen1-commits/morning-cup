import Foundation

/// Bir günün kişisel sayısı: 5 ana story + "Today I Learned" + günün sorusu.
struct Issue: Codable, Identifiable, Hashable {
    let id: String
    let date: Date
    let title: String
    let stories: [Story]
    let todayILearned: TodayILearned
    let question: DailyQuestion

    /// Ana okuma süresi (dakika, yukarı yuvarlanır); Go Deeper dahil değildir.
    var estimatedMinutes: Int {
        let seconds = pages.reduce(0) { $0 + $1.readingSeconds }
        return Int((Double(seconds) / 60).rounded(.up))
    }

    /// Reader'da sırayla gösterilen sayfalar.
    var pages: [IssuePage] {
        stories.map(IssuePage.story) + [.todayILearned(todayILearned), .question(question)]
    }
}

enum IssuePage: Hashable, Identifiable {
    case story(Story)
    case todayILearned(TodayILearned)
    case question(DailyQuestion)

    var id: String {
        switch self {
        case .story(let story): "story-\(story.id)"
        case .todayILearned: "til"
        case .question: "question"
        }
    }

    var kicker: String {
        switch self {
        case .story(let story): story.kind.label
        case .todayILearned: "Today I learned"
        case .question: "Günün sorusu"
        }
    }

    var title: String {
        switch self {
        case .story(let story): story.title
        case .todayILearned(let til): til.title
        case .question(let question): question.prompt
        }
    }

    var readingSeconds: Int {
        switch self {
        case .story(let story): story.readingSeconds
        case .todayILearned(let til): til.readingSeconds
        case .question(let question): question.readingSeconds
        }
    }
}

struct Story: Codable, Identifiable, Hashable {
    let id: String
    let kind: StoryKind
    let title: String
    let whatHappened: String
    let context: String
    let whyItMatters: String
    let keyIdea: String
    let sources: [Source]
    let tags: [String]
    let readingSeconds: Int
    /// Editoryal illüstrasyonun asset adı; yoksa yer tutucu gösterilir.
    let imageName: String?
    /// Önceden hazırlanmış ve onaylanmış derin okuma; yalnızca seçili story'lerde bulunur.
    let deepDive: DeepDive?
    /// Telifsiz arşivden seçilmiş fotoğraf; yoksa `imageName` ya da yer tutucu gösterilir.
    var image: StoryImage? = nil
}

/// Story fotoğrafı ve atfı. Lisansların çoğu hak sahibinin adının gösterilmesini ister.
struct StoryImage: Codable, Hashable {
    let url: URL
    let credit: String
    let license: String?
    let sourceUrl: URL?

    /// Görselin altında gösterilen atıf satırı.
    var attribution: String {
        [credit, license].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// 3–5 dakikalık isteğe bağlı derin okuma. Ana okuma süresine dahil değildir.
struct DeepDive: Codable, Hashable {
    let title: String
    let intro: String
    let sections: [DeepDiveSection]
    let sources: [Source]
    let readingSeconds: Int
}

struct DeepDiveSection: Codable, Hashable {
    let title: String
    let body: String
}

enum StoryKind: String, Codable, Hashable {
    case development
    case interest
    case curiosity
    case culture

    var label: String {
        switch self {
        case .development: "Önemli gelişme"
        case .interest: "Sana göre"
        case .curiosity: "Today’s curiosity"
        case .culture: "Kültür molası"
        }
    }

    var symbol: String {
        switch self {
        case .development: "globe.europe.africa"
        case .interest: "sparkles"
        case .curiosity: "moon.stars"
        case .culture: "building.columns"
        }
    }
}

struct Source: Codable, Hashable {
    let title: String
    let url: URL
}

struct TodayILearned: Codable, Hashable {
    let title: String
    let text: String
    let source: Source
    let readingSeconds: Int
}

struct DailyQuestion: Codable, Hashable {
    let prompt: String
    let detail: String?
    /// Doğru cevabı olmayan, düşündürmeye yönelik seçenekler.
    let options: [String]
    let readingSeconds: Int
}

extension Int {
    /// 150 → "2 dk 30 sn", 60 → "1 dk", 45 → "45 sn"
    var readingDurationText: String {
        let minutes = self / 60
        let seconds = self % 60
        switch (minutes, seconds) {
        case (0, _): return "\(seconds) sn"
        case (_, 0): return "\(minutes) dk"
        default: return "\(minutes) dk \(seconds) sn"
        }
    }
}
