import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct VinylLyricsEntry: TimelineEntry {
    let date: Date
    let trackTitle: String
    let artistName: String
    let isPlaying: Bool
    let primaryHex: String
    let secondaryHex: String
    let currentOriginal: String
    let currentTranslation: String
    let nextOriginal: String
    let nextTranslation: String
    let artwork: UIImage?
}

struct VinylLyricsTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> VinylLyricsEntry {
        makeEntry(from: .placeholder, at: Date(), artwork: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (VinylLyricsEntry) -> Void) {
        let snapshot = SharedStorage.loadSnapshot()
        let artwork = SharedStorage.loadArtworkImage()
        completion(makeEntry(from: snapshot, at: Date(), artwork: artwork))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VinylLyricsEntry>) -> Void) {
        let snapshot = SharedStorage.loadSnapshot()
        let artwork = SharedStorage.loadArtworkImage()
        let now = Date()
        var entries: [VinylLyricsEntry] = [
            makeEntry(from: snapshot, at: now, artwork: artwork)
        ]

        // Schedule upcoming lyric transitions so the widget advances smoothly
        if snapshot.isPlaying {
            for item in snapshot.upcomingLines {
                let entryDate = snapshot.syncDate.addingTimeInterval(item.offsetFromSync)
                guard entryDate > now else { continue }
                entries.append(
                    VinylLyricsEntry(
                        date: entryDate,
                        trackTitle: snapshot.trackTitle,
                        artistName: snapshot.artistName,
                        isPlaying: snapshot.isPlaying,
                        primaryHex: snapshot.primaryHex,
                        secondaryHex: snapshot.secondaryHex,
                        currentOriginal: item.currentOriginal,
                        currentTranslation: item.currentTranslation,
                        nextOriginal: item.nextOriginal,
                        nextTranslation: item.nextTranslation,
                        artwork: artwork
                    )
                )
            }
        }

        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 5, to: now) ?? now.addingTimeInterval(300)
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }

    private func makeEntry(
        from snapshot: SharedPlaybackSnapshot,
        at date: Date,
        artwork: UIImage?
    ) -> VinylLyricsEntry {
        VinylLyricsEntry(
            date: date,
            trackTitle: snapshot.trackTitle,
            artistName: snapshot.artistName,
            isPlaying: snapshot.isPlaying,
            primaryHex: snapshot.primaryHex,
            secondaryHex: snapshot.secondaryHex,
            currentOriginal: snapshot.currentOriginal,
            currentTranslation: snapshot.currentTranslation,
            nextOriginal: snapshot.nextOriginal,
            nextTranslation: snapshot.nextTranslation,
            artwork: artwork
        )
    }
}

struct VinylLyricsWidget: Widget {
    let kind: String = "VinylLyricsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VinylLyricsTimelineProvider()) { entry in
            VinylLyricsWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(white: 0.08)
                }
        }
        .configurationDisplayName("灵动黑胶歌词")
        .description("在桌面、CarPlay、StandBy 上显示 Spotify 实时中文双语歌词与黑胶唱片")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct VinylLyricsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VinylLyricsEntry

    var body: some View {
        switch family {
        case .systemSmall:
            smallLayout
        case .systemLarge:
            largeLayout
        default:
            mediumLayout
        }
    }

    // Small: StandBy & CarPlay compact bilingual card
    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                StaticVinylView(artwork: entry.artwork, size: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.trackTitle)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(entry.artistName)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 2)

            Text(entry.currentOriginal)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)

            if !entry.currentTranslation.isEmpty {
                Text(entry.currentTranslation)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // Medium: Faithful Vinyl Record + Bilingual Lyrics + Playback Controls
    private var mediumLayout: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(entry.trackTitle) - \(entry.artistName)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.48))
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text(entry.currentOriginal)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)

                if !entry.currentTranslation.isEmpty {
                    Text(entry.currentTranslation)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.86))
                        .lineLimit(2)
                }

                if !entry.nextOriginal.isEmpty {
                    Text(entry.nextOriginal)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.42))
                        .lineLimit(1)
                        .padding(.top, 1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 20) {
                    Button(intent: SpotifyPreviousTrackIntent()) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button(intent: SpotifyTogglePlayPauseIntent()) {
                        Image(systemName: entry.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button(intent: SpotifyNextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            StaticVinylView(artwork: entry.artwork, size: 116)
        }
    }

    // Large: Spacious Vinyl + Multi-line Bilingual Lyrics
    private var largeLayout: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                StaticVinylView(artwork: entry.artwork, size: 92)
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.trackTitle)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(entry.artistName)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
                Spacer()
            }

            Divider().overlay(Color.white.opacity(0.12))

            VStack(alignment: .leading, spacing: 8) {
                Text(entry.currentOriginal)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(3)

                if !entry.currentTranslation.isEmpty {
                    Text(entry.currentTranslation)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(3)
                }

                if !entry.nextOriginal.isEmpty {
                    Text(entry.nextOriginal)
                        .font(.system(size: 14.5))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(2)
                        .padding(.top, 4)
                }

                if !entry.nextTranslation.isEmpty {
                    Text(entry.nextTranslation)
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.32))
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 34) {
                Spacer()
                Button(intent: SpotifyPreviousTrackIntent()) {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button(intent: SpotifyTogglePlayPauseIntent()) {
                    Image(systemName: entry.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button(intent: SpotifyNextTrackIntent()) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
    }
}

private struct StaticVinylView: View {
    let artwork: UIImage?
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.14), Color(white: 0.04), Color(white: 0.10), Color(white: 0.03)],
                        center: .center,
                        startRadius: size * 0.24,
                        endRadius: size * 0.50
                    )
                )
                .frame(width: size, height: size)
                .overlay(Circle().stroke(Color.white.opacity(0.08), lineWidth: 1))

            Circle()
                .stroke(Color.white.opacity(0.06), lineWidth: 0.8)
                .frame(width: size * 0.82, height: size * 0.82)

            Group {
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color(white: 0.22)
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
            }
            .frame(width: size * 0.56, height: size * 0.56)
            .clipShape(Circle())

            Circle()
                .fill(Color.black.opacity(0.85))
                .frame(width: size * 0.09, height: size * 0.09)
        }
        .frame(width: size, height: size)
    }
}
