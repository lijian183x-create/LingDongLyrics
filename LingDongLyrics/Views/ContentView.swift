import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var coordinator: LyricsCoordinator

    @State private var showCarPlayBanner: Bool = true
    @State private var showCarPlayGuide: Bool = false
    @State private var showHelpGuide: Bool = false
    @State private var showSettings: Bool = false
    @State private var showSearchSheet: Bool = false
    @State private var showFullScreenLyrics: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()

            // Hidden 1x1 PiP sample buffer display host required by iOS AVPictureInPictureController
            PiPHostLayerView(displayLayer: coordinator.pipController.displayLayer)
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .allowsHitTesting(false)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    topHeaderBar

                    if showCarPlayBanner {
                        carPlayInfoBanner
                    }

                    if !coordinator.authManager.isAuthenticated {
                        spotifyConnectBanner
                    }

                    liveActivitySection

                    widgetSection

                    pipFloatingSection

                    Spacer(minLength: 108)
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
            }

            bottomMiniPlayerBar
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(coordinator)
        }
        .sheet(isPresented: $showSearchSheet) {
            LyricSearchSheet()
                .environmentObject(coordinator)
        }
        .sheet(isPresented: $showCarPlayGuide) {
            CarPlayGuideSheet()
        }
        .sheet(isPresented: $showHelpGuide) {
            HelpAndSetupGuideSheet(onOpenSettings: {
                showHelpGuide = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    showSettings = true
                }
            })
        }
        .fullScreenCover(isPresented: $showFullScreenLyrics) {
            FullScreenLyricsView()
                .environmentObject(coordinator)
        }
    }

    // MARK: - Top Floating Glass Pill + Title

    private var topHeaderBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer()
                HStack(spacing: 16) {
                    Button {
                        showSearchSheet = true
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                    }

                    Button {
                        showHelpGuide = true
                    } label: {
                        Image(systemName: "questionmark.circle.fill")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 30, height: 30)
                    }

                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(Color(white: 0.13))
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                        )
                )
            }

            HStack(alignment: .firstTextBaseline) {
                Text("灵动歌词")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)

                Spacer()

                if coordinator.authManager.isAuthenticated {
                    Label(coordinator.lyricsSource.rawValue, systemImage: "checkmark.seal.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color(red: 0.11, green: 0.84, blue: 0.48))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(Color(red: 0.11, green: 0.84, blue: 0.48).opacity(0.14))
                        )
                }
            }
        }
    }

    // MARK: - CarPlay Banner

    private var carPlayInfoBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)

            Text("点击了解如何在 CarPlay 上显示歌词。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showCarPlayBanner = false
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#2668B8"), Color(hex: "#1E5AA3")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            showCarPlayGuide = true
        }
    }

    // MARK: - Spotify Quick Connect Banner

    private var spotifyConnectBanner: some View {
        Button {
            showSettings = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.11, green: 0.84, blue: 0.48))
                        .frame(width: 34, height: 34)
                    Image(systemName: "music.note")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.black)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("连接你的 Spotify Premium 账号")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("手机 1 分钟配置 Client ID，实时获取简体中文双语歌词")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.65))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(white: 0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color(red: 0.11, green: 0.84, blue: 0.48).opacity(0.45), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Live Activity Section

    private var liveActivitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("实时活动")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)

                Text("双语免费")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#1A84FF"), Color(hex: "#005CE6")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )

                Spacer()

                Toggle("", isOn: Binding(
                    get: { coordinator.settings.liveActivityEnabled },
                    set: { coordinator.toggleLiveActivity($0) }
                ))
                .labelsHidden()
                .tint(Color(red: 0.11, green: 0.84, blue: 0.48))

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            Text("在灵动岛、锁屏界面、CarPlay、Apple Watch 上显示歌词")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.58))

            if let errorMsg = coordinator.liveActivityManager.lastError {
                Text(errorMsg)
                    .font(.system(size: 12))
                    .foregroundStyle(.orange)
            }

            LiveActivityPreviewCard(
                artworkImage: coordinator.artworkImage,
                compactLine: coordinator.compactIslandText,
                previousLine: coordinator.previousDisplayLine,
                currentOriginal: coordinator.currentPrimaryLine,
                currentTranslation: coordinator.currentSecondaryLine,
                nextOriginal: coordinator.nextPrimaryLine,
                nextTranslation: coordinator.nextSecondaryLine,
                primaryHex: coordinator.settings.preferAlbumGradient
                    ? coordinator.gradientPrimaryHex
                    : coordinator.settings.customGradientPrimaryHex,
                secondaryHex: coordinator.settings.preferAlbumGradient
                    ? coordinator.gradientSecondaryHex
                    : coordinator.settings.customGradientSecondaryHex,
                isLoading: coordinator.isFetchingLyrics,
                onRefresh: {
                    coordinator.syncNow(forceReloadLyrics: true)
                }
            )
            .padding(.top, 4)
        }
    }

    // MARK: - Vinyl Widget Section

    private var widgetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("小组件")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    showHelpGuide = true
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            Text("可在桌面、CarPlay、StandBy 等地方添加小组件")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.58))

            vinylWidgetPreviewCard
                .padding(.top, 2)
        }
    }

    private var vinylWidgetPreviewCard: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(coordinator.currentTrack.displaySubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)

                Spacer(minLength: 2)

                Text(coordinator.currentPrimaryLine)
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)

                if !coordinator.currentSecondaryLine.isEmpty {
                    Text(coordinator.currentSecondaryLine)
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(2)
                }

                if !coordinator.nextPrimaryLine.isEmpty {
                    Text(coordinator.nextPrimaryLine)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(2)
                        .padding(.top, 2)
                }

                Spacer(minLength: 6)

                HStack(spacing: 22) {
                    Button {
                        coordinator.previousTrack()
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white)
                    }

                    Button {
                        coordinator.togglePlayPause()
                    } label: {
                        Image(systemName: coordinator.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.white)
                    }

                    Button {
                        coordinator.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VinylDiscView(
                artworkImage: coordinator.artworkImage,
                isPlaying: coordinator.isPlaying,
                size: 132
            )
        }
        .padding(18)
        .frame(minHeight: 192)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color(white: 0.085))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        )
    }

    // MARK: - PiP Floating Lyrics Card (Extra SideStore-friendly feature)

    private var pipFloatingSection: some View {
        Button {
            coordinator.pipController.togglePiP()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.purple.opacity(0.24))
                        .frame(width: 42, height: 42)
                    Image(systemName: "pip.enter")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color(hex: "#D694FF"))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(coordinator.pipController.isPiPActive ? "画中画悬浮歌词运行中" : "画中画悬浮双语歌词")
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("切回 Spotify 或刷其他 App 时，置顶悬浮查看中英双语歌词")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.56))
                }

                Spacer()

                Text(coordinator.pipController.isPiPActive ? "关闭" : "开启")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(coordinator.pipController.isPiPActive ? Color.red.opacity(0.75) : Color.white.opacity(0.14))
                    )
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(white: 0.085))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Floating Mini Player Bar

    private var bottomMiniPlayerBar: some View {
        HStack(spacing: 12) {
            Group {
                if let img = coordinator.artworkImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color(white: 0.22)
                        Image(systemName: "music.note")
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(coordinator.currentTrack.displaySubtitle)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text("点击查看完整歌词")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 14) {
                Button {
                    coordinator.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white)
                }

                Button {
                    coordinator.togglePlayPause()
                } label: {
                    Image(systemName: coordinator.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.white)
                }

                Button {
                    coordinator.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white)
                }

                Button {
                    if !coordinator.authManager.isAuthenticated {
                        showSettings = true
                    } else if let url = URL(string: "spotify://") {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .fill(coordinator.authManager.isAuthenticated
                                  ? Color(red: 0.11, green: 0.84, blue: 0.48)
                                  : Color(white: 0.30))
                            .frame(width: 26, height: 26)
                        Image(systemName: "dot.radiowaves.up.forward")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.black)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.65), radius: 14, y: 6)
        .contentShape(Rectangle())
        .onTapGesture {
            showFullScreenLyrics = true
        }
    }
}
