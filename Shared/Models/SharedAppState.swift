import Foundation

public struct SharedTimedLyric: Codable, Hashable {
    public let offsetFromSync: TimeInterval
    public let previousLine: String
    public let currentOriginal: String
    public let currentTranslation: String
    public let nextOriginal: String
    public let nextTranslation: String

    public init(
        offsetFromSync: TimeInterval,
        previousLine: String,
        currentOriginal: String,
        currentTranslation: String,
        nextOriginal: String,
        nextTranslation: String
    ) {
        self.offsetFromSync = offsetFromSync
        self.previousLine = previousLine
        self.currentOriginal = currentOriginal
        self.currentTranslation = currentTranslation
        self.nextOriginal = nextOriginal
        self.nextTranslation = nextTranslation
    }
}

public struct SharedPlaybackSnapshot: Codable, Equatable {
    public var trackTitle: String
    public var artistName: String
    public var isPlaying: Bool
    public var syncDate: Date
    public var primaryHex: String
    public var secondaryHex: String
    public var previousLine: String
    public var currentOriginal: String
    public var currentTranslation: String
    public var nextOriginal: String
    public var nextTranslation: String
    public var upcomingLines: [SharedTimedLyric]
    public var sourceName: String
    public var artworkVersion: Int

    public init(
        trackTitle: String,
        artistName: String,
        isPlaying: Bool,
        syncDate: Date = Date(),
        primaryHex: String = "#A83B4A",
        secondaryHex: String = "#5E2678",
        previousLine: String = "",
        currentOriginal: String = "连接 Spotify 开始同步中文歌词",
        currentTranslation: String = "在设置中授权 Spotify Premium 账号",
        nextOriginal: String = "",
        nextTranslation: String = "",
        upcomingLines: [SharedTimedLyric] = [],
        sourceName: String = "",
        artworkVersion: Int = 0
    ) {
        self.trackTitle = trackTitle
        self.artistName = artistName
        self.isPlaying = isPlaying
        self.syncDate = syncDate
        self.primaryHex = primaryHex
        self.secondaryHex = secondaryHex
        self.previousLine = previousLine
        self.currentOriginal = currentOriginal
        self.currentTranslation = currentTranslation
        self.nextOriginal = nextOriginal
        self.nextTranslation = nextTranslation
        self.upcomingLines = upcomingLines
        self.sourceName = sourceName
        self.artworkVersion = artworkVersion
    }

    public static let placeholder = SharedPlaybackSnapshot(
        trackTitle: "People Pt.2 (feat. IU)",
        artistName: "Agust D",
        isPlaying: true,
        syncDate: Date(),
        primaryHex: "#A83B4A",
        secondaryHex: "#5E2678",
        previousLine: "现在时间未到",
        currentOriginal: "Right here to go",
        currentTranslation: "此时此刻准备启程",
        nextOriginal: "Nobody doesn't know anymore",
        nextTranslation: "无人不知",
        upcomingLines: [],
        sourceName: "网易云音乐",
        artworkVersion: 0
    )
}
