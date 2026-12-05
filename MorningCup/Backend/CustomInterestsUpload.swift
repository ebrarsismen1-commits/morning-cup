import Foundation

/// Premium okurun "Diğer" ile yazdığı ilgi alanlarını sunucuya yazar (`public.set_custom_interests`).
/// Okurun önceki listesinin yerini alır; boş liste hepsini kaldırır.
protocol CustomInterestsUploading {
    func setCustomInterests(_ labels: [String], language: String) async throws
}

extension SupabaseClient: CustomInterestsUploading {
    private struct Params: Encodable {
        let p_labels: [String]
        let p_language: String
    }

    func setCustomInterests(_ labels: [String], language: String) async throws {
        _ = try await rpc("set_custom_interests", body: Params(p_labels: labels, p_language: language))
    }
}
