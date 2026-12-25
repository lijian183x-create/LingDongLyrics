import ActivityKit
import Foundation

public struct LyricsActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var trackTitle: String
        public var artistName: String
        public var isPlaying: Bool
        public var previousLine: String
        public var currentOriginal: String
        public var currentTranslation: String
        public var nextOriginal: String
        public var nextTranslation: String
        public var compactLine: String
        public var primaryHex: String
        public var secondaryHex: String
        public var artworkVersion: Int

        public init(
            trackTitle: String,
            artistName: String,
            isPlaying: Bool,
            previousLine: String,
            currentOriginal: String,
            currentTranslation: String,
            nextOriginal: String,
            nextTranslation: String,
            compactLine: String,
            primaryHex: String = "#A83B4A",
            secondaryHex: String = "#5E2678",
            artworkVersion: Int = 0
        ) {
            self.trackTitle = trackTitle
            self.artistName = artistName
            self.isPlaying = isPlaying
            self.previousLine = previousLine
            self.currentOriginal = currentOriginal
            self.currentTranslation = currentTranslation
            self.nextOriginal = nextOriginal
            self.nextTranslation = nextTranslation
            self.compactLine = compactLine
            self.primaryHex = primaryHex
            self.secondaryHex = secondaryHex
            self.artworkVersion = artworkVersion
        }
    }

    public var sessionId: String

    public init(sessionId: String = "spotify-live-lyrics") {
        self.sessionId = sessionId
    }
}
