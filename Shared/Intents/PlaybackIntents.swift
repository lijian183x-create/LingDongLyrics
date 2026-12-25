import AppIntents
import Foundation
import WidgetKit

private enum SharedSpotifyCommandClient {
    static func sendPlaybackCommand(method: String, path: String) async {
        guard let token = await validAccessToken() else { return }
        guard let url = URL(string: "https://api.spotify.com/v1/me/player/\(path)") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 8
        _ = try? await URLSession.shared.data(for: req)
        SharedStorage.postSyncDarwinNotification()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func validAccessToken() async -> String? {
        if let token = SharedStorage.spotifyAccessToken,
           !token.isEmpty,
           SharedStorage.spotifyTokenExpiry.timeIntervalSinceNow > 60 {
            return token
        }
        guard let refreshToken = SharedStorage.spotifyRefreshToken,
              !refreshToken.isEmpty else {
            return SharedStorage.spotifyAccessToken
        }
        let clientID = SharedStorage.spotifyClientID
        guard !clientID.isEmpty,
              let url = URL(string: "https://accounts.spotify.com/api/token") else {
            return SharedStorage.spotifyAccessToken
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "grant_type=refresh_token&refresh_token=\(refreshToken)&client_id=\(clientID)"
        req.httpBody = body.data(using: .utf8)

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let newToken = json["access_token"] as? String else {
            return SharedStorage.spotifyAccessToken
        }

        SharedStorage.spotifyAccessToken = newToken
        if let newRefresh = json["refresh_token"] as? String, !newRefresh.isEmpty {
            SharedStorage.spotifyRefreshToken = newRefresh
        }
        let expiresIn = json["expires_in"] as? Double ?? 3600
        SharedStorage.spotifyTokenExpiry = Date().addingTimeInterval(expiresIn)
        return newToken
    }
}

public struct SpotifyPreviousTrackIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "上一首"
    public static var description = IntentDescription("切换至 Spotify 上一首歌曲")

    public init() {}

    public func perform() async throws -> some IntentResult {
        await SharedSpotifyCommandClient.sendPlaybackCommand(method: "POST", path: "previous")
        return .result()
    }
}

public struct SpotifyTogglePlayPauseIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "播放或暂停"
    public static var description = IntentDescription("切换 Spotify 播放或暂停状态")

    public init() {}

    public func perform() async throws -> some IntentResult {
        var snapshot = SharedStorage.loadSnapshot()
        let nextPlaying = !snapshot.isPlaying
        snapshot.isPlaying = nextPlaying
        snapshot.syncDate = Date()
        SharedStorage.saveSnapshot(snapshot)

        await SharedSpotifyCommandClient.sendPlaybackCommand(
            method: "PUT",
            path: nextPlaying ? "play" : "pause"
        )
        return .result()
    }
}

public struct SpotifyNextTrackIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "下一首"
    public static var description = IntentDescription("切换至 Spotify 下一首歌曲")

    public init() {}

    public func perform() async throws -> some IntentResult {
        await SharedSpotifyCommandClient.sendPlaybackCommand(method: "POST", path: "next")
        return .result()
    }
}

public struct SpotifyRefreshLyricsIntent: LiveActivityIntent {
    public static var title: LocalizedStringResource = "刷新歌词"
    public static var description = IntentDescription("立即重新同步 Spotify 播放状态与中文歌词")

    public init() {}

    public func perform() async throws -> some IntentResult {
        SharedStorage.postSyncDarwinNotification()
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
