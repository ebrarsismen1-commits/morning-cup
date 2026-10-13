import Foundation

/// Pilot ölçümleri için uygulama olayları. MVP başarı ölçütlerini (tamamlama, geri dönüş,
/// aktif okuma süresi, "yeni bir şey öğrendim" yanıtı) hesaplamaya yetecek kadar bilgi taşır.
struct AppEvent: Codable, Equatable {
    enum Name: String, Codable {
        case issueStarted = "issue_started"
        case pageViewed = "page_viewed"
        case issueCompleted = "issue_completed"
        case readingSession = "reading_session"
        case learnedAnswered = "learned_answered"
        case questionAnswered = "question_answered"
        case storySaved = "story_saved"
        case storyUnsaved = "story_unsaved"
        case feedbackGiven = "feedback_given"
        case deepDiveOpened = "deep_dive_opened"
        case sourceOpened = "source_opened"
    }

    let name: Name
    let issueID: String?
    let storyID: String?
    /// Olaya göre değişen tek değer: sayfa sırası, saniye, yanıt, sinyal vb.
    let value: String?
    let at: Date
}

protocol EventTracking {
    func track(_ name: AppEvent.Name, issueID: String?, storyID: String?, value: String?)
}

extension EventTracking {
    func track(_ name: AppEvent.Name, issueID: String? = nil, storyID: String? = nil, value: String? = nil) {
        track(name, issueID: issueID, storyID: storyID, value: value)
    }
}

/// Olayları cihazda tutar. Sunucu bağlantısı geldiğinde aynı arayüzle değiştirilir.
final class LocalEventLog: EventTracking {
    private static let key = "events.v1"
    static let capacity = 1_000

    private let defaults: UserDefaults
    private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
    }

    var events: [AppEvent] {
        guard let data = defaults.data(forKey: Self.key),
              let decoded = try? JSONDecoder().decode([AppEvent].self, from: data) else { return [] }
        return decoded
    }

    func track(_ name: AppEvent.Name, issueID: String?, storyID: String?, value: String?) {
        var all = events
        all.append(AppEvent(name: name, issueID: issueID, storyID: storyID, value: value, at: now()))
        if all.count > Self.capacity {
            all.removeFirst(all.count - Self.capacity)
        }
        if let data = try? JSONEncoder().encode(all) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
