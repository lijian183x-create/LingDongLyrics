import SwiftUI
import UIKit

struct VinylDiscView: View {
    let artworkImage: UIImage?
    let isPlaying: Bool
    var size: CGFloat = 136

    @State private var rotationAngle: Double = 0

    var body: some View {
        ZStack {
            // Outer black vinyl disc with subtle grooves
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(white: 0.14),
                            Color(white: 0.05),
                            Color(white: 0.10),
                            Color(white: 0.04)
                        ],
                        center: .center,
                        startRadius: size * 0.24,
                        endRadius: size * 0.50
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

            // Grooves
            ForEach([0.44, 0.38, 0.32], id: \.self) { ratio in
                Circle()
                    .stroke(Color.white.opacity(0.06), lineWidth: 0.7)
                    .frame(width: size * ratio * 2, height: size * ratio * 2)
            }

            // Center album art label
            Group {
                if let artworkImage {
                    Image(uiImage: artworkImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [Color(white: 0.28), Color(white: 0.14)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "music.note")
                            .font(.system(size: size * 0.18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                }
            }
            .frame(width: size * 0.56, height: size * 0.56)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(Color.black.opacity(0.5), lineWidth: 2)
            )
            .rotationEffect(.degrees(rotationAngle))

            // Center spindle hole
            Circle()
                .fill(Color.black.opacity(0.85))
                .frame(width: size * 0.09, height: size * 0.09)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.8)
                )

            // Subtle tonearm needle accent on top-right
            TonearmOverlay(size: size, isPlaying: isPlaying)
        }
        .frame(width: size, height: size)
        .onAppear {
            if isPlaying { startSpinning() }
        }
        .onChange(of: isPlaying) { _, playing in
            if playing {
                startSpinning()
            } else {
                withAnimation(.easeOut(duration: 0.35)) {
                    rotationAngle = rotationAngle.truncatingRemainder(dividingBy: 360)
                }
            }
        }
    }

    private func startSpinning() {
        withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
            rotationAngle += 360
        }
    }
}

private struct TonearmOverlay: View {
    let size: CGFloat
    let isPlaying: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
            VStack(spacing: 0) {
                Circle()
                    .fill(Color(white: 0.25))
                    .frame(width: size * 0.11, height: size * 0.11)
                    .overlay(
                        Circle().stroke(Color.white.opacity(0.25), lineWidth: 1)
                    )
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(white: 0.45))
                    .frame(width: 2.5, height: size * 0.34)
                    .offset(x: -size * 0.03, y: -3)
                    .rotationEffect(.degrees(isPlaying ? 18 : 6), anchor: .top)
                    .animation(.easeInOut(duration: 0.35), value: isPlaying)
            }
            .offset(x: -size * 0.04, y: size * 0.06)
        }
        .allowsHitTesting(false)
    }
}
