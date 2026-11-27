import Foundation
import OSLog
import Security

let backendLog = Logger(subsystem: "com.ebrarsismen.MorningCup", category: "backend")

/// Supabase proje adresi ve herkese açık (publishable) anahtar. `Backend.plist` yoksa uygulama
/// paketteki örnek havuzla ve yalnızca cihazdaki ölçüm kaydıyla çalışır.
struct BackendConfig: Decodable, Equatable {
    let url: URL
    let publishableKey: String

    init(url: URL, publishableKey: String) {
        self.url = url
        self.publishableKey = publishableKey
    }

    private enum CodingKeys: String, CodingKey {
        case url
        case publishableKey
    }

    /// Plist'te adres düz metindir; `URL`'nin kendi çözücüsü plist'te sözlük beklediği için metinden çevrilir.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let text = try container.decode(String.self, forKey: .url)
        guard let url = URL(string: text), url.scheme != nil else {
            throw DecodingError.dataCorruptedError(forKey: .url, in: container, debugDescription: "Geçersiz adres: \(text)")
        }
        self.url = url
        publishableKey = try container.decode(String.self, forKey: .publishableKey)
    }

    static func load(from bundle: Bundle = .main) -> BackendConfig? {
        guard let fileURL = bundle.url(forResource: "Backend", withExtension: "plist") else { return nil }
        do {
            return try decode(Data(contentsOf: fileURL))
        } catch {
            // Dosya var ama okunamıyorsa sessizce örnek havuza düşmek yanlış ayarı gizler.
            assertionFailure("Backend.plist okunamadı: \(error)")
            return nil
        }
    }

    static func decode(_ data: Data) throws -> BackendConfig {
        try PropertyListDecoder().decode(BackendConfig.self, from: data)
    }
}

enum BackendError: LocalizedError, Equatable {
    case offline
    case http(status: Int, message: String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .offline: String(localized: "İnternet bağlantısı yok. Bağlandığında sayın burada olacak.")
        case .http(let status, _): String(localized: "Sunucuya ulaşılamadı (\(status)). Birazdan tekrar dene.")
        case .invalidResponse: String(localized: "Sunucudan beklenmeyen bir yanıt geldi.")
        }
    }
}

// MARK: - Oturum

/// Supabase oturumu. Okur hesap açmadan anonim bir kullanıcıyla tanınır; Apple ile giriş yapınca
/// oturum o hesaba geçer.
struct AuthSession: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    let expiresAt: Date
    let userID: String
    /// Eski sürümlerin sakladığı oturumlarda yoktur; onlar anonimdir.
    var anonymous: Bool? = nil

    var isAnonymous: Bool { anonymous ?? true }
}

protocol SessionStore: AnyObject {
    func load() -> AuthSession?
    func save(_ session: AuthSession?)
}

/// Oturumu Keychain'de saklar; uygulama silinip yüklenmedikçe aynı anonim kullanıcı korunur.
final class KeychainSessionStore: SessionStore {
    private let service = "com.ebrarsismen.MorningCup.session"
    private let account = "supabase"

    func load() -> AuthSession? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    func save(_ session: AuthSession?) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status != errSecSuccess {
            backendLog.error("Oturum Keychain'e yazılamadı: \(status)")
        }
    }
}

final class InMemorySessionStore: SessionStore {
    private var session: AuthSession?
    init(_ session: AuthSession? = nil) { self.session = session }
    func load() -> AuthSession? { session }
    func save(_ session: AuthSession?) { self.session = session }
}

// MARK: - İstemci

/// Morning Cup'ın ihtiyaç duyduğu kadar Supabase: anonim giriş, Apple ile giriş, oturum yenileme,
/// RPC ve okur durumu için REST çağrıları.
final class SupabaseClient {
    let config: BackendConfig
    private let urlSession: URLSession
    private let sessionStore: SessionStore
    private let now: () -> Date
    /// Aynı anda gelen istekler tek bir giriş/yenileme isteğini paylaşır.
    private var pendingSession: Task<AuthSession, Error>?

    init(
        config: BackendConfig,
        urlSession: URLSession = .shared,
        sessionStore: SessionStore = KeychainSessionStore(),
        now: @escaping () -> Date = Date.init
    ) {
        self.config = config
        self.urlSession = urlSession
        self.sessionStore = sessionStore
        self.now = now
    }

    /// Bir RPC fonksiyonunu çağırır ve ham yanıtı döndürür.
    func rpc(_ function: String, body: some Encodable) async throws -> Data {
        var request = URLRequest(url: config.url.appending(path: "rest/v1/rpc/\(function)"))
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder.supabase.encode(body)
        return try await sendAuthorized(request)
    }

