import Foundation
import Testing
@testable import MorningCup

private func makeDefaults() -> UserDefaults {
    let suite = "test.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

private func story(_ id: String, tags: [String] = ["science"]) -> Story {
    Story(
        id: id, kind: .interest, title: id, whatHappened: "Ne oldu.", context: "Bağlam.", whyItMatters: "Neden önemli.", keyIdea: "Fikir.",
        sources: [Source(title: "Kaynak", url: URL(string: "https://example.org")!)],
        tags: tags, readingSeconds: 90, imageName: nil, deepDive: nil
    )
}

private let t1 = Date(timeIntervalSince1970: 1_790_000_000)
private let t2 = t1.addingTimeInterval(3_600)

// MARK: - Birleştirme kuralları

struct ReaderStateMergeTests {
    private func preferences(_ interests: [String], at date: Date) -> ReaderStateDocument.Preferences {
        .init(interests: interests, motivation: nil, newsAppetite: "essentials", surprise: "balanced", hasCompletedOnboarding: true, updatedAt: date)
    }

    @Test func newerPreferencesWin() {
        var phone = ReaderStateDocument()
        phone.preferences = preferences(["space"], at: t2)
        var account = ReaderStateDocument()
        account.preferences = preferences(["economy"], at: t1)

        #expect(phone.merged(with: account).preferences?.interests == ["space"])
        #expect(account.merged(with: phone).preferences?.interests == ["space"])
    }

    @Test func aNewerRemovalIsKept() {
        var phone = ReaderStateDocument()
        phone.saved = .init(value: [], updatedAt: t2)
        var account = ReaderStateDocument()
        account.saved = .init(value: [SavedItem(kind: .story, story: story("a"), savedAt: t1)], updatedAt: t1)

        #expect(phone.merged(with: account).saved?.value.isEmpty == true)
    }

    @Test func freeCreditsAreNeverGivenBack() {
        var phone = ReaderStateDocument()
        phone.unlocks = ["issue-1": .init(weekKey: "2026-10-19", usedFreeCredit: false)]
        var account = ReaderStateDocument()
        account.unlocks = [
            "issue-1": .init(weekKey: "2026-10-19", usedFreeCredit: true),
            "issue-2": .init(weekKey: "2026-10-19", usedFreeCredit: true),
        ]
        let merged = phone.merged(with: account)
        #expect(merged.unlocks.count == 2)
        #expect(merged.unlocks["issue-1"]?.usedFreeCredit == true)
    }

    @Test func progressKeepsTheFurthestPage() {
        var phone = ReaderStateDocument()
        phone.progress = ["issue-1": IssueProgress(currentPageIndex: 2, startedAt: t2)]
        var account = ReaderStateDocument()
        account.progress = ["issue-1": IssueProgress(currentPageIndex: 5, startedAt: t1, completedAt: t2)]

        let progress = phone.merged(with: account).progress["issue-1"]
        #expect(progress?.currentPageIndex == 5)
        #expect(progress?.startedAt == t1)
        #expect(progress?.completedAt == t2)
    }

    @Test func theFirstIssueOfTheDayIsKept() {
        let early = IssueRecord(dayKey: "2026-10-24", storyIDs: ["a"], tilID: "t", questionID: "q", composedAt: t1)
        let late = IssueRecord(dayKey: "2026-10-24", storyIDs: ["b"], tilID: "t", questionID: "q", composedAt: t2)
        var phone = ReaderStateDocument()
        phone.issues = ["2026-10-24": late]
        var account = ReaderStateDocument()
        account.issues = ["2026-10-24": early]

        #expect(phone.merged(with: account).issues["2026-10-24"] == early)
    }

    @Test func readStoriesAndSignalsAreUnited() {
        let signal = InterestSignal(kind: .readThrough, tags: ["space"], at: t1)
        var phone = ReaderStateDocument()
        phone.readStoryIDs = ["a"]
        phone.signals = [signal]
        var account = ReaderStateDocument()
        account.readStoryIDs = ["b"]
        account.signals = [signal, InterestSignal(kind: .skipped, tags: ["economy"], at: t2)]

        let merged = phone.merged(with: account)
        #expect(merged.readStoryIDs == ["a", "b"])
        #expect(merged.signals.count == 2)
    }
}

// MARK: - Hesap akışı

/// Sunucunun yerine geçen hafızadaki hesap.
private final class FakeAccountBackend: AccountBackend {
    var currentSession: AuthSession?
    var remote: ReaderStateDocument?
    var deleted = false

    func signInWithApple(idToken: String, nonce: String) async throws -> AuthSession {
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "apple-user", anonymous: false)
        currentSession = session
        return session
    }

    func signOut() async { currentSession = nil }

    var deletedWithCode: String?

    func deleteAccount(appleAuthorizationCode: String?) async throws {
        deleted = true
        deletedWithCode = appleAuthorizationCode
        remote = nil
        currentSession = nil
    }

    func fetchReaderState() async throws -> ReaderStateDocument? { remote }
    func saveReaderState(_ document: ReaderStateDocument) async throws { remote = document }
}

