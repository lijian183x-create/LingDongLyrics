import SwiftUI

struct FullScreenLyricsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var coordinator: LyricsCoordinator

    @State private var showOffsetAdjuster: Bool = false
    @State private var showManualSearch: Bool = false

    var body: some View {
        ZStack {
            ambientBackground

            VStack(spacing: 0) {
                topBar

                lyricsScrollArea

                if showOffsetAdjuster {
                    offsetAdjustBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                bottomControlsBar
            }
        }
        .sheet(isPresented: $showManualSearch) {
            LyricSearchSheet()
                .environmentObject(coordinator)
        }
    }

    private var ambientBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: coordinator.gradientPrimaryHex),
                    Color(hex: coordinator.gradientSecondaryHex),
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if let artwork = coordinator.artworkImage {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 56)
                    .opacity(0.35)
                    .ignoresSafeArea()
            }

            Color.black.opacity(0.35).ignoresSafeArea()
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Group {
                if let artwork = coordinator.artworkImage {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color.white.opacity(0.15)
                        Image(systemName: "music.note")
                            .foregroundStyle(.white)
                    }
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(coordinator.currentTrack.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(coordinator.currentTrack.artist) · \(coordinator.lyricsSource.rawValue)")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }

            Spacer()

            Button {
                showManualSearch = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.white.opacity(0.14)))
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.white.opacity(0.14)))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    private var lyricsScrollArea: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                if coordinator.lyrics.isEmpty {
                    VStack(spacing: 14) {
                        Spacer(minLength: 120)
                        if coordinator.isFetchingLyrics {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(1.2)
                            Text("正在搜索匹配中文双语歌词...")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8))
                        } else {
                            Image(systemName: "text.quote")
                                .font(.system(size: 40))
                                .foregroundStyle(.white.opacity(0.45))
                            Text("暂未匹配到同步歌词")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                            Button("手动搜索网易云 / QQ 音乐歌词") {
                                showManualSearch = true
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(.white))
                        }
                        Spacer(minLength: 120)
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        Spacer().frame(height: 60)

                        ForEach(Array(coordinator.lyrics.enumerated()), id: \.element.id) { index, line in
                            let isActive = (index == coordinator.activeLineIndex)
                            Button {
                                coordinator.seek(to: line.time)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    if coordinator.settings.displayMode == .chineseOnly {
                                        Text(line.translation?.isEmpty == false ? line.translation! : line.original)
                                            .font(.system(size: isActive ? 26 : 21, weight: .bold))
                                            .foregroundStyle(.white.opacity(isActive ? 1.0 : 0.36))
                                    } else {
                                        Text(line.original)
                                            .font(.system(size: isActive ? 25 : 20, weight: .bold))
                                            .foregroundStyle(.white.opacity(isActive ? 1.0 : 0.36))

                                        if coordinator.settings.displayMode == .bilingual,
                                           let translation = line.translation,
                                           !translation.isEmpty {
                                            Text(translation)
                                                .font(.system(size: isActive ? 19 : 15.5, weight: .semibold))
                                                .foregroundStyle(.white.opacity(isActive ? 0.90 : 0.28))
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
                                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isActive)
                            }
                            .buttonStyle(.plain)
                            .id(index)
                        }

                        Spacer().frame(height: 160)
                    }
                    .padding(.horizontal, 24)
                }
            }
            .onChange(of: coordinator.activeLineIndex) { _, newIndex in
                guard newIndex >= 0 && newIndex < coordinator.lyrics.count else { return }
                withAnimation(.easeInOut(duration: 0.4)) {
                    proxy.scrollTo(newIndex, anchor: .center)
                }
            }
        }
    }

    private var offsetAdjustBar: some View {
        VStack(spacing: 8) {
            HStack {
                Text("歌词时间轴微调")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text(String(format: "%+.1f 秒", coordinator.settings.lyricOffsetSeconds))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                Button("归零") {
                    coordinator.settings.lyricOffsetSeconds = 0
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.18)))
            }
            Slider(value: $coordinator.settings.lyricOffsetSeconds, in: -5.0...5.0, step: 0.2)
                .tint(.white)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.42))
    }

    private var bottomControlsBar: some View {
        VStack(spacing: 14) {
            // Progress bar
            let durationSec = max(1, Double(coordinator.currentTrack.durationMs) / 1000.0)
            VStack(spacing: 4) {
                ProgressView(value: min(coordinator.progressSeconds, durationSec), total: durationSec)
                    .tint(.white)
                HStack {
                    Text(formatTime(coordinator.progressSeconds))
                    Spacer()
                    Text(formatTime(durationSec))
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.6))
            }

            // Playback controls
            HStack(spacing: 42) {
                Button {
                    coordinator.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(.white)
                }

                Button {
                    coordinator.togglePlayPause()
                } label: {
                    Image(systemName: coordinator.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.white)
                }

                Button {
                    coordinator.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(.white)
                }
            }

            // Quick utility pills
            HStack(spacing: 10) {
                utilityPill(
                    icon: "clock.arrow.2.circlepath",
                    title: "调轴",
                    active: showOffsetAdjuster
                ) {
                    withAnimation { showOffsetAdjuster.toggle() }
                }

                utilityPill(
                    icon: "character.book.closed",
                    title: "补译中文",
                    active: false
                ) {
                    coordinator.retranslateCurrentLyrics()
                }

                utilityPill(
                    icon: "pip.enter",
                    title: coordinator.pipController.isPiPActive ? "关悬浮" : "悬浮歌词",
                    active: coordinator.pipController.isPiPActive
                ) {
                    coordinator.pipController.togglePiP()
                }

                utilityPill(
                    icon: "music.note.list",
                    title: "换源",
                    active: false
                ) {
                    showManualSearch = true
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 10)
        .padding(.bottom, 22)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.65)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private func utilityPill(icon: String, title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(active ? .black : .white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(active ? Color.white : Color.white.opacity(0.14))
            )
        }
        .buttonStyle(.plain)
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
