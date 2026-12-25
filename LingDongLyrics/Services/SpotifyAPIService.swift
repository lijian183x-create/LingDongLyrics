import Foundation

struct SpotifyPlaybackState {
    let track: TrackInfo
    let progressMs: Int
    let isPlaying: Bool
    let fetchedAt: Date
}

final class SpotifyAPIService {
    private let authManager: SpotifyAuthManager

    init(authManager: SpotifyAuthManager) {
        self.authManager = authManager
    }

    func fetchCurrentPlayback() async throws -> SpotifyPlaybackState? {
        let token = try await authManager.validAccessToken()
        let url = URL(string: "https://api.spotify.com/v1/me/player/currently-playing?additional_types=track")!
        let (data, http) = try await performAuthorizedRequest(url: url, method: "GET", token: token)

        if http.statusCode == 204 || data.isEmpty {
            return nil
        }

        if http.statusCode == 401 {
            let refreshed = try await authManager.refreshAccessToken()
            let (retryData, retryHTTP) = try await performAuthorizedRequest(url: url, method: "GET", token: refreshed)
            if retryHTTP.statusCode == 204 || retryData.isEmpty { return nil }
            guard retryHTTP.statusCode == 200 else {
                throw SpotifyError.networkError("Spotify 返回状态码 \(retryHTTP.statusCode)")
            }
            return parsePlayback(from: retryData)
        }

        if http.statusCode == 429 {
            let retryAfter = Double(http.value(forHTTPHeaderField: "Retry-After") ?? "5") ?? 5
            throw SpotifyError.rateLimited(retryAfter: max(2, retryAfter))
        }

        guard http.statusCode == 200 else {
            throw SpotifyError.networkError("Spotify API 状态码 \(http.statusCode)")
        }

        return parsePlayback(from: data)
    }

    func play() async throws {
        try await sendControl(method: "PUT", endpoint: "play")
    }

    func pause() async throws {
        try await sendControl(method: "PUT", endpoint: "pause")
    }

    func nextTrack() async throws {
        try await sendControl(method: "POST", endpoint: "next")
    }

    func previousTrack() async throws {
        try await sendControl(method: "POST", endpoint: "previous")
    }

    func seek(positionMs: Int) async throws {
        let clamped = max(0, positionMs)
        try await sendControl(method: "PUT", endpoint: "seek?position_ms=\(clamped)")
    }

    private func sendControl(method: String, endpoint: String) async throws {
        let token = try await authManager.validAccessToken()
        guard let url = URL(string: "https://api.spotify.com/v1/me/player/\(endpoint)") else { return }
        let (_, http) = try await performAuthorizedRequest(url: url, method: method, token: token)
        if http.statusCode == 401 {
            let refreshed = try await authManager.refreshAccessToken()
            _ = try await performAuthorizedRequest(url: url, method: method, token: refreshed)
        }
    }

    private func performAuthorizedRequest(
        url: URL,
        method: String,
        token: String
    ) async throws -> (Data, HTTPURLResponse) {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 10
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyError.networkError("无效响应")
        }
        return (data, http)
    }

    private func parsePlayback(from data: Data) -> SpotifyPlaybackState? {
        guard let dto = try? JSONDecoder().decode(SpotifyCurrentlyPlayingDTO.self, from: data),
              let item = dto.item else {
            return nil
        }

        let artistNames = item.artists.map(\.name).joined(separator: ", ")
        let artworkURL = item.album.images.first?.url
        let track = TrackInfo(
            id: item.id,
            title: item.name,
            artist: artistNames,
            album: item.album.name,
            durationMs: item.durationMs,
            artworkURL: artworkURL
        )

        return SpotifyPlaybackState(
            track: track,
            progressMs: dto.progressMs ?? 0,
            isPlaying: dto.isPlaying,
            fetchedAt: Date()
        )
    }
}

private struct SpotifyCurrentlyPlayingDTO: Decodable {
    let isPlaying: Bool
    let progressMs: Int?
    let item: SpotifyTrackDTO?

    enum CodingKeys: String, CodingKey {
        case isPlaying = "is_playing"
        case progressMs = "progress_ms"
        case item
    }
}

private struct SpotifyTrackDTO: Decodable {
    let id: String
    let name: String
    let durationMs: Int
    let artists: [SpotifyArtistDTO]
    let album: SpotifyAlbumDTO

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case durationMs = "duration_ms"
        case artists
        case album
    }
}

private struct SpotifyArtistDTO: Decodable {
    let name: String
}

private struct SpotifyAlbumDTO: Decodable {
    let name: String
    let images: [SpotifyImageDTO]
}

private struct SpotifyImageDTO: Decodable {
    let url: String
}
