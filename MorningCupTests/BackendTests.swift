import Foundation
import Testing
@testable import MorningCup

// MARK: - Sahte sunucu

/// URLSession isteklerini yakalar ve testin verdiği yanıtı döndürür.
/// URLProtocol arka plan iş parçacığında çağrıldığı için ana aktöre bağlı olmamalı.
nonisolated final class StubURLProtocol: URLProtocol {
    struct Response {
        var status = 200
        var body = Data("{}".utf8)
    }

    nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> Response)?
    nonisolated(unsafe) static var requests: [URLRequest] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var recorded = request
        // URLSession gövdeyi akışa çevirir; testte okunabilsin diye geri alınır.
        if recorded.httpBody == nil, let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4_096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                data.append(buffer, count: count)
            }
            stream.close()
            recorded.httpBody = data
        }
        Self.requests.append(recorded)
        do {
            guard let handler = Self.handler else { throw URLError(.badServerResponse) }
            let response = try handler(recorded)
            let http = HTTPURLResponse(url: request.url!, statusCode: response.status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: response.body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    static func reset(_ handler: @escaping @Sendable (URLRequest) throws -> Response) {
        self.handler = handler
        requests = []
    }
}

private let config = BackendConfig(url: URL(string: "https://example.supabase.co")!, publishableKey: "sb_publishable_test")

private func stubbedSession() -> URLSession {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubURLProtocol.self]
    return URLSession(configuration: configuration)
}

nonisolated private func authBody(token: String = "access-1", refresh: String = "refresh-1") -> Data {
    Data(#"{"access_token":"\#(token)","refresh_token":"\#(refresh)","expires_in":3600,"user":{"id":"user-1"}}"#.utf8)
}

private final class TestBundleToken {}

private func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle(for: TestBundleToken.self).url(forResource: name, withExtension: "json"))
    return try Data(contentsOf: url)
}

private func body(of request: URLRequest) throws -> [String: Any] {
    let data = try #require(request.httpBody)
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

// MARK: - Ayar

struct BackendConfigTests {
    @Test func readsThePlistFormatDevelopersFillIn() throws {
        let plist = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>
          <key>url</key><string>http://127.0.0.1:55321</string>
          <key>publishableKey</key><string>sb_publishable_test</string>
        </dict></plist>
        """.utf8)
        let config = try BackendConfig.decode(plist)
        #expect(config.url.absoluteString == "http://127.0.0.1:55321")
        #expect(config.publishableKey == "sb_publishable_test")
    }

    @Test func rejectsAnAddressWithoutScheme() {
        let plist = Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>
          <key>url</key><string>example.supabase.co</string>
          <key>publishableKey</key><string>k</string>
        </dict></plist>
        """.utf8)
        #expect(throws: DecodingError.self) { try BackendConfig.decode(plist) }
    }
}

// MARK: - Sunucu yanıtı sözleşmesi

struct DailyPoolContractTests {
    /// Yerel Supabase'deki `get_daily_pool` yanıtından alınmış örnek; şema değişirse bu test kırılır.
    @Test func serverResponseDecodesIntoContentPool() throws {
        let pool = try BundledContentPoolProvider.decode(fixture("daily_pool_response"))
        #expect(pool.stories.count == 13)
        #expect(pool.stories.allSatisfy { $0.status == .approved })
        #expect(pool.stories.contains { $0.story.deepDive != nil })
        #expect(pool.todayILearned.count == 2)
        #expect(pool.questions.count == 2)
    }

    /// `image_url` isteğe bağlıdır: sunucu döndürdüğünde kapakta görsel, yoksa konunun renk geçişi.
    @Test func storyImageURLIsOptional() throws {
        let pool = try BundledContentPoolProvider.decode(fixture("daily_pool_response"))
        let withImage = try #require(pool.story(id: "bulgaria-euro")?.story)
        #expect(withImage.coverImageURL?.host() == "upload.wikimedia.org")
        #expect(pool.stories.filter { $0.story.coverImageURL != nil }.count == 1)

        // Eski sunucu ve paketteki havuz alanı hiç göndermez.
        let text = try #require(String(data: fixture("daily_pool_response"), encoding: .utf8))
        let legacy = text.split(separator: "\n").filter { !$0.contains("\"imageURL\"") }.joined(separator: "\n")
        let legacyPool = try BundledContentPoolProvider.decode(Data(legacy.utf8))
        #expect(legacyPool.stories.count == pool.stories.count)
        #expect(legacyPool.stories.allSatisfy { $0.story.imageURL == nil })
    }

