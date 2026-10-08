import Foundation

/// Günün sayısını sağlar. Faz 1'de elle hazırlanmış örnek sayı paketten okunur;
/// Faz 2'de ortak havuzdan seçim yapan bir sağlayıcı bunun yerini alır.
protocol IssueProvider {
    func todaysIssue(for interests: Set<Interest>) throws -> Issue
}

enum IssueProviderError: LocalizedError {
    case missingResource(String)

    var errorDescription: String? {
        switch self {
        case .missingResource(let name): "\(name) bulunamadı."
        }
    }
}

struct BundledIssueProvider: IssueProvider {
    var resourceName = "SampleIssue"
    var bundle = Bundle.main

    func todaysIssue(for interests: Set<Interest>) throws -> Issue {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json") else {
            throw IssueProviderError.missingResource("\(resourceName).json")
        }
        return try Self.decode(Data(contentsOf: url))
    }

    static func decode(_ data: Data) throws -> Issue {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(Issue.self, from: data)
    }
}
