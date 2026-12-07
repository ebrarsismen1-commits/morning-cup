import Foundation

/// Keşfet ekranının içeriği: günün havuzundaki yayımlanabilir yazılar, konulara göre.
/// Sayıya seçilenle aynı kural geçerlidir: yalnızca onaylı ve kalite kurallarını geçen içerik gösterilir.
struct ExploreCatalog: Equatable {
    /// Okuma dili damgalanmış yazılar, havuzdaki sırayla.
    let stories: [Story]

    static let empty = ExploreCatalog(stories: [])

    init(stories: [Story]) {
        self.stories = stories
    }

    init(pool: ContentPool, language: String) {
        // Seri bölümleri konu listelerinde değil, kendi serilerinde sırayla okunur.
        stories = pool.stories.filter { ContentQuality.isPublishable($0) && !$0.story.isSeriesEpisode }.map { entry in
            var story = entry.story
            story.language = language
            return story
        }
    }

    var isEmpty: Bool { stories.isEmpty }

    /// Konunun yazıları: önce asıl konusu bu olanlar, sonra konuya değinenler.
    func stories(for interest: Interest) -> [Story] {
        let tagged = stories.filter { $0.tags.contains(interest.rawValue) }
        return tagged.filter { $0.primaryInterest == interest } + tagged.filter { $0.primaryInterest != interest }
    }

    struct Topic: Equatable, Identifiable {
        let interest: Interest
        let count: Int
        var id: Interest { interest }
    }

    struct Family: Equatable, Identifiable {
        let family: InterestFamily
        let topics: [Topic]
        var id: InterestFamily { family }
    }

    /// Yazısı olan konular, aileleriyle; boş konular ve boş aileler gösterilmez.
    var families: [Family] {
        var result: [Family] = []
        for family in InterestFamily.allCases {
            var topics: [Topic] = []
            for interest in family.interests {
                let count = stories.filter { $0.tags.contains(interest.rawValue) }.count
                if count > 0 { topics.append(Topic(interest: interest, count: count)) }
            }
            if !topics.isEmpty { result.append(Family(family: family, topics: topics)) }
        }
        return result
    }
}
