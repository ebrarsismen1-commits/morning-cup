import Foundation
import Observation

/// Günlere göre oluşturulmuş sayı kayıtları ve daha önce okunan story'ler.
/// Aynı gün tekrar açıldığında sayı buradan okunur; yeniden seçim yapılmaz.
@Observable
final class DailyIssueStore {
    private enum Key {
        static let records = "dailyIssues.v1"
        static let read = "readStories.v1"
    }

    /// Bu kadar günlük kayıt saklanır; daha eskileri silinir.
    static let retainedDays = 30

    private let defaults: UserDefaults
    private var records: [String: IssueRecord] {
        didSet { persistRecords() }
    }
    private(set) var readStoryIDs: Set<String> {
        didSet { defaults.set(readStoryIDs.sorted(), forKey: Key.read) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Key.records),
           let decoded = try? JSONDecoder().decode([String: IssueRecord].self, from: data) {
            records = decoded
        } else {
            records = [:]
        }
        readStoryIDs = Set(defaults.stringArray(forKey: Key.read) ?? [])
    }

    func record(for day: IssueDay) -> IssueRecord? {
        records[day.key]
    }

    /// Verilen günden önceki son `days` günün kayıtları; yorgunluk denetiminde kullanılır.
    func records(before day: IssueDay, days: Int) -> [IssueRecord] {
        records.keys.filter { $0 < day.key }.sorted().suffix(days).compactMap { records[$0] }
    }

    func save(_ record: IssueRecord) {
        var updated = records
        updated[record.dayKey] = record
        let keep = Set(updated.keys.sorted().suffix(Self.retainedDays))
        records = updated.filter { keep.contains($0.key) }
    }

    /// Gün anahtarına göre tüm kayıtlar; hesapla eşitlenir.
    var allRecords: [String: IssueRecord] { records }

    func replaceAll(records: [String: IssueRecord], readStoryIDs: Set<String>) {
        self.records = records
        self.readStoryIDs = readStoryIDs
    }

    func markRead(_ storyID: String) {
        guard !readStoryIDs.contains(storyID) else { return }
        readStoryIDs.insert(storyID)
    }

    private func persistRecords() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: Key.records)
    }
}
