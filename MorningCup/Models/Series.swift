import Foundation

/// Bir yazının ait olduğu mini seri ve bölüm sırası (`stories.series_id`, `series_position`).
/// Eksik ya da bozuk alan havuzun çözülmesini engellemez; `isValid` ile denetlenir.
struct StorySeriesRef: Codable, Hashable {
    var id: String
    var position: Int

    init(id: String, position: Int) {
        self.id = id
        self.position = position
    }

    init(from decoder: Decoder) throws {
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        id = (try? container?.decode(String.self, forKey: .id)) ?? ""
        position = (try? container?.decode(Int.self, forKey: .position)) ?? 0
    }

    var isValid: Bool { !id.isEmpty && position >= 1 }
}

/// Mini seri: bir konuyu birkaç sabaha yayan sıralı yazılar (ör. "5 günde enflasyon").
/// Okur seriye kendisi başlar; serisi süren okurun "Sana göre" yazısının yerine sıradaki bölüm gelir.
/// İlk bölüm herkese açıktır, devamı Premium'dur.
struct Series: Codable, Hashable, Identifiable {
    var id: String
    var title: String
    var summary: String
    var tags: [String]

    init(id: String, title: String, summary: String, tags: [String]) {
        self.id = id
        self.title = title
        self.summary = summary
        self.tags = tags
    }

    init(from decoder: Decoder) throws {
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        id = (try? container?.decode(String.self, forKey: .id)) ?? ""
        title = (try? container?.decode(String.self, forKey: .title)) ?? ""
        summary = (try? container?.decode(String.self, forKey: .summary)) ?? ""
        tags = (try? container?.decode([String].self, forKey: .tags)) ?? []
    }

    /// Ücretsiz okurun okuyabildiği bölüm sayısı.
    static let freeEpisodes = 1
}

/// Okura sunulabilen bir seri ve bölümleri (1'den başlayıp boşluksuz, sırayla).
struct SeriesOverview: Hashable, Identifiable {
    let series: Series
    let episodes: [Story]

    var id: String { series.id }
    var episodeCount: Int { episodes.count }

    /// Verilen sıradaki bölüm (1'den başlar).
    func episode(at position: Int) -> Story? {
        episodes.indices.contains(position - 1) ? episodes[position - 1] : nil
    }
}

extension ContentPool {
    /// Okura sunulabilen seriler: başlığı dolu ve en az iki bölümü 1'den başlayarak boşluksuz
    /// okunabilen. Arada bölümü eksik ya da geri çekilmiş seri, eksik kısım tamamlanana kadar kısalır.
    var availableSeries: [SeriesOverview] {
        (series ?? []).compactMap(overview(for:)).sorted { $0.series.title < $1.series.title }
    }

    func seriesOverview(id: String) -> SeriesOverview? {
        (series ?? []).first { $0.id == id }.flatMap(overview(for:))
    }

    private func overview(for series: Series) -> SeriesOverview? {
        guard !series.id.isEmpty, !series.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var byPosition: [Int: Story] = [:]
        for entry in stories where entry.story.series?.id == series.id && ContentQuality.isPublishable(entry) {
            if let position = entry.story.series?.position, byPosition[position] == nil {
                byPosition[position] = entry.story
            }
        }
        var episodes: [Story] = []
        while let next = byPosition[episodes.count + 1] { episodes.append(next) }
        return episodes.count >= 2 ? SeriesOverview(series: series, episodes: episodes) : nil
    }
}

/// Sayı hazırlanırken okurun süren serisi: hangi bölümün "Sana göre" yerine gireceğini belirler.
struct SeriesPlan: Equatable {
    var seriesID: String
    var nextPosition: Int
    var isPremium: Bool

    /// Bugün sayıya girecek bölüm. Ücretsiz okurda ilk bölümden sonrası girmez (Premium);
    /// seri bu dilde yoksa ya da bölüm henüz yayımlanmadıysa `nil`.
    func episodeID(in pool: ContentPool) -> String? {
        guard isPremium || nextPosition <= Series.freeEpisodes else { return nil }
        return pool.seriesOverview(id: seriesID)?.episode(at: nextPosition)?.id
    }
}

extension SeriesOverview {
    /// Bölümlere okuma dilini ve seri adını işler; seri sayfasından açılan bölüm başlığında seri adı görünür.
    func stamped(language: String) -> SeriesOverview {
        SeriesOverview(series: series, episodes: episodes.map { episode in
            var story = episode
            story.language = language
            story.seriesTitle = series.title
            return story
        })
    }
}
