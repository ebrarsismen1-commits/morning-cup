import AuthenticationServices
import CryptoKit
import SwiftUI

/// Profil'deki hesap bölümü: Apple ile giriş, eşitleme durumu, çıkış ve hesap silme.
struct AccountSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var nonce = ""
    @State private var message: String?
    @State private var isWorking = false
    @State private var isConfirmingSignOut = false
    @State private var isConfirmingDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading("Hesap")
                .padding(.bottom, 4)

            switch model.account {
            case .unavailable:
                Text("Hesap için sunucu bağlantısı gerekiyor. Okuma verilerin şimdilik bu cihazda.")
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            case .signedOut:
                signedOut
            case .signedIn:
                signedIn
            }

            if let message {
                Text(message)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.rose)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .confirmationDialog("Çıkış yapılsın mı?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
            Button("Çıkış yap", role: .destructive) { run { await model.signOut() } }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Tercihlerin, kayıtların ve okuma geçmişin hesabında saklı kalır; bu cihazdan silinir. Tekrar giriş yaptığında geri gelir.")
        }
        .confirmationDialog("Hesabın silinsin mi?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Hesabımı sil", role: .destructive) { run { try await model.deleteAccount() } }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Tercihlerin, kayıtların ve okuma geçmişin kalıcı olarak silinir; bu geri alınamaz. Premium aboneliğin varsa App Store'dan ayrıca iptal etmelisin.")
        }
    }

    // MARK: - Girişsiz

    private var signedOut: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Apple ile giriş yaparsan tercihlerin, kayıtların, okuma geçmişin ve ücretsiz hakların bütün cihazlarında seninle gelir. Giriş isteğe bağlı.")
                .font(.ui(17, relativeTo: .body))
                .fixedSize(horizontal: false, vertical: true)

            SignInWithAppleButton(.signIn) { request in
                nonce = Self.randomNonce()
                request.requestedScopes = []
                request.nonce = Self.sha256(nonce)
            } onCompletion: { result in
                handle(result)
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 54)
            .clipShape(Capsule())
            .disabled(isWorking)
        }
    }

    private func handle(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let token = String(data: tokenData, encoding: .utf8) else {
                message = "Apple'dan giriş bilgisi alınamadı. Tekrar dene."
                return
            }
            let rawNonce = nonce
            run { try await model.signInWithApple(idToken: token, nonce: rawNonce) }
        case .failure(let error):
            // Okur vazgeçtiyse hata gösterilmez.
            if (error as? ASAuthorizationError)?.code != .canceled {
                message = "Apple ile giriş tamamlanamadı. Tekrar dene."
            }
        }
    }

    // MARK: - Girişli

    private var signedIn: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Apple hesabınla giriş yaptın")
                    .font(.ui(17, weight: .semibold, relativeTo: .headline))
                Text(syncLine)
                    .font(.ui(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.coffeeSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.beige))

            Button("Çıkış yap") { isConfirmingSignOut = true }
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.rose)
                .underline()
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(isWorking)

            Button("Hesabımı sil") { isConfirmingDelete = true }
                .font(.ui(15, relativeTo: .subheadline))
                .foregroundStyle(Palette.coffeeSecondary)
                .underline()
                .frame(maxWidth: .infinity, minHeight: 44)
                .disabled(isWorking)
        }
    }

    private var syncLine: String {
        if model.isSyncing { return "Eşitleniyor…" }
        guard let date = model.lastSyncedAt else {
            return "Tercihlerin, kayıtların ve okuma geçmişin bağlandığında eşitlenir."
        }
        let time = date.formatted(.relative(presentation: .named).locale(Locale(identifier: "tr_TR")))
        return "Son eşitleme \(time). Tercihlerin, kayıtların ve okuma geçmişin bütün cihazlarında aynı."
    }

    // MARK: - Yardımcılar

    private func run(_ operation: @escaping () async throws -> Void) {
        isWorking = true
        message = nil
        Task {
            defer { isWorking = false }
            do {
                try await operation()
            } catch {
                message = error.localizedDescription
            }
        }
    }

    /// Apple'a özeti gönderilen, Supabase'e ham hali verilen tek kullanımlık değer; tekrar oynatmayı önler.
    static func randomNonce(length: Int = 32) -> String {
        let characters = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in characters.randomElement(using: &generator)! })
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
