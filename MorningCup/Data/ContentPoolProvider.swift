import Foundation

/// Günün ortak içerik havuzunu sağlar. Sunucu bağlantısı geldiğinde aynı arayüzle değiştirilir.
protocol ContentPoolProvider {
    func pool(for day: IssueDay) throws -> ContentPool
}

enum ContentPoolError: LocalizedError {
    case missingResource(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name): "\(name) bulunamadı."
        }
    }
}

/// Paketteki örnek havuz. Zamansız olmayan içerikler örnek olduğu için her gün "günün içeriği" sayılır;
/// gerçek havuzda bunlar yayın gününe göre sunucudan gelir.
struct BundledContentPoolProvider: ContentPoolProvider {
    var resourceName = "ContentPool"
    var bundle = Bundle.main

    func pool(for day: IssueDay) throws -> ContentPool {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json") else {
            throw ContentPoolError.missingResource("\(resourceName).json")
        }
        return try Self.decode(Data(contentsOf: url))
    }

    static func decode(_ data: Data) throws -> ContentPool {
        try JSONDecoder().decode(ContentPool.self, from: data)
    }
}