struct AccountFlowTests {
    private func makeModel(_ backend: FakeAccountBackend?) -> AppModel {
        let defaults = makeDefaults()
        return AppModel(
            preferences: PreferencesStore(defaults: defaults),
            progress: ReadingProgressStore(defaults: defaults),
            saved: SavedStore(defaults: defaults),
            feedback: FeedbackStore(defaults: defaults),
            dailyIssues: DailyIssueStore(defaults: defaults),
            interestSignals: InterestSignalStore(defaults: defaults),
            access: IssueAccessStore(defaults: defaults),
            subscription: SubscriptionStore(defaults: defaults),
            events: LocalEventLog(defaults: defaults),
            widget: NoWidget(),
            accountBackend: backend
        )
    }

    @Test func accountIsUnavailableWithoutABackend() {
        #expect(makeModel(nil).account == .unavailable)
        #expect(makeModel(FakeAccountBackend()).account == .signedOut)
    }

    @Test func signingInMergesThisDeviceWithTheAccount() async throws {
        let backend = FakeAccountBackend()
        var remote = ReaderStateDocument()
        remote.unlocks = ["issue-old": .init(weekKey: "2026-10-19", usedFreeCredit: true)]
        remote.readStoryIDs = ["read-elsewhere"]
        backend.remote = remote

        let model = makeModel(backend)
        model.preferences.interests = [.space]
        model.toggleSaved(story("saved-here"))

        try await model.signInWithApple(idToken: "token", nonce: "nonce")

        #expect(model.account == .signedIn)
        #expect(model.access.allUnlocks["issue-old"] != nil)
        #expect(model.dailyIssues.readStoryIDs.contains("read-elsewhere"))
        #expect(backend.remote?.saved?.value.map(\.story.id) == ["saved-here"])
        #expect(backend.remote?.preferences?.interests == ["space"])
        #expect(model.lastSyncedAt != nil)
    }

    @Test func signingOutClearsThisDeviceButKeepsTheAccount() async throws {
        let backend = FakeAccountBackend()
        let model = makeModel(backend)
        model.preferences.hasCompletedOnboarding = true
        model.toggleSaved(story("a"))
        try await model.signInWithApple(idToken: "token", nonce: "nonce")

        await model.signOut()

        #expect(model.account == .signedOut)
        #expect(model.saved.items.isEmpty)
        #expect(!model.preferences.hasCompletedOnboarding)
        #expect(backend.remote?.saved?.value.count == 1)
    }

    @Test func signingBackInRestoresTheAccount() async throws {
        let backend = FakeAccountBackend()
        let first = makeModel(backend)
        first.preferences.interests = [.history]
        try await first.signInWithApple(idToken: "token", nonce: "nonce")

        let secondDevice = makeModel(backend)
        backend.currentSession = nil
        try await secondDevice.signInWithApple(idToken: "token", nonce: "nonce")

        #expect(secondDevice.preferences.interests == [.history])
    }

    @Test func deletingTheAccountRemovesEverything() async throws {
        let backend = FakeAccountBackend()
        let model = makeModel(backend)
        model.toggleSaved(story("a"))
        try await model.signInWithApple(idToken: "token", nonce: "nonce")

        try await model.deleteAccount(appleAuthorizationCode: "apple-code")

        #expect(backend.deleted && backend.remote == nil)
        #expect(backend.deletedWithCode == "apple-code")
        #expect(model.saved.items.isEmpty)
        #expect(model.account == .signedOut)
    }

    @Test func applyingTheAccountDoesNotCountAsALocalChange() async throws {
        let backend = FakeAccountBackend()
        var remote = ReaderStateDocument()
        remote.preferences = .init(interests: ["arts"], motivation: nil, newsAppetite: "light", surprise: "familiar", hasCompletedOnboarding: true, updatedAt: t1)
        backend.remote = remote

        let model = makeModel(backend)
        try await model.signInWithApple(idToken: "token", nonce: "nonce")

        #expect(model.preferences.interests == [.arts])
        #expect(model.preferences.updatedAt == t1)
    }
}

// MARK: - Supabase istekleri

private let accountConfig = BackendConfig(url: URL(string: "https://example.supabase.co")!, publishableKey: "sb_publishable_test")

private func accountURLSession() -> URLSession {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubURLProtocol.self]
    return URLSession(configuration: configuration)
}

