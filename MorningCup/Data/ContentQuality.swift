import Foundation

/// İçerik kalite kontrolü. Aynı kurallar `scripts/quality.py` içinde de vardır; yapay zekâ taslakları
/// editöre gitmeden önce oradan, havuzdaki içerik de sayı seçilmeden önce buradan geçer.
///
/// - `blocking`: okura gösterilmemesi gereken eksik ya da bozuk içerik. Onaylı olsa bile seçilmez.
/// - `warning`: editörün bakması gereken ama yayını engellemeyen durumlar.
enum ContentQuality {
    struct Finding: Equatable, CustomStringConvertible {
        enum Severity: Equatable {
            case blocking
            case warning
        }

        let itemID: String
        let severity: Severity
        let message: String

        var description: String { "\(itemID): \(message)" }
    }

    static let maxTitleLength = 90
    static let maxSectionLength = 600
    static let maxKeyIdeaLength = 160
    static let readingSecondsRange = 15...600
    /// Okuma süresinin metinle uyumlu sayıldığı dakikadaki kelime aralığı.
    static let plausibleWordsPerMinute = 40.0...250.0

    static func check(_ entry: PoolStory) -> [Finding] {
        let story = entry.story
        var findings: [Finding] = []
        func block(_ message: String) { findings.append(Finding(itemID: story.id, severity: .blocking, message: message)) }
        func warn(_ message: String) { findings.append(Finding(itemID: story.id, severity: .warning, message: message)) }

        let sections = [
            ("Başlık", story.title), ("Ne oldu?", story.whatHappened), ("Bağlam", story.context),
            ("Neden önemli?", story.whyItMatters), ("Akılda kalsın", story.keyIdea),
        ]
        for (name, text) in sections where text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            block("\(name) boş")
        }
        if story.sources.isEmpty { block("Kaynak yok") }
        findings += checkSources(story.sources, itemID: story.id)
        if story.tags.isEmpty { block("Etiket yok") }
        if !readingSecondsRange.contains(story.readingSeconds) {
            block("Okuma süresi \(story.readingSeconds) sn; \(readingSecondsRange.lowerBound)–\(readingSecondsRange.upperBound) arası olmalı")
        }

        if story.title.count > maxTitleLength { warn("Başlık \(story.title.count) karakter; en çok \(maxTitleLength)") }
        for (name, text) in sections.dropFirst().dropLast() where text.count > maxSectionLength {
            warn("\(name) \(text.count) karakter; en çok \(maxSectionLength)")
        }
        if story.keyIdea.count > maxKeyIdeaLength { warn("Akılda kalsın \(story.keyIdea.count) karakter; tek kısa cümle olmalı") }
        if sentenceCount(story.keyIdea) > 1 { warn("Akılda kalsın birden fazla cümle") }

        // `custom:` etiketleri okurların "Diğer" ile yazdığı konular içindir (`CustomInterest`), bilinmeyen sayılmaz.
        let unknownTags = Set(story.tags.filter { !CustomInterest.isCustomTag($0) }).subtracting(Interest.allCases.map(\.rawValue))
        if !unknownTags.isEmpty { warn("Bilinmeyen etiket: \(unknownTags.sorted().joined(separator: ", "))") }

        let words = sections.reduce(0) { $0 + wordCount($1.1) }
        if story.readingSeconds > 0, !sections.contains(where: { $0.1.isEmpty }) {
            let wpm = Double(words) / Double(story.readingSeconds) * 60
            if !plausibleWordsPerMinute.contains(wpm) {
                warn("Okuma süresi metinle uyuşmuyor (\(words) kelime, \(story.readingSeconds) sn)")
            }
        }

        // Mini seri bölümü: sıralı ve zamansız olmalı, "Sana göre" yerine girer (bkz. `Series`).
        if let series = story.series {
            if !series.isValid { block("Seri bölümünün serisi ya da sırası eksik") }
            if !entry.isEvergreen { block("Seri bölümü zamansız olmalı") }
            if story.kind != .interest { warn("Seri bölümünün türü \"Sana göre\" olmalı") }
        }

        if let deepDive = story.deepDive {
            if deepDive.sources.isEmpty { block("Derin okumanın kaynağı yok") }
            if deepDive.sections.isEmpty { block("Derin okumanın bölümü yok") }
            findings += checkSources(deepDive.sources, itemID: story.id)
        }
        return findings
    }

    static func check(_ entry: PoolTodayILearned) -> [Finding] {
        var findings: [Finding] = []
        if entry.item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || entry.item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            findings.append(Finding(itemID: entry.id, severity: .blocking, message: "Başlık ya da metin boş"))
        }
        return findings + checkSources([entry.item.source], itemID: entry.id)
    }

    static func check(_ pool: ContentPool) -> [Finding] {
        pool.stories.flatMap(check) + pool.todayILearned.flatMap(check)
    }

    /// Okura seçilebilir mi: onaylı ve engelleyici bir sorunu yok.
    static func isPublishable(_ entry: PoolStory) -> Bool {
        entry.status == .approved && !check(entry).contains { $0.severity == .blocking }
    }

    static func isPublishable(_ entry: PoolTodayILearned) -> Bool {
        entry.status == .approved && !check(entry).contains { $0.severity == .blocking }
    }

    // MARK: - Yardımcılar

    private static func checkSources(_ sources: [Source], itemID: String) -> [Finding] {
        var findings: [Finding] = []
        var seen = Set<String>()
        for source in sources {
            switch source.url.scheme?.lowercased() {
            case "https": break
            case "http": findings.append(Finding(itemID: itemID, severity: .warning, message: "Kaynak https değil: \(source.url)"))
            default: findings.append(Finding(itemID: itemID, severity: .blocking, message: "Kaynak bağlantısı geçersiz: \(source.url)"))
            }
            if source.title.trimmingCharacters(in: .whitespaces).isEmpty {
                findings.append(Finding(itemID: itemID, severity: .warning, message: "Kaynak başlığı boş: \(source.url)"))
            }
            if !seen.insert(source.url.absoluteString.lowercased()).inserted {
                findings.append(Finding(itemID: itemID, severity: .warning, message: "Aynı kaynak iki kez: \(source.url)"))
            }
        }
        return findings
    }

    /// Boşlukla ayrılan kelimeler; Japonca/Çince karakterlerde iki karakter bir kelime sayılır
    /// (bu dillerde kelimeler boşlukla ayrılmaz). Aynı kural scripts/quality.py ve editör panelinde.
    static func wordCount(_ text: String) -> Int {
        let cjk = text.unicodeScalars.filter(isCJK).count
        let rest = String(String.UnicodeScalarView(text.unicodeScalars.map { isCJK($0) ? " " : $0 }))
        return rest.split(whereSeparator: \.isWhitespace).count + cjk / 2
    }

    private static func isCJK(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3040...0x30FF, 0x3400...0x9FFF, 0xF900...0xFAFF: true
        default: false
        }
    }

    /// Cümle sonu: noktalama, boşluk ve büyük harf. "1.5 derece" gibi sayılar cümle saymaz.
    private static func sentenceCount(_ text: String) -> Int {
        let boundaries = text.matches(of: /[.!?…]+\s+\p{Lu}/).count
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : boundaries + 1
    }
}
