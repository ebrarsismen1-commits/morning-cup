import Foundation

/// Bir günün kişisel sayısı: 5 ana story + "Today I Learned" + günün sorusu.
struct Issue: Codable, Identifiable, Hashable {
    let id: String
    let date: Date
    let title: String
    let stories: [Story]
    let todayILearned: TodayILearned
    let question: DailyQuestion
    /// Story kimliğine göre seçim gerekçeleri; eski kayıtlardan açılan sayılarda yoktur.
    var reasons: [String: SelectionReasons]? = nil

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
        case .story(let story): story.headerLabel
        case .todayILearned(let til):
            String(localized: "Bugün ne öğrendim", bundle: AppLocale.bundle(forContentLanguage: til.language))
        case .question(let question):
            String(localized: "Günün sorusu", bundle: AppLocale.bundle(forContentLanguage: question.language))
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
    /// Editörün eklediği isteğe bağlı görsel bağlantısı (`stories.image_url`). Metin olarak çözülür:
    /// bozuk bir bağlantı bütün havuzun çözülmesini engellemesin. Yoksa kapakta konunun renk geçişi durur.
    var imageURL: String? = nil

    /// Kapakta gösterilecek görsel; yalnızca geçerli https bağlantıları.
    var coverImageURL: URL? {
        guard let imageURL, let url = URL(string: imageURL.trimmingCharacters(in: .whitespaces)),
              url.scheme?.lowercased() == "https", url.host() != nil else { return nil }
        return url
    }

    /// Kapağın rengini ve simgesini belirleyen konu: bilinen ilk etiket.
    var primaryInterest: Interest? {
        tags.lazy.compactMap(Interest.init(rawValue:)).first
    }

    /// Yazının içerik dili; sayı hazırlanırken kayıttan doldurulur (havuz JSON'unda yoktur). Eski
    /// kayıtlarda boştur, o zaman etiket menü dilinde gösterilir.
    var language: String? = nil

    /// Yazı türünün etiketi, yazıyla aynı dilde.
    var kindLabel: String { kind.label(in: language) }

    /// Editörün yazdığı isteğe bağlı sınav sorusu (`stories.quiz`). Yoksa sayı sonundaki mini sınav
    /// soruyu "Akılda kalsın" cümlelerinden üretir.
    var quiz: StoryQuiz? = nil

    /// Yazı bir mini serinin bölümüyse seri ve sırası. Bölümler normal yerlere seçilmez;
    /// yalnızca seriyi okuyan okurun sayısına "Sana göre" yerine girer.
    var series: StorySeriesRef? = nil

    /// Serinin adı; sayı ve Keşfet hazırlanırken havuzdan doldurulur (story JSON'unda yoktur).
    var seriesTitle: String? = nil

    /// Geçerli bir seri bölümü mü?
    var isSeriesEpisode: Bool { series?.isValid ?? false }

    /// Başlığın üstündeki satır: seri bölümünde "Enflasyon · Bölüm 2", değilse yazı türü.
    var headerLabel: String {
        guard let series, series.isValid, let seriesTitle else { return kindLabel }
        let bundle = AppLocale.bundle(forContentLanguage: language)
        return "\(seriesTitle) · " + String(localized: "Bölüm \(series.position)", bundle: bundle)
    }
}

/// Bir yazının çoktan seçmeli sorusu. Eksik alanlar çözmeyi bozmaz (bütün havuz tek yanıtta gelir);
/// kullanılmadan önce `isValid` ile denetlenir.
struct StoryQuiz: Codable, Hashable {
    var question: String
    var options: [String]
    var answerIndex: Int

    init(question: String, options: [String], answerIndex: Int) {
        self.question = question
        self.options = options
        self.answerIndex = answerIndex
    }

    init(from decoder: Decoder) throws {
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        question = (try? container?.decode(String.self, forKey: .question)) ?? ""
        options = (try? container?.decode([String].self, forKey: .options)) ?? []
        answerIndex = (try? container?.decode(Int.self, forKey: .answerIndex)) ?? -1
    }

    /// Soru dolu, 2–4 farklı ve dolu seçenek var, doğru cevap bunlardan biri.
    var isValid: Bool {
        let trimmed = options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        return !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (2...4).contains(trimmed.count)
            && !trimmed.contains(where: \.isEmpty)
            && Set(trimmed).count == trimmed.count
            && options.indices.contains(answerIndex)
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

    /// Okura gösterilen etiket, verilen içerik dilinde (`nil`: menü dili).
    func label(in language: String?) -> String {
        let bundle = AppLocale.bundle(forContentLanguage: language)
        return switch self {
        case .development: String(localized: "Önemli gelişme", bundle: bundle)
        case .interest: String(localized: "Sana göre", bundle: bundle)
        case .curiosity: String(localized: "Merak", bundle: bundle)
        case .culture: String(localized: "Kültür molası", bundle: bundle)
        }
    }

    /// Analitik ve editör uyarılarında kullanılan, dile göre değişmeyen ad (`issue_delayed` olayı,
    /// `analytics.daily_delays`, `pool_readiness`).
    var reportName: String {
        switch self {
        case .development: "Önemli gelişme"
        case .interest: "Sana göre"
        case .curiosity: "Merak"
        case .culture: "Kültür molası"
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
    /// İçeriğin dili; "Bugün ne öğrendim" etiketi bu dilde gösterilir. Sayı oluşturulurken doldurulur.
    var language: String? = nil
}

struct DailyQuestion: Codable, Hashable {
    let prompt: String
    let detail: String?
    /// Doğru cevabı olmayan, düşündürmeye yönelik seçenekler.
    let options: [String]
    let readingSeconds: Int
    /// Sorunun içerik dili; etiketi bu dilde gösterilir.
    var language: String? = nil
}

extension Int {
    /// 150 → "2 dk 30 sn", 60 → "1 dk", 45 → "45 sn". Diğer dillerdeki kısaltmalar String Catalog'da.
    var readingDurationText: String {
        let minutes = self / 60
        let seconds = self % 60
        switch (minutes, seconds) {
        case (0, _): return String(localized: "\(seconds) sn", comment: "Okuma süresi: saniye")
        case (_, 0): return String(localized: "\(minutes) dk", comment: "Okuma süresi: dakika")
        default: return String(localized: "\(minutes) dk \(seconds) sn", comment: "Okuma süresi: dakika ve saniye")
        }
    }
}