nonisolated private func appleAuthBody() -> Data {
    Data(#"{"access_token":"apple-access","refresh_token":"apple-refresh","expires_in":3600,"user":{"id":"apple-user","is_anonymous":false}}"#.utf8)
}

private func json(_ request: URLRequest) throws -> [String: Any] {
    let body = try #require(request.httpBody)
    return try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
}

extension StubbedNetworkTests {
@Suite struct AccountBackendTests {
    @Test func appleSignInSendsTheIdentityTokenAndKeepsAnAccountSession() async throws {
        StubURLProtocol.reset { _ in .init(body: appleAuthBody()) }
        let store = InMemorySessionStore()
        let client = SupabaseClient(config: accountConfig, urlSession: accountURLSession(), sessionStore: store)

        try await client.signInWithApple(idToken: "id-token", nonce: "raw-nonce")

        let request = try #require(StubURLProtocol.requests.first)
        #expect(request.url?.path == "/auth/v1/token")
        #expect(request.url?.query == "grant_type=id_token")
        let body = try json(request)
        #expect(body["provider"] as? String == "apple")
        #expect(body["id_token"] as? String == "id-token")
        #expect(body["nonce"] as? String == "raw-nonce")
        #expect(store.load()?.isAnonymous == false)
        #expect(store.load()?.userID == "apple-user")
    }

    @Test func anonymousSessionsAreMarkedAnonymous() async throws {
        StubURLProtocol.reset { request in
            request.url!.path.hasPrefix("/auth/v1/signup")
                ? .init(body: Data(#"{"access_token":"a","refresh_token":"r","expires_in":3600,"user":{"id":"anon"}}"#.utf8))
                : .init(body: Data("{}".utf8))
        }
        let store = InMemorySessionStore()
        let client = SupabaseClient(config: accountConfig, urlSession: accountURLSession(), sessionStore: store)
        _ = try await client.validSession()
        #expect(store.load()?.isAnonymous == true)
    }

    @Test func readerStateIsUpsertedAndReadBack() async throws {
        StubURLProtocol.reset { request in
            request.httpMethod == "GET"
                ? .init(body: Data(#"[{"state":{"readStoryIDs":["a"],"progress":{},"issues":{},"unlocks":{},"signals":[]}}]"#.utf8))
                : .init(status: 201, body: Data())
        }
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "apple-user", anonymous: false)
        let client = SupabaseClient(config: accountConfig, urlSession: accountURLSession(), sessionStore: InMemorySessionStore(session))

        var document = ReaderStateDocument()
        document.readStoryIDs = ["a"]
        try await client.saveReaderState(document)
        let fetched = try await client.fetchReaderState()

        let save = StubURLProtocol.requests[0]
        #expect(save.httpMethod == "POST")
        #expect(save.url?.path == "/rest/v1/reader_state")
        #expect(save.value(forHTTPHeaderField: "Prefer")?.contains("resolution=merge-duplicates") == true)
        #expect(try json(save)["user_id"] as? String == "apple-user")
        let fetch = StubURLProtocol.requests[1]
        #expect(fetch.url?.query == "select=state")
        #expect(fetched?.readStoryIDs == ["a"])
    }

    @Test func deletingTheAccountCallsTheServerAndForgetsTheSession() async throws {
        StubURLProtocol.reset { _ in .init(status: 204, body: Data()) }
        let store = InMemorySessionStore(AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "u", anonymous: false))
        let client = SupabaseClient(config: accountConfig, urlSession: accountURLSession(), sessionStore: store)

        try await client.deleteAccount(appleAuthorizationCode: "apple-code")

        let request = try #require(StubURLProtocol.requests.first)
        #expect(StubURLProtocol.requests.map(\.url!.path) == ["/functions/v1/delete-account"])
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer a")
        #expect(try json(request)["authorizationCode"] as? String == "apple-code")
        #expect(store.load() == nil)
    }

    @Test func aFailedRevocationKeepsTheAccountAndSession() async {
        StubURLProtocol.reset { _ in .init(status: 502, body: Data(#"{"error":"apple_revoke_failed_400"}"#.utf8)) }
        let session = AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "u", anonymous: false)
        let store = InMemorySessionStore(session)
        let client = SupabaseClient(config: accountConfig, urlSession: accountURLSession(), sessionStore: store)

        await #expect(throws: BackendError.self) { try await client.deleteAccount(appleAuthorizationCode: "apple-code") }
        #expect(store.load() == session)
    }

    @Test func signingOutForgetsTheSessionEvenOffline() async {
        StubURLProtocol.reset { _ in throw URLError(.notConnectedToInternet) }
        let store = InMemorySessionStore(AuthSession(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture, userID: "u", anonymous: false))
        let client = SupabaseClient(config: accountConfig, urlSession: accountURLSession(), sessionStore: store)

        await client.signOut()

        #expect(StubURLProtocol.requests.first?.url?.path == "/auth/v1/logout")
        #expect(store.load() == nil)
    }
}
}