    /// Bir tabloya REST isteği (PostgREST). Satır düzeyi güvenlik okura yalnızca kendi satırlarını açar.
    func rest(_ method: String, table: String, query: [URLQueryItem] = [], body: Data? = nil, prefer: String? = nil) async throws -> Data {
        var url = config.url.appending(path: "rest/v1/\(table)")
        if !query.isEmpty { url.append(queryItems: query) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        return try await sendAuthorized(request)
    }

    /// Saklı oturum; ağa çıkmaz.
    var currentSession: AuthSession? { sessionStore.load() }

    /// Apple'ın verdiği kimlik belirteciyle oturum açar; önceki (anonim) oturumun yerini alır.
    /// `nonce`, Apple'a özeti gönderilen ham değerdir.
    @discardableResult
    func signInWithApple(idToken: String, nonce: String) async throws -> AuthSession {
        let session = try await authenticate(
            path: "auth/v1/token",
            query: [URLQueryItem(name: "grant_type", value: "id_token")],
            body: ["provider": "apple", "id_token": idToken, "nonce": nonce]
        )
        sessionStore.save(session)
        return session
    }

    /// Sunucudaki oturumu kapatır ve cihazdakini siler; sonraki istek yeni bir anonim oturum açar.
    func signOut() async {
        if let session = sessionStore.load() {
            var request = URLRequest(url: config.url.appending(path: "auth/v1/logout"))
            request.httpMethod = "POST"
            request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
            // Sunucuya ulaşılamasa da cihazdaki oturum silinir.
            _ = try? await send(request)
        }
        sessionStore.save(nil)
    }

    /// Hesabı ve ona bağlı tüm sunucu verisini siler, sonra cihazdaki oturumu kapatır.
    /// Apple ile giriş yapılmışsa `delete-account` fonksiyonu önce Apple belirtecini iptal eder
    /// (App Store kuralı 5.1.1(v)); bunun için silmeden hemen önce alınan tek kullanımlık kod gerekir.
    func deleteAccount(appleAuthorizationCode: String?) async throws {
        var body: [String: String] = [:]
        if let appleAuthorizationCode { body["authorizationCode"] = appleAuthorizationCode }
        _ = try await function("delete-account", body: body)
        sessionStore.save(nil)
    }

    /// Bir Edge Function'ı çağırır.
    func function(_ name: String, body: some Encodable) async throws -> Data {
        var request = URLRequest(url: config.url.appending(path: "functions/v1/\(name)"))
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder.supabase.encode(body)
        return try await sendAuthorized(request)
    }

    private func sendAuthorized(_ request: URLRequest) async throws -> Data {
        var request = request
        let session = try await validSession()
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        do {
            return try await send(request)
        } catch BackendError.http(status: 401, _) {
            // Sunucu oturumu kabul etmediyse bir kez yenileyip tekrar dener.
            let renewed = try await renewSession(after: session)
            request.setValue("Bearer \(renewed.accessToken)", forHTTPHeaderField: "Authorization")
            return try await send(request)
        }
    }

    func validSession() async throws -> AuthSession {
        if let session = sessionStore.load(), session.expiresAt > now().addingTimeInterval(60) {
            return session
        }
        return try await renewSession(after: sessionStore.load())
    }

    private func renewSession(after current: AuthSession?) async throws -> AuthSession {
        if let pendingSession { return try await pendingSession.value }
        let task = Task { () throws -> AuthSession in
            if let current {
                do {
                    return try await self.authenticate(path: "auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")], body: ["refresh_token": current.refreshToken])
                } catch BackendError.http(status: let status, _) where (400..<500).contains(status) {
                    // Yenileme anahtarı geçersizse yeni bir anonim oturum açılır.
                }
            }
            return try await self.authenticate(path: "auth/v1/signup", query: [], body: [String: String]())
        }
        pendingSession = task
        defer { pendingSession = nil }
        let session = try await task.value
        sessionStore.save(session)
        return session
    }

    private struct AuthResponse: Decodable {
        struct User: Decodable {
            let id: String
            let is_anonymous: Bool?
        }
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        let user: User
    }

    private func authenticate(path: String, query: [URLQueryItem], body: [String: String]) async throws -> AuthSession {
        var url = config.url.appending(path: path)
        if !query.isEmpty { url.append(queryItems: query) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body)
        let data = try await send(request)
        guard let response = try? JSONDecoder().decode(AuthResponse.self, from: data) else {
            throw BackendError.invalidResponse
        }
        return AuthSession(
            accessToken: response.access_token,
            refreshToken: response.refresh_token,
            expiresAt: now().addingTimeInterval(response.expires_in),
            userID: response.user.id,
            anonymous: response.user.is_anonymous ?? (path == "auth/v1/signup")
        )
    }

    private func send(_ request: URLRequest) async throws -> Data {
        var request = request
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 15

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let error as URLError {
            throw [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost, .cannotFindHost, .dataNotAllowed]
                .contains(error.code) ? BackendError.offline : BackendError.http(status: 0, message: error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw BackendError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw BackendError.http(status: http.statusCode, message: String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }
}

extension JSONEncoder {
    /// Postgres'in anladığı ISO 8601 tarihleri.
    static var supabase: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
