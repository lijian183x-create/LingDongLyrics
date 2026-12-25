import SwiftUI
import UIKit

struct LiveActivityPreviewCard: View {
    let artworkImage: UIImage?
    let compactLine: String
    let previousLine: String
    let currentOriginal: String
    let currentTranslation: String
    let nextOriginal: String
    let nextTranslation: String
    let primaryHex: String
    let secondaryHex: String
    let isLoading: Bool
    let onRefresh: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            // Dynamic Island pill preview
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Text(compactLine.isEmpty ? "灵动歌词" : compactLine)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .frame(width: 176, height: 38)
                .background(
                    Capsule()
                        .fill(Color.black)
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                        )
                )

                ZStack {
                    Circle()
                        .fill(Color.black)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.18), lineWidth: 1)
                        )
                    if let artworkImage {
                        Image(uiImage: artworkImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 26, height: 26)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color(white: 0.25))
                            .frame(width: 26, height: 26)
                            .overlay(
                                Image(systemName: "waveform")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.75))
                            )
                    }
                }
                .frame(width: 38, height: 38)
            }

            // Lock Screen / CarPlay / Watch gradient bilingual banner card
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(
                    colors: [
                        Color(hex: primaryHex),
                        Color(hex: secondaryHex)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    LinearGradient(
                        colors: [Color.black.opacity(0.05), Color.black.opacity(0.25)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                VStack(spacing: 5) {
                    if !previousLine.isEmpty {
                        Text(previousLine)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }

                    Text(currentOriginal.isEmpty ? "等待 Spotify 播放音乐..." : currentOriginal)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if !currentTranslation.isEmpty {
                        Text(currentTranslation)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }

                    if !nextOriginal.isEmpty {
                        Text(nextOriginal)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                            .padding(.top, 2)
                    }

                    if !nextTranslation.isEmpty {
                        Text(nextTranslation)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(.white.opacity(0.42))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity)

                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .rotationEffect(.degrees(isLoading ? 360 : 0))
                        .animation(
                            isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default,
                            value: isLoading
                        )
                        .padding(10)
                }
                .buttonStyle(.plain)
            }
            .frame(minHeight: 148)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: Color(hex: secondaryHex).opacity(0.35), radius: 14, y: 6)
        }
    }
}
