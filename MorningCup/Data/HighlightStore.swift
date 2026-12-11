import Foundation
import Observation

/// Okurun bir yazıda vurguladığı cümle ve isteğe bağlı notu. Cümlenin kopyası saklanır; yazı sonradan
/// düzeltilse ya da yayından kalksa da vurgu Kaydedilenler'de kalır.
struct Highlight: Codable, Identifiable, Hashable {
    let storyID: String
    let storyTitle: String
    let text: String
    var note: String?
    let createdAt: Date
    /// Yazının içerik dili; eski kayıtlarda yoktur.
    var language: String?
    /// Yazının konu etiketleri; vurgu, öğrenilmiş ilgiye bu konular için sinyal olur (`InterestModel`).
    /// Bu alan eklenmeden önceki vurgularda yoktur.
    var tags: [String]? = nil

    var id: String { Self.id(storyID: storyID, text: text) }

    static func id(storyID: String, text: String) -> String {
        "\(storyID)|\(text)"
    }

    /// Metni cümlelere ayırır; her parça, aradaki boşluklarla birlikte özgün metnin bir dilimidir,
    /// yani parçalar art arda eklenince metin aynen geri gelir. Dile göre cümle sınırlarını sistem bulur.
    static func sentencePieces(in text: String) -> [String] {
        var pieces: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: [.bySentences, .substringNotRequired]) { _, _, enclosing, _ in
            pieces.append(String(text[enclosing]))
        }
        return pieces.isEmpty && !text.isEmpty ? [text] : pieces
    }

    /// Vurgunun saklanan biçimi: baştaki ve sondaki boşluklar olmadan.
    static func normalized(_ sentence: String) -> String {
        sentence.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

@Observable
final class HighlightStore {
    private static let key = "highlights.v1"
    private static let updatedKey = "highlights.updatedAt"

    private let defaults: UserDefaults
    private let now: () -> Date
    private var isApplyingSynced = false
    private(set) var items: [Highlight] {
        didSet {
            persist()
            if !isApplyingSynced { updatedAt = now() }
        }
    }
    /// Son yerel değişiklik; cihazlar arası birleştirmede yenisi kazanır.
    private(set) var updatedAt: Date? {
        didSet { defaults.set(updatedAt, forKey: Self.updatedKey) }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        updatedAt = defaults.object(forKey: Self.updatedKey) as? Date
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode([Highlight].self, from: data) {
            items = decoded
        } else {
            items = []
        }
    }

    /// En son vurgulanan en üstte.
    var newestFirst: [Highlight] {
        items.sorted { $0.createdAt > $1.createdAt }
    }

    func highlight(_ sentence: String, in storyID: String) -> Highlight? {
        let id = Highlight.id(storyID: storyID, text: Highlight.normalized(sentence))
        return items.first { $0.id == id }
    }

    /// Bir yazıda vurgulanan cümleler.
    func texts(in storyID: String) -> Set<String> {
        Set(items.lazy.filter { $0.storyID == storyID }.map(\.text))
    }

    /// Cümleyi vurgular ya da var olan vurgunun notunu günceller. Boş not, not yok demektir.
    func save(_ sentence: String, note: String?, storyID: String, storyTitle: String, language: String?, tags: [String] = []) {
        let text = Highlight.normalized(sentence)
        guard !text.isEmpty else { return }
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = trimmedNote?.isEmpty == false ? trimmedNote : nil
        if let index = items.firstIndex(where: { $0.id == Highlight.id(storyID: storyID, text: text) }) {
            guard items[index].note != cleanNote else { return }
            items[index].note = cleanNote
        } else {
            items.append(Highlight(storyID: storyID, storyTitle: storyTitle, text: text, note: cleanNote, createdAt: now(), language: language, tags: tags.isEmpty ? nil : tags))
        }
    }

    func remove(_ id: String) {
        items.removeAll { $0.id == id }
    }

    /// Hesaptan gelen vurgular; yerel değişiklik sayılmaz.
    func applySynced(_ items: [Highlight], updatedAt: Date?) {
        isApplyingSynced = true
        self.items = items
        self.updatedAt = updatedAt
        isApplyingSynced = false
    }

    func reset() {
        applySynced([], updatedAt: nil)
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
