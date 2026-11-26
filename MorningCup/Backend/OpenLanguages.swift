import Foundation

/// Okurlara açık içerik dillerinin kaynağı (`public.get_open_languages`).
protocol OpenLanguagesSource {
    func openLanguages() async throws -> [String]
}

extension SupabaseClient: OpenLanguagesSource {
    func openLanguages() async throws -> [String] {
        let data = try await rpc("get_open_languages", body: [String: String]())
        return try JSONDecoder().decode([String].self, from: data)
    }
}
