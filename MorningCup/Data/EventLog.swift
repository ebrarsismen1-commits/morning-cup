import Foundation

/// Pilot ölçümleri için uygulama olayları. MVP başarı ölçütlerini (tamamlama, geri dönüş,
/// aktif okuma süresi, "yeni bir şey öğrendim" yanıtı) hesaplamaya yetecek kadar bilgi taşır.
struct AppEvent: Codable, Equatable, Identifiable {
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
        case paywallViewed = "paywall_viewed"
        case subscriptionPurchased = "subscription_purchased"
        case purchasesRestored = "purchases_restored"
        /// Onboarding bitti; değer `OnboardingAnswers` JSON'u.
        case onboardingCompleted = "onboarding_completed"
        /// Bugünün sayısı çıkmadı; değer eksik yerler.
        case issueDelayed = "issue_delayed"
        /// Sabah hatırlatması açıldı ("08:00") ya da kapandı ("off").
        case reminderChanged = "reminder_changed"
        /// Sabah hatırlatmasına dokunularak açıldı.
        case reminderOpened = "reminder_opened"
    }

    /// Sunucuda çift kaydı önleyen kimlik.
    var id = UUID()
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

/// Sınırlı sayıda olayı UserDefaults'ta tutan liste; en eskiler önce düşer.
struct StoredEventList {
    let key: String
    let capacity: Int
    let defaults: UserDefaults

    var events: [AppEvent] {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([AppEvent].self, from: data) else { return [] }
        return decoded
    }

    func append(_ event: AppEvent) {
        replace(with: events + [event])
    }

    func remove(_ ids: Set<UUID>) {
        replace(with: events.filter { !ids.contains($0.id) })
    }

    private func replace(with events: [AppEvent]) {
        let kept = Array(events.suffix(capacity))
        if let data = try? JSONEncoder().encode(kept) {
            defaults.set(data, forKey: key)
        }
    }
}

/// Olayları cihazda tutar.
final class LocalEventLog: EventTracking {
    static let capacity = 1_000

    private let list: StoredEventList
    private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        list = StoredEventList(key: "events.v1", capacity: Self.capacity, defaults: defaults)
        self.now = now
    }

    var events: [AppEvent] { list.events }

    func track(_ name: AppEvent.Name, issueID: String?, storyID: String?, value: String?) {
        append(AppEvent(name: name, issueID: issueID, storyID: storyID, value: value, at: now()))
    }

    func append(_ event: AppEvent) {
        list.append(event)
    }
}

/// Olayları sunucuya gönderen taraf; Supabase'de `record_events`.
protocol EventUploading {
    func upload(_ events: [AppEvent]) async throws
}

/// Olayları cihaza yazar ve gönderilmeyi bekleyenler kuyruğuna ekler. Kuyruk toplu hâlde gönderilir;
/// gönderilemeyen olaylar bağlantı gelene kadar kuyrukta kalır.
final class SyncingEventTracker: EventTracking {
    static let batchSize = 200
    static let pendingCapacity = 5_000

    let local: LocalEventLog
    private let pending: StoredEventList
    private let uploader: any EventUploading
    private let now: () -> Date
    private var flushTask: Task<Void, Never>?
    private var scheduledFlush: Task<Void, Never>?

    init(local: LocalEventLog, uploader: any EventUploading, defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.local = local
        self.uploader = uploader
        self.now = now
        pending = StoredEventList(key: "events.pending.v1", capacity: Self.pendingCapacity, defaults: defaults)
    }

    var pendingEvents: [AppEvent] { pending.events }

    func track(_ name: AppEvent.Name, issueID: String?, storyID: String?, value: String?) {
        let event = AppEvent(name: name, issueID: issueID, storyID: storyID, value: value, at: now())
        local.append(event)
        pending.append(event)
        scheduleFlush()
    }

    /// Kısa aralıklarla gelen olayları tek istekte toplamak için biraz bekler.
    private func scheduleFlush(after delay: Duration = .seconds(5)) {
        scheduledFlush?.cancel()
        scheduledFlush = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.flush()
        }
    }

    /// Bekleyen olayları gönderir. Aynı anda tek gönderim çalışır.
    func flush() async {
        if let flushTask { return await flushTask.value }
        let task = Task { [weak self] in
            guard let self else { return }
            while true {
                let batch = Array(self.pending.events.prefix(Self.batchSize))
                guard !batch.isEmpty else { return }
                do {
                    try await self.uploader.upload(batch)
                    self.pending.remove(Set(batch.map(\.id)))
                    backendLog.debug("\(batch.count) olay gönderildi")
                } catch {
                    backendLog.error("Olaylar gönderilemedi: \(error.localizedDescription)")
                    // Bağlantı yoksa olaylar kuyrukta kalır; bir sonraki denemede gönderilir.
                    return
                }
            }
        }
        flushTask = task
        await task.value
        flushTask = nil
    }
}

extension SupabaseClient: EventUploading {
    private struct Payload: Encodable {
        struct Event: Encodable {
            let client_event_id: UUID
            let name: String
            let issue_id: String?
            let story_id: String?
            let value: String?
            let occurred_at: Date
        }
        let p_events: [Event]
    }

    func upload(_ events: [AppEvent]) async throws {
        let payload = Payload(p_events: events.map {
            .init(client_event_id: $0.id, name: $0.name.rawValue, issue_id: $0.issueID, story_id: $0.storyID, value: $0.value, occurred_at: $0.at)
        })
        _ = try await rpc("record_events", body: payload)
    }
}
