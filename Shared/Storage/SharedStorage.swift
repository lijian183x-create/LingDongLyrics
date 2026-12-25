import Foundation
import UIKit

public enum SharedStorage {
    public static let defaultGroupID = "group.com.lingdong.lyrics"
    public static let darwinSyncNotificationName = "com.lingdong.lyrics.syncNow"

    private enum Keys {
        static let spotifyClientID = "spotify_client_id"
        static let spotifyAccessToken = "spotify_access_token"
        static let spotifyRefreshToken = "spotify_refresh_token"
        static let spotifyTokenExpiry = "spotify_token_expiry"
        static let appSettings = "app_settings_v1"
        static let playbackSnapshot = "playback_snapshot_v1"
        static let artworkVersion = "artwork_version"
    }

    /// Auto-discovers the active App Group container even after SideStore/AltStore resigning
    /// appends a personal Team ID suffix to the Bundle ID and writes ALTAppGroups into Info.plist.
    public static var resolvedAppGroupID: String? {
        var candidates: [String] = []

        if let altGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            candidates.append(contentsOf: altGroups)
        }

        if let bundleID = Bundle.main.bundleIdentifier {
            if bundleID.hasSuffix(".widget") {
                let mainID = String(bundleID.dropLast(".widget".count))
                candidates.append("group.\(mainID)")
            } else {
                candidates.append("group.\(bundleID)")
            }
        }

        candidates.append(defaultGroupID)

        for candidate in candidates {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: candidate) != nil {
                return candidate
            }
        }
        return nil
    }

    public static var sharedDefaults: UserDefaults {
        if let groupID = resolvedAppGroupID, let suite = UserDefaults(suiteName: groupID) {
            return suite
        }
        return .standard
    }

    public static var sharedContainerURL: URL {
        if let groupID = resolvedAppGroupID,
           let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
            return url
        }
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
    }

    public static var artworkFileURL: URL {
        sharedContainerURL.appendingPathComponent("current_artwork.jpg")
    }

    // MARK: - Spotify OAuth Storage

    public static var spotifyClientID: String {
        get { sharedDefaults.string(forKey: Keys.spotifyClientID) ?? "" }
        set {
            sharedDefaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.spotifyClientID)
            sharedDefaults.synchronize()
        }
    }

    public static var spotifyAccessToken: String? {
        get { sharedDefaults.string(forKey: Keys.spotifyAccessToken) }
        set {
            sharedDefaults.set(newValue, forKey: Keys.spotifyAccessToken)
            sharedDefaults.synchronize()
        }
    }

    public static var spotifyRefreshToken: String? {
        get { sharedDefaults.string(forKey: Keys.spotifyRefreshToken) }
        set {
            sharedDefaults.set(newValue, forKey: Keys.spotifyRefreshToken)
            sharedDefaults.synchronize()
        }
    }

    public static var spotifyTokenExpiry: Date {
        get {
            let ts = sharedDefaults.double(forKey: Keys.spotifyTokenExpiry)
            return ts > 0 ? Date(timeIntervalSince1970: ts) : .distantPast
        }
        set {
            sharedDefaults.set(newValue.timeIntervalSince1970, forKey: Keys.spotifyTokenExpiry)
            sharedDefaults.synchronize()
        }
    }

    public static func clearSpotifySession() {
        sharedDefaults.removeObject(forKey: Keys.spotifyAccessToken)
        sharedDefaults.removeObject(forKey: Keys.spotifyRefreshToken)
        sharedDefaults.removeObject(forKey: Keys.spotifyTokenExpiry)
        sharedDefaults.synchronize()
    }

    // MARK: - App Settings

    public static func loadSettings() -> AppSettings {
        guard let data = sharedDefaults.data(forKey: Keys.appSettings),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return decoded
    }

    public static func saveSettings(_ settings: AppSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            sharedDefaults.set(data, forKey: Keys.appSettings)
            sharedDefaults.synchronize()
        }
    }

    // MARK: - Shared Playback Snapshot

    public static func saveSnapshot(_ snapshot: SharedPlaybackSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            sharedDefaults.set(data, forKey: Keys.playbackSnapshot)
            sharedDefaults.synchronize()
            let fileURL = sharedContainerURL.appendingPathComponent("snapshot.json")
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    public static func loadSnapshot() -> SharedPlaybackSnapshot {
        let fileURL = sharedContainerURL.appendingPathComponent("snapshot.json")
        if let fileData = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(SharedPlaybackSnapshot.self, from: fileData) {
            return decoded
        }
        if let data = sharedDefaults.data(forKey: Keys.playbackSnapshot),
           let decoded = try? JSONDecoder().decode(SharedPlaybackSnapshot.self, from: data) {
            return decoded
        }
        return .placeholder
    }

    // MARK: - Shared Artwork Cache

    @discardableResult
    public static func saveArtwork(_ image: UIImage) -> Int {
        let maxSide: CGFloat = 240
        let scale = min(1.0, maxSide / max(image.size.width, image.size.height))
        let targetSize = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        if let jpeg = resized.jpegData(compressionQuality: 0.78) {
            try? jpeg.write(to: artworkFileURL, options: .atomic)
        }
        let nextVersion = sharedDefaults.integer(forKey: Keys.artworkVersion) + 1
        sharedDefaults.set(nextVersion, forKey: Keys.artworkVersion)
        sharedDefaults.synchronize()
        return nextVersion
    }

    public static func loadArtworkImage() -> UIImage? {
        guard let data = try? Data(contentsOf: artworkFileURL) else { return nil }
        return UIImage(data: data)
    }

    public static func postSyncDarwinNotification() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            center,
            CFNotificationName(darwinSyncNotificationName as CFString),
            nil,
            nil,
            true
        )
    }
}
