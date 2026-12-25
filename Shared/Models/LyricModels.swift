import Foundation
import SwiftUI

public struct LyricLine: Identifiable, Codable, Hashable {
    public let id: UUID
    public let time: TimeInterval
    public var original: String
    public var translation: String?
    public var romaji: String?

    public init(
        id: UUID = UUID(),
        time: TimeInterval,
        original: String,
        translation: String? = nil,
        romaji: String? = nil
    ) {
        self.id = id
        self.time = time
        self.original = original
        self.translation = translation
        self.romaji = romaji
    }
}

public struct TrackInfo: Codable, Hashable, Equatable {
    public let id: String
    public let title: String
    public let artist: String
    public let album: String
    public let durationMs: Int
    public let artworkURL: String?

    public init(
        id: String,
        title: String,
        artist: String,
        album: String,
        durationMs: Int,
        artworkURL: String?
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.durationMs = durationMs
        self.artworkURL = artworkURL
    }

    public var displaySubtitle: String {
        "\(title) - \(artist)"
    }
}

public enum LyricsSource: String, Codable, CaseIterable, Identifiable {
    case netease = "网易云音乐"
    case qqMusic = "QQ 音乐"
    case lrclib = "LRCLIB"
    case translated = "自动翻译"
    case demo = "预览示例"

    public var id: String { rawValue }
}

public struct LyricSearchCandidate: Identifiable, Hashable {
    public let id: String
    public let title: String
    public let artist: String
    public let album: String
    public let durationMs: Int
    public let source: LyricsSource
    public let syncedLRC: String?
    public let translatedLRC: String?
    public let songMid: String?

    public init(
        id: String,
        title: String,
        artist: String,
        album: String,
        durationMs: Int,
        source: LyricsSource,
        syncedLRC: String? = nil,
        translatedLRC: String? = nil,
        songMid: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.durationMs = durationMs
        self.source = source
        self.syncedLRC = syncedLRC
        self.translatedLRC = translatedLRC
        self.songMid = songMid
    }
}

public enum LyricDisplayMode: String, Codable, CaseIterable, Identifiable {
    case bilingual = "双语对照"
    case chineseOnly = "仅中文译文"
    case originalOnly = "仅原语言"

    public var id: String { rawValue }
}

public enum DynamicIslandTextMode: String, Codable, CaseIterable, Identifiable {
    case chinesePreferred = "优先显示中文"
    case originalPreferred = "优先显示原文"

    public var id: String { rawValue }
}

public struct AppSettings: Codable, Equatable {
    public var displayMode: LyricDisplayMode = .bilingual
    public var convertToSimplifiedChinese: Bool = true
    public var autoTranslateMissingChinese: Bool = true
    public var dynamicIslandMode: DynamicIslandTextMode = .originalPreferred
    public var backgroundKeepAliveEnabled: Bool = true
    public var liveActivityEnabled: Bool = false
    public var lyricOffsetSeconds: Double = 0.0
    public var preferAlbumGradient: Bool = true
    public var customGradientPrimaryHex: String = "#A83B4A"
    public var customGradientSecondaryHex: String = "#5E2678"

    public init() {}
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (168, 59, 74)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
