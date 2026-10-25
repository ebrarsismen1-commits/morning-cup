import Foundation

/// Hesap işlemleri: Apple ile giriş, çıkış, hesap silme ve okur durumunun sunucudaki kopyası.
/// Testlerde sahte bir uygulamayla değiştirilir.
protocol AccountBackend: AnyObject {
    var currentSession: AuthSession? { get }
    @discardableResult
    func signInWithApple(idToken: String, nonce: String) async throws -> AuthSession
    func signOut() async
    /// Apple ile giriş yapılmış hesapta Apple belirtecini iptal edip hesabı siler.
    func deleteAccount(appleAuthorizationCode: String?) async throws
    /// Hesabın saklı durumu; daha önce hiç eşitlenmediyse `nil`.
    func fetchReaderState() async throws -> ReaderStateDocument?
    func saveReaderState(_ document: ReaderStateDocument) async throws
}

extension SupabaseClient: AccountBackend {
    private struct Row: Codable {
        var user_id: String?
        var state: ReaderStateDocument
        var updated_at: Date?
    }

    func fetchReaderState() async throws -> ReaderStateDocument? {
        let data = try await rest("GET", table: "reader_state", query: [URLQueryItem(name: "select", value: "state")])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([Row].self, from: data).first?.state
    }

    /// Satırı yoksa oluşturur, varsa üzerine yazar (PostgREST upsert).
    func saveReaderState(_ document: ReaderStateDocument) async throws {
        let session = try await validSession()
        let body = try JSONEncoder.supabase.encode(Row(user_id: session.userID, state: document, updated_at: Date()))
        _ = try await rest("POST", table: "reader_state", body: body, prefer: "resolution=merge-duplicates,return=minimal")
    }
}
