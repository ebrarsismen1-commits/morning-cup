import Foundation

/// Günün ortak içerik havuzunu sağlar.
protocol ContentPoolProvider {
    /// Havuzdaki içeriğin dili (`AppLocale.contentLanguages`'tan biri).
    var language: String { get }
    func pool(for day: IssueDay) async throws -> ContentPool
}

extension ContentPoolProvider {
    /// Varsayılan: uygulamayla gelen örnek havuz ve test havuzları Türkçedir.
    var language: String { AppLocale.sourceLanguage }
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

    func pool(for day: IssueDay) async throws -> ContentPool {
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
    /// İstenen içeriğin dili; her dilin havuzu (ve önbelleği) ayrıdır.
    var language: String = AppLocale.contentLanguage

    private struct Params: Encodable {
        let p_day: String
        let p_language: String
    }

    func pool(for day: IssueDay) async throws -> ContentPool {
        do {
            let data = try await client.rpc("get_daily_pool", body: Params(p_day: day.key, p_language: language))
            let pool = try BundledContentPoolProvider.decode(data)
            store(data, for: day)
            return pool
        } catch let error as BackendError {
            if let cached = cachedPool(for: day) { return cached }
            throw error
        }
    }

    func cachedPool(for day: IssueDay) -> ContentPool? {
        guard let data = try? Data(contentsOf: cacheFile(for: day)) else { return nil }
        return try? BundledContentPoolProvider.decode(data)
    }

    private func store(_ data: Data, for day: IssueDay) {
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try? data.write(to: cacheFile(for: day), options: .atomic)
        pruneCache(keeping: day)
    }

    /// Yalnızca son birkaç günün havuzu tutulur.
    private func pruneCache(keeping day: IssueDay) {
        let files = (try? FileManager.default.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in files.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(3) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private func cacheFile(for day: IssueDay) -> URL {
        cacheDirectory.appending(path: "pool-\(language)-\(day.key).json")
    }
}