    @Test func onlyHTTPSImageLinksAreShown() {
        func story(_ url: String?) -> Story {
            Story(id: "x", kind: .curiosity, title: "", whatHappened: "", context: "", whyItMatters: "", keyIdea: "",
                  sources: [], tags: ["space", "science"], readingSeconds: 60, imageName: nil, deepDive: nil, imageURL: url)
        }
        #expect(story("https://example.org/a.jpg").coverImageURL != nil)
        #expect(story(" https://example.org/a.jpg ").coverImageURL != nil)
        #expect(story("http://example.org/a.jpg").coverImageURL == nil)
        #expect(story("not a url").coverImageURL == nil)
        #expect(story("").coverImageURL == nil)
        #expect(story(nil).coverImageURL == nil)
        #expect(story(nil).primaryInterest == .space)
    }

    @Test func serverPoolComposesAFullIssue() throws {
        let pool = try BundledContentPoolProvider.decode(fixture("daily_pool_response"))
        let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))
        guard case .composed(let record) = IssueComposer().compose(from: pool, context: SelectionContext(day: day)) else {
            Testing.Issue.record("Sunucu havuzundan sayı çıkmalı")
            return
        }
        let issue = try #require(IssueComposer().resolve(record, in: pool, day: day))
        #expect(issue.stories.count == 5)
    }
}

// MARK: - İstemci

/// Sahte sunucu tek bir paylaşılan durum kullandığı için bu testler birbirinin ardından çalışır.
@Suite(.serialized) struct StubbedNetworkTests {}

extension StubbedNetworkTests {
@Suite struct SupabaseClientTests {
    @Test func signsInAnonymouslyOnceAndReusesTheSession() async throws {
        StubURLProtocol.reset { request in
            request.url!.path.hasPrefix("/auth/v1/signup") ? .init(body: authBody()) : .init(body: Data("{}".utf8))
        }
        let store = InMemorySessionStore()
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: store)

        _ = try await client.rpc("get_daily_pool", body: ["p_day": "2026-10-13"])
        _ = try await client.rpc("get_daily_pool", body: ["p_day": "2026-10-13"])

        let paths = StubURLProtocol.requests.map(\.url!.path)
        #expect(paths == ["/auth/v1/signup", "/rest/v1/rpc/get_daily_pool", "/rest/v1/rpc/get_daily_pool"])
        #expect(StubURLProtocol.requests.allSatisfy { $0.value(forHTTPHeaderField: "apikey") == "sb_publishable_test" })
        #expect(StubURLProtocol.requests.last?.value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
        #expect(store.load()?.userID == "user-1")
        #expect(try body(of: StubURLProtocol.requests[1])["p_day"] as? String == "2026-10-13")
    }

    @Test func refreshesAnExpiredSession() async throws {
        StubURLProtocol.reset { request in
            request.url!.path == "/auth/v1/token" ? .init(body: authBody(token: "access-2", refresh: "refresh-2")) : .init()
        }
        let expired = AuthSession(accessToken: "old", refreshToken: "refresh-1", expiresAt: .distantPast, userID: "user-1")
        let store = InMemorySessionStore(expired)
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: store)

        _ = try await client.rpc("get_daily_pool", body: ["p_day": "2026-10-13"])

