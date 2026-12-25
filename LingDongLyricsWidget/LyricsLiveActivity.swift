import ActivityKit
import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsActivityAttributes.self) { context in
            // Lock Screen / CarPlay / StandBy / Apple Watch Banner
            LockScreenLyricsBannerView(state: context.state)
                .activityBackgroundTint(Color(hex: context.state.secondaryHex))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded Dynamic Island
                DynamicIslandExpandedRegion(.leading) {
                    WidgetArtworkThumb(size: 36, cornerRadius: 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.state.trackTitle)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(context.state.artistName)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: 135, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 3) {
                        Text(context.state.currentOriginal)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        if !context.state.currentTranslation.isEmpty {
                            Text(context.state.currentTranslation)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.88))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                    }
                    .padding(.vertical, 2)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 32) {
                        Button(intent: SpotifyPreviousTrackIntent()) {
                            Image(systemName: "backward.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button(intent: SpotifyTogglePlayPauseIntent()) {
                            Image(systemName: context.state.isPlaying ? "pause.fill" : "play.fill")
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
                    .padding(.top, 2)
                }
            } compactLeading: {
                WidgetArtworkThumb(size: 20, cornerRadius: 5)
            } compactTrailing: {
                Text(context.state.compactLine.isEmpty ? "灵动歌词" : context.state.compactLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(maxWidth: 130, alignment: .trailing)
            } minimal: {
                WidgetArtworkThumb(size: 20, cornerRadius: 10)
            }
            .keylineTint(Color(hex: context.state.primaryHex))
        }
    }
}

private struct LockScreenLyricsBannerView: View {
    let state: LyricsActivityAttributes.ContentState

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(
                colors: [
                    Color(hex: state.primaryHex),
                    Color(hex: state.secondaryHex)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay(
                LinearGradient(
                    colors: [Color.black.opacity(0.06), Color.black.opacity(0.28)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            VStack(spacing: 4) {
                if !state.previousLine.isEmpty {
                    Text(state.previousLine)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }

                Text(state.currentOriginal)
                    .font(.system(size: 17.5, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                if !state.currentTranslation.isEmpty {
                    Text(state.currentTranslation)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }

                if !state.nextOriginal.isEmpty {
                    Text(state.nextOriginal)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                        .padding(.top, 1)
                }

                if !state.nextTranslation.isEmpty {
                    Text(state.nextTranslation)
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(.white.opacity(0.42))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)

            Button(intent: SpotifyRefreshLyricsIntent()) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(10)
            }
            .buttonStyle(.plain)
        }
    }
}

struct WidgetArtworkThumb: View {
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let image = SharedStorage.loadArtworkImage() {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(white: 0.22)
                    Image(systemName: "waveform")
                        .font(.system(size: size * 0.45, weight: .bold))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
