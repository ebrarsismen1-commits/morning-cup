import Foundation

/// Günün ortak içerik havuzunu sağlar.
protocol ContentPoolProvider {
    /// Verilen günün havuzu, istenen dilde (`AppLocale.contentLanguages`'tan biri).
    func pool(for day: IssueDay, language: String) async throws -> ContentPool
}

enum ContentPoolError: LocalizedError {
    case missingResource(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name): String(localized: "\(name) bulunamadı.")
        }
    }
}

/// Paketteki örnek havuz; sunucu ayarı (`Backend.plist`) yokken ve testlerde kullanılır.
/// Zamansız olmayan içerikler örnek olduğu için her gün "günün içeriği" sayılır.
struct BundledContentPoolProvider: ContentPoolProvider {
    var resourceName = "ContentPool"
    var bundle = Bundle.main

    /// Örnek havuz yalnızca Türkçedir; dil yok sayılır.
    func pool(for day: IssueDay, language: String) async throws -> ContentPool {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json") else {
            throw ContentPoolError.missingResource("\(resourceName).json")
        }
        return try Self.decode(Data(contentsOf: url))
    }

    static func decode(_ data: Data) throws -> ContentPool {
        try JSONDecoder().decode(ContentPool.self, from: data)
    }
}

/// Supabase'deki `get_daily_pool` fonksiyonundan günün havuzunu alır. Her günün havuzu cihazda
/// saklanır; bağlantı yokken aynı günün havuzu buradan açılır, böylece başlanan sayı okunmaya devam eder.
struct RemoteContentPoolProvider: ContentPoolProvider {
    let client: SupabaseClient
    var cacheDirectory: URL = URL.cachesDirectory.appending(path: "ContentPool", directoryHint: .isDirectory)
    private struct Params: Encodable {
        let p_day: String
        let p_language: String
    }

    /// Dil migration'ı (`20261123120000_content_language`) uygulanmamış sunucudaki eski imza.
    private struct LegacyParams: Encodable {
        let p_day: String
    }

    func pool(for day: IssueDay, language: String) async throws -> ContentPool {
        do {
            let data = try await fetch(day: day, language: language)
            let pool = try BundledContentPoolProvider.decode(data)
            store(data, for: day, language: language)
            return pool
        } catch let error as BackendError {
            if let cached = cachedPool(for: day, language: language) { return cached }
            throw error
        }
    }

    /// Sunucu dilli `get_daily_pool(p_day, p_language)` fonksiyonunu henüz tanımıyorsa (PostgREST
    /// `PGRST202`) Türkçe havuz eski `get_daily_pool(p_day)` ile alınır. Eski sunucuda bütün içerik
    /// Türkçedir; başka bir dil hiçbir zaman eski fonksiyondan doldurulmaz. Böylece bu sürüm,
    /// migration canlıya alınmadan da Türkçe okuru karşılar.
    private func fetch(day: IssueDay, language: String) async throws -> Data {
        do {
            return try await client.rpc("get_daily_pool", body: Params(p_day: day.key, p_language: language))
        } catch let error as BackendError {
            guard language == AppLocale.sourceLanguage, Self.isMissingFunction(error) else { throw error }
            return try await client.rpc("get_daily_pool", body: LegacyParams(p_day: day.key))
        }
    }

    static func isMissingFunction(_ error: BackendError) -> Bool {
        guard case .http(let status, let message) = error else { return false }
        return status == 404 && message.contains("PGRST202")
    }

    /// Her dilin önbelleği ayrıdır.
    func cachedPool(for day: IssueDay, language: String) -> ContentPool? {
        guard let data = try? Data(contentsOf: cacheFile(for: day, language: language)) else { return nil }
        return try? BundledContentPoolProvider.decode(data)
    }

    private func store(_ data: Data, for day: IssueDay, language: String) {
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try? data.write(to: cacheFile(for: day, language: language), options: .atomic)
        pruneCache(keeping: day)
    }

    /// Yalnızca son birkaç günün havuzu tutulur.
    private func pruneCache(keeping day: IssueDay) {
        let files = (try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in files.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(3) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func cacheFile(for day: IssueDay, language: String) -> URL {
        cacheDirectory.appending(path: "pool-\(language)-\(day.key).json")
    }
}