        let refresh = try #require(StubURLProtocol.requests.first)
        #expect(refresh.url!.query == "grant_type=refresh_token")
        #expect(try body(of: refresh)["refresh_token"] as? String == "refresh-1")
        #expect(store.load()?.accessToken == "access-2")
    }

    @Test func startsANewAnonymousSessionWhenRefreshIsRejected() async throws {
        StubURLProtocol.reset { request in
            switch request.url!.path {
            case "/auth/v1/token": .init(status: 400, body: Data(#"{"error":"invalid_grant"}"#.utf8))
            case "/auth/v1/signup": .init(body: authBody(token: "fresh"))
            default: .init()
            }
        }
        let expired = AuthSession(accessToken: "old", refreshToken: "revoked", expiresAt: .distantPast, userID: "user-0")
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: InMemorySessionStore(expired))

        _ = try await client.rpc("get_daily_pool", body: ["p_day": "2026-10-13"])

        #expect(StubURLProtocol.requests.map(\.url!.path) == ["/auth/v1/token", "/auth/v1/signup", "/rest/v1/rpc/get_daily_pool"])
    }

    @Test func retriesOnceWhenTheServerRejectsTheToken() async throws {
        StubURLProtocol.reset { request in
            switch (request.url!.path, request.value(forHTTPHeaderField: "Authorization")) {
            case ("/rest/v1/rpc/get_daily_pool", "Bearer stale"): .init(status: 401)
            case ("/auth/v1/token", _): .init(body: authBody(token: "renewed"))
            default: .init()
            }
        }
        let stale = AuthSession(accessToken: "stale", refreshToken: "refresh-1", expiresAt: .distantFuture, userID: "user-1")
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: InMemorySessionStore(stale))

        _ = try await client.rpc("get_daily_pool", body: ["p_day": "2026-10-13"])

        #expect(StubURLProtocol.requests.last?.value(forHTTPHeaderField: "Authorization") == "Bearer renewed")
    }

    @Test func reportsOfflineWhenThereIsNoConnection() async {
        StubURLProtocol.reset { _ in throw URLError(.notConnectedToInternet) }
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "u")
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: InMemorySessionStore(session))

        await #expect(throws: BackendError.offline) {
            _ = try await client.rpc("get_daily_pool", body: ["p_day": "2026-10-13"])
        }
    }
}

}

// MARK: - Havuz sağlayıcı

extension StubbedNetworkTests {
@Suite struct RemoteContentPoolProviderTests {
    private func makeProvider(cache: URL? = nil) -> RemoteContentPoolProvider {
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "u")
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: InMemorySessionStore(session))
        let cache = cache ?? URL.temporaryDirectory.appending(path: "pool-cache-\(UUID().uuidString)", directoryHint: .isDirectory)
        return RemoteContentPoolProvider(client: client, cacheDirectory: cache)
    }

    @Test func asksForThePoolInItsLanguage() async throws {
        let response = try fixture("daily_pool_response")
        StubURLProtocol.reset { _ in .init(body: response) }
        _ = try await makeProvider().pool(for: IssueDay(.now), language: "de")
        let request = try #require(StubURLProtocol.requests.last)
        #expect(try body(of: request)["p_language"] as? String == "de")
    }

    @Test func offlineCacheIsKeptPerLanguage() async throws {
        let response = try fixture("daily_pool_response")
        let cache = URL.temporaryDirectory.appending(path: "pool-cache-\(UUID().uuidString)", directoryHint: .isDirectory)
        let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

        StubURLProtocol.reset { _ in .init(body: response) }
        _ = try await makeProvider(cache: cache).pool(for: day, language: "tr")

        StubURLProtocol.reset { _ in throw URLError(.notConnectedToInternet) }
        await #expect(throws: BackendError.offline) {
            _ = try await makeProvider(cache: cache).pool(for: day, language: "en")
        }
    }

    @Test func usesTheSameDaysCachedPoolWhenOffline() async throws {
        let response = try fixture("daily_pool_response")
        let provider = makeProvider()
        let day = IssueDay(Date(timeIntervalSince1970: 1_790_000_000))

        StubURLProtocol.reset { _ in .init(body: response) }
        let online = try await provider.pool(for: day, language: "tr")

        StubURLProtocol.reset { _ in throw URLError(.notConnectedToInternet) }
        let offline = try await provider.pool(for: day, language: "tr")

        #expect(offline.stories.map(\.id) == online.stories.map(\.id))
    }

    @Test func fallsBackToTheTurkishOnlyFunctionOnAnOlderServer() async throws {
        let response = try fixture("daily_pool_response")
        let missing = Data(#"{"code":"PGRST202","message":"Could not find the function public.get_daily_pool(p_day, p_language)"}"#.utf8)
        StubURLProtocol.reset { request in
            let params = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
            return params["p_language"] == nil ? .init(body: response) : .init(status: 404, body: missing)
        }
        let pool = try await makeProvider().pool(for: IssueDay(.now), language: "tr")
        #expect(!pool.stories.isEmpty)
        let last = try #require(StubURLProtocol.requests.last)
        #expect(try body(of: last)["p_language"] == nil)
    }

    @Test func neverFillsAnotherLanguageFromTheOlderServer() async {
        let missing = Data(#"{"code":"PGRST202","message":"Could not find the function"}"#.utf8)
        StubURLProtocol.reset { _ in .init(status: 404, body: missing) }
        await #expect(throws: BackendError.self) {
            _ = try await makeProvider().pool(for: IssueDay(.now), language: "en")
        }
        #expect(StubURLProtocol.requests.count == 1)
    }

    @Test func failsClearlyWhenOfflineWithoutACachedPool() async {
        StubURLProtocol.reset { _ in throw URLError(.notConnectedToInternet) }
        await #expect(throws: BackendError.offline) {
            _ = try await makeProvider().pool(for: IssueDay(.now), language: "tr")
        }
    }
}

}

