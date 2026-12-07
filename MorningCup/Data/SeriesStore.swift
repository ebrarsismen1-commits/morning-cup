import Foundation
import Observation

/// Okurun bir mini serideki ilerlemesi.
struct SeriesProgress: Codable, Hashable {
    /// Okunup geçilen son bölüm (0: henüz hiç bölüm okunmadı).
    var finishedPosition: Int
    var startedAt: Date
    /// Serinin son bölümü okunduğunda dolar.
    var finishedAt: Date?
}

/// Okurun seri durumu: süren seri ve başladığı bütün serilerdeki ilerleme. Hesapla eşitlenir.
struct SeriesState: Codable, Hashable {
    /// Şu an okunan seri; bitince ya da bırakılınca boşalır.
    var activeSeriesID: String?
    var progress: [String: SeriesProgress] = [:]

    /// İki cihazın durumunu birleştirir. Her seride en ileri bölüm kalır (bir cihaz ilerlemeyi geri
    /// alamaz); süren seri en son değişen cihazınkidir.
    static func merged(newer: SeriesState, older: SeriesState) -> SeriesState {
        var result = newer
        for (id, theirs) in older.progress {
            guard let ours = result.progress[id] else {
                result.progress[id] = theirs
                continue
            }
            result.progress[id] = SeriesProgress(
                finishedPosition: max(ours.finishedPosition, theirs.finishedPosition),
                startedAt: min(ours.startedAt, theirs.startedAt),
                finishedAt: [ours.finishedAt, theirs.finishedAt].compactMap(\.self).min()
            )
        }
        return result
    }
}

/// Mini seri ilerlemesi (cihazda, hesapla eşitlenir).
@Observable
final class SeriesStore {
    private static let key = "series.v1"
    private static let updatedKey = "series.updatedAt"

    private let defaults: UserDefaults
    private let now: () -> Date
    private var isApplyingSynced = false
    private(set) var state: SeriesState {
        didSet {
            persist()
            if !isApplyingSynced { updatedAt = now() }
        }
    }
    /// Son yerel değişiklik; cihazlar arası birleştirmede süren seriyi yenisi belirler.
    private(set) var updatedAt: Date? {
        didSet { defaults.set(updatedAt, forKey: Self.updatedKey) }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        updatedAt = defaults.object(forKey: Self.updatedKey) as? Date
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(SeriesState.self, from: data) {
            state = decoded
        } else {
            state = SeriesState()
        }
    }

    var activeSeriesID: String? { state.activeSeriesID }

    func progress(for seriesID: String) -> SeriesProgress? { state.progress[seriesID] }

    /// Seride okunacak sıradaki bölüm (1'den başlar).
    func nextPosition(for seriesID: String) -> Int {
        (state.progress[seriesID]?.finishedPosition ?? 0) + 1
    }

    func isFinished(_ seriesID: String) -> Bool {
        state.progress[seriesID]?.finishedAt != nil
    }

    /// Seriye başlar ya da yarım kalan seriye döner; süren başka seri varsa onun yerini alır
    /// (o serideki ilerleme saklanır).
    func start(_ seriesID: String) {
        var next = state
        next.activeSeriesID = seriesID
        if next.progress[seriesID] == nil {
            next.progress[seriesID] = SeriesProgress(finishedPosition: 0, startedAt: now(), finishedAt: nil)
        }
        state = next
    }

    /// Seriyi bırakır; ilerleme saklanır, okur sonra kaldığı yerden devam edebilir.
    func leave() {
        guard state.activeSeriesID != nil else { return }
        state.activeSeriesID = nil
    }

    /// Bir bölüm okundu. Yalnızca ilerletir; aynı ya da önceki bölüm yeniden okununca değişmez.
    /// Son bölümle seri biter ve süren seri boşalır.
    func markFinished(seriesID: String, position: Int, episodeCount: Int) {
        guard let current = state.progress[seriesID], position > current.finishedPosition else { return }
        var next = state
        var progress = current
        progress.finishedPosition = position
        if position >= episodeCount {
            progress.finishedAt = now()
            if next.activeSeriesID == seriesID { next.activeSeriesID = nil }
        }
        next.progress[seriesID] = progress
        state = next
    }

    /// Hesaptan gelen durum; yerel değişiklik sayılmaz.
    func applySynced(_ state: SeriesState, updatedAt: Date?) {
        isApplyingSynced = true
        self.state = state
        self.updatedAt = updatedAt
        isApplyingSynced = false
    }

    func reset() {
        applySynced(SeriesState(), updatedAt: nil)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
