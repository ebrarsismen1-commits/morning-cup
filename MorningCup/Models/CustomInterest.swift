import Foundation

/// Premium okurun ilgi alanlarında "Diğer" ile kendi yazdığı konu (ör. "satranç", "Formula 1").
///
/// Okurun yazdığı metin sunucuya gider (`set_custom_interests`); editörler haftanın en çok istenen
/// konularını `custom_interest_requests` ile görür ve bu konular için yazı hazırlar. Böyle bir yazı
/// normal konu etiketinin yanında `custom:<anahtar>` etiketini taşır (ör. `custom:satranc`); sayı
/// seçilirken bu etiket okurun kendi konusuyla eşleşirse yazı öne çıkar.
///
/// Anahtar, `scripts/quality.py` içindeki `custom_interest_key` ile aynı kuralla üretilir;
/// ikisi birlikte değiştirilir.
nonisolated enum CustomInterest {
    /// Okur başına en çok bu kadar kendi konusu.
    static let maxCount = 3
    static let maxLength = 40
    static let minLength = 2
    static let tagPrefix = "custom:"

    /// Fazla boşlukları atar; çok kısa ya da uzunsa `nil`.
    static func cleaned(_ text: String) -> String? {
        let collapsed = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard (minLength...maxLength).contains(collapsed.count) else { return nil }
        return collapsed
    }

    /// Büyük/küçük harf ve aksan farkı gözetmeyen anahtar: "Satranç " ve "satranc" aynıdır.
    /// Harf ve rakam dışındaki her şey tek "-" olur.
    static func key(_ text: String) -> String {
        let lowered = text
            .replacingOccurrences(of: "İ", with: "i")
            .lowercased()
            .replacingOccurrences(of: "ı", with: "i")
        let folded = lowered.folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil)
        var result = ""
        var pendingDash = false
        for character in folded {
            if character.isLetter || character.isNumber {
                if pendingDash && !result.isEmpty { result.append("-") }
                result.append(character)
                pendingDash = false
            } else {
                pendingDash = true
            }
        }
        return result
    }

    static func tag(_ text: String) -> String { tagPrefix + key(text) }

    static func isCustomTag(_ tag: String) -> Bool {
        tag.hasPrefix(tagPrefix) && tag.count > tagPrefix.count
    }

    /// Listeye ekler: temizlenemiyorsa, zaten varsa (anahtarı aynıysa) ya da liste doluysa değişmez.
    static func adding(_ text: String, to list: [String]) -> [String] {
        guard let cleaned = cleaned(text), list.count < maxCount,
              !list.contains(where: { key($0) == key(cleaned) }) else { return list }
        return list + [cleaned]
    }
}