// MARK: - Olay gönderimi

extension StubbedNetworkTests {
@Suite struct SyncingEventTrackerTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private final class FakeUploader: EventUploading {
        var batches: [[AppEvent]] = []
        var failing = false
        func upload(_ events: [AppEvent]) async throws {
            if failing { throw BackendError.offline }
            batches.append(events)
        }
    }

    @Test func flushUploadsAndClearsPendingEvents() async {
        let uploader = FakeUploader()
        let tracker = SyncingEventTracker(local: LocalEventLog(defaults: makeDefaults()), uploader: uploader, defaults: makeDefaults())
        tracker.track(.issueStarted, issueID: "i1")
        tracker.track(.issueCompleted, issueID: "i1")

        await tracker.flush()

        #expect(uploader.batches.flatMap { $0 }.map(\.name) == [.issueStarted, .issueCompleted])
        #expect(tracker.pendingEvents.isEmpty)
        #expect(tracker.local.events.count == 2)
    }

    @Test func failedUploadKeepsEventsForLater() async {
        let uploader = FakeUploader()
        uploader.failing = true
        let defaults = makeDefaults()
        let tracker = SyncingEventTracker(local: LocalEventLog(defaults: makeDefaults()), uploader: uploader, defaults: defaults)
        tracker.track(.issueStarted, issueID: "i1")

        await tracker.flush()
        #expect(tracker.pendingEvents.count == 1)

        // Uygulama yeniden açılıp bağlantı geldiğinde aynı olay gönderilir.
        uploader.failing = false
        let reopened = SyncingEventTracker(local: LocalEventLog(defaults: makeDefaults()), uploader: uploader, defaults: defaults)
        await reopened.flush()
        #expect(reopened.pendingEvents.isEmpty)
        #expect(uploader.batches.count == 1)
    }

    @Test func largeBacklogIsSentInBatches() async {
        let uploader = FakeUploader()
        let tracker = SyncingEventTracker(local: LocalEventLog(defaults: makeDefaults()), uploader: uploader, defaults: makeDefaults())
        for index in 0..<(SyncingEventTracker.batchSize + 10) {
            tracker.track(.pageViewed, value: String(index))
        }
        await tracker.flush()
        #expect(uploader.batches.map(\.count) == [SyncingEventTracker.batchSize, 10])
    }

    @Test func uploadPayloadMatchesTheServerFunction() async throws {
        StubURLProtocol.reset { _ in .init(body: Data("1".utf8)) }
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "u")
        let client = SupabaseClient(config: config, urlSession: stubbedSession(), sessionStore: InMemorySessionStore(session))
        let event = AppEvent(name: .learnedAnswered, issueID: "issue-2026-10-13", storyID: nil, value: "true", at: Date(timeIntervalSince1970: 0))

        try await client.upload([event])

        let request = try #require(StubURLProtocol.requests.last)
        #expect(request.url!.path == "/rest/v1/rpc/record_events")
        let sent = try #require((try body(of: request))["p_events"] as? [[String: Any]]).first
        #expect(sent?["client_event_id"] as? String == event.id.uuidString)
        #expect(sent?["name"] as? String == "learned_answered")
        #expect(sent?["issue_id"] as? String == "issue-2026-10-13")
        #expect(sent?["value"] as? String == "true")
        #expect(sent?["occurred_at"] as? String == "1970-01-01T00:00:00Z")
    }
}
}
