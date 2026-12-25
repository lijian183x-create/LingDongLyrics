import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

@MainActor
final class SpotifyAuthManager: NSObject, ObservableObject {
    static let redirectURI = "lingdonglyrics://callback"
    static let callbackScheme = "lingdonglyrics"
    static let scopes = [
        "user-read-playback-state",
        "user-read-currently-playing",
        "user-modify-playback-state"
    ].joined(separator: " ")

    @Published var isAuthenticated: Bool = false
    @Published var clientID: String = SharedStorage.spotifyClientID
    @Published var authError: String?
    @Published var isAuthenticating: Bool = false

    private var currentCodeVerifier: String?
    private var authSession: ASWebAuthenticationSession?

    override init() {
        super.init()
        refreshAuthState()
    }

    func refreshAuthState() {
        clientID = SharedStorage.spotifyClientID
        let hasToken = (SharedStorage.spotifyAccessToken?.isEmpty == false)
            || (SharedStorage.spotifyRefreshToken?.isEmpty == false)
        isAuthenticated = hasToken && !clientID.isEmpty
    }

    func saveClientID(_ newValue: String) {
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        SharedStorage.spotifyClientID = trimmed
        clientID = trimmed
        refreshAuthState()
    }

    func logout() {
        SharedStorage.clearSpotifySession()
        isAuthenticated = false
        authError = nil
    }

    func startLogin() {
        let trimmedID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty else {
            authError = "请先填写你的 Spotify Client ID"
            return
        }
        SharedStorage.spotifyClientID = trimmedID
        authError = nil
        isAuthenticating = true

        let verifier = generateCodeVerifier()
        currentCodeVerifier = verifier
        let challenge = generateCodeChallenge(from: verifier)
        let state = UUID().uuidString.replacingOccurrences(of: "-", with: "")

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: trimmedID),
            URLQueryItem(name: "scope", value: Self.scopes),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state)
        ]

        guard let authURL = components.url else {
            isAuthenticating = false
            authError = "无法构建 Spotify 授权链接"
            return
        }

        let session = ASWebAuthenticationSession(
            url: authURL,
            callbackURLScheme: Self.callbackScheme
        ) { [weak self] callbackURL, error in
            Task { @MainActor in
                guard let self else { return }
                self.isAuthenticating = false
                if let error {
                    if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                        return
                    }
                    self.authError = "授权失败：\(error.localizedDescription)"
                    return
                }
                guard let callbackURL else {
                    self.authError = "未收到 Spotify 回调链接"
                    return
                }
                await self.handleCallbackURL(callbackURL)
            }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        self.authSession = session
        session.start()
    }

    func handleCallbackURL(_ url: URL) async {
        guard url.scheme?.lowercased() == Self.callbackScheme else { return }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }

        if let errorParam = components.queryItems?.first(where: { $0.name == "error" })?.value {
            authError = "Spotify 拒绝授权：\(errorParam)"
            return
        }

        guard let code = components.queryItems?.first(where: { $0.name == "code" })?.value,
              let verifier = currentCodeVerifier else {
            authError = "授权回调缺少 code 参数，请重试"
            return
        }

        await exchangeCodeForToken(code: code, verifier: verifier)
    }

    func validAccessToken() async throws -> String {
        if let token = SharedStorage.spotifyAccessToken,
           !token.isEmpty,
           SharedStorage.spotifyTokenExpiry.timeIntervalSinceNow > 90 {
            return token
        }
        return try await refreshAccessToken()
    }

    func refreshAccessToken() async throws -> String {
        guard let refreshToken = SharedStorage.spotifyRefreshToken, !refreshToken.isEmpty else {
            isAuthenticated = false
            throw SpotifyError.notAuthenticated
        }
        let cid = SharedStorage.spotifyClientID
        guard !cid.isEmpty else {
            isAuthenticated = false
            throw SpotifyError.missingClientID
        }

        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncoded([
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": cid
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyError.networkError("无效的服务器响应")
        }
        guard http.statusCode == 200 else {
            if http.statusCode == 400 || http.statusCode == 401 {
                SharedStorage.clearSpotifySession()
                isAuthenticated = false
            }
            let message = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw SpotifyError.authFailed(message)
        }

        let tokenResponse = try JSONDecoder().decode(SpotifyTokenResponse.self, from: data)
        storeTokens(tokenResponse)
        return tokenResponse.accessToken
    }

    private func exchangeCodeForToken(code: String, verifier: String) async {
        let cid = SharedStorage.spotifyClientID
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formEncoded([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "client_id": cid,
            "code_verifier": verifier
        ])

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                let errText = String(data: data, encoding: .utf8) ?? "未知错误"
                authError = "获取令牌失败，请检查 Redirect URI 是否为 lingdonglyrics://callback（\(errText)）"
                return
            }
            let tokenResponse = try JSONDecoder().decode(SpotifyTokenResponse.self, from: data)
            storeTokens(tokenResponse)
            authError = nil
        } catch {
            authError = "令牌交换异常：\(error.localizedDescription)"
        }
    }

    private func storeTokens(_ response: SpotifyTokenResponse) {
        SharedStorage.spotifyAccessToken = response.accessToken
        if let refresh = response.refreshToken, !refresh.isEmpty {
            SharedStorage.spotifyRefreshToken = refresh
        }
        SharedStorage.spotifyTokenExpiry = Date().addingTimeInterval(Double(response.expiresIn))
        isAuthenticated = true
    }

    private func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func generateCodeChallenge(from verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func formEncoded(_ params: [String: String]) -> Data? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "+&=")
        let body = params.map { key, value in
            let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
            let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
            return "\(k)=\(v)"
        }.joined(separator: "&")
        return body.data(using: .utf8)
    }
}

extension SpotifyAuthManager: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow }) ?? ASPresentationAnchor()
    }
}

private struct SpotifyTokenResponse: Decodable {
    let accessToken: String
    let refreshToken: String?
    let expiresIn: Int

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
    }
}

enum SpotifyError: LocalizedError {
    case notAuthenticated
    case missingClientID
    case rateLimited(retryAfter: TimeInterval)
    case authFailed(String)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "尚未登录 Spotify"
        case .missingClientID:
            return "缺少 Spotify Client ID"
        case .rateLimited(let seconds):
            return "请求过于频繁，请 \(Int(ceil(seconds))) 秒后重试"
        case .authFailed(let msg):
            return "Spotify 认证失败：\(msg)"
        case .networkError(let msg):
            return "网络异常：\(msg)"
        }
    }
}
