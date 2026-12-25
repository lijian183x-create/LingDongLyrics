import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var coordinator: LyricsCoordinator

    @State private var clientIDInput: String = ""
    @State private var copiedRedirectHint: Bool = false

    private let gradientPresets: [(name: String, primary: String, secondary: String)] = [
        ("玫瑰紫（经典）", "#A83B4A", "#5E2678"),
        ("极光青蓝", "#1F6D8C", "#25347A"),
        ("落日琥珀", "#B85A34", "#6B2449"),
        ("深邃墨绿", "#1A6B4F", "#122C38"),
        ("暗夜炭灰", "#2D2E36", "#16171C")
    ]

    var body: some View {
        NavigationStack {
            Form {
                spotifyAccountSection
                lyricsPreferenceSection
                liveActivityPreferenceSection
                gradientThemeSection
                sideStoreDiagnosticSection
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        coordinator.authManager.saveClientID(clientIDInput)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                clientIDInput = coordinator.authManager.clientID
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Spotify Section

    private var spotifyAccountSection: some View {
        Section {
            HStack {
                Label("连接状态", systemImage: "music.note.house.fill")
                Spacer()
                Text(coordinator.authManager.isAuthenticated ? "已连接 Spotify" : "未连接")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(coordinator.authManager.isAuthenticated ? .green : .orange)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Spotify Client ID（Premium 账号创建）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("粘贴 32 位 Client ID", text: $clientIDInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                    .onChange(of: clientIDInput) { _, newValue in
                        coordinator.authManager.saveClientID(newValue)
                    }
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("回调地址 (Redirect URI)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(SpotifyAuthManager.redirectURI)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(.primary)
                }
                Spacer()
                Button(copiedRedirectHint ? "已复制" : "复制") {
                    UIPasteboard.general.string = SpotifyAuthManager.redirectURI
                    copiedRedirectHint = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        copiedRedirectHint = false
                    }
                }
                .buttonStyle(.bordered)
                .tint(.green)
            }

            Button {
                if let url = URL(string: "https://developer.spotify.com/dashboard") {
                    UIApplication.shared.open(url)
                }
            } label: {
                Label("打开 Spotify 开发者后台创建 Client ID", systemImage: "safari")
            }

            if coordinator.authManager.isAuthenticated {
                Button {
                    coordinator.syncNow(forceReloadLyrics: true)
                } label: {
                    Label("立即刷新正在播放的歌曲与歌词", systemImage: "arrow.clockwise")
                }

                Button(role: .destructive) {
                    coordinator.authManager.logout()
                } label: {
                    Label("退出 Spotify 登录", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } else {
                Button {
                    coordinator.authManager.saveClientID(clientIDInput)
                    coordinator.authManager.startLogin()
                } label: {
                    HStack {
                        Spacer()
                        if coordinator.authManager.isAuthenticating {
                            ProgressView().tint(.black)
                        } else {
                            Label("授权登录 Spotify", systemImage: "checkmark.shield.fill")
                                .font(.headline)
                        }
                        Spacer()
                    }
                    .foregroundStyle(.black)
                    .padding(.vertical, 6)
                }
                .listRowBackground(Color(red: 0.11, green: 0.84, blue: 0.48))
                .disabled(clientIDInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if let err = coordinator.authManager.authError {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Spotify Premium 连接")
        } footer: {
            Text("步骤：打开 Spotify 开发者后台 → Create app → Redirect URIs 填入 lingdonglyrics://callback → 勾选 Web API → 复制 Client ID 粘贴到上方并点击授权登录。")
        }
    }

    // MARK: - Lyrics Section

    private var lyricsPreferenceSection: some View {
        Section("中文歌词与翻译") {
            Picker("显示模式", selection: $coordinator.settings.displayMode) {
                ForEach(LyricDisplayMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }

            Toggle("自动转换为简体中文", isOn: $coordinator.settings.convertToSimplifiedChinese)
            Toggle("无中文译文时自动翻译", isOn: $coordinator.settings.autoTranslateMissingChinese)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("歌词时间轴微调")
                    Spacer()
                    Text(String(format: "%+.1f 秒", coordinator.settings.lyricOffsetSeconds))
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Slider(value: $coordinator.settings.lyricOffsetSeconds, in: -5.0...5.0, step: 0.2)
            }
        }
    }

    // MARK: - Live Activity Section

    private var liveActivityPreferenceSection: some View {
        Section {
            Picker("灵动岛紧凑模式显示", selection: $coordinator.settings.dynamicIslandMode) {
                ForEach(DynamicIslandTextMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }

            Toggle("后台静默保活（推荐开启）", isOn: $coordinator.settings.backgroundKeepAliveEnabled)
        } header: {
            Text("灵动岛与后台同步")
        } footer: {
            Text("开启后台保活后，使用混音模式静默运行，不会打断或压低 Spotify 音乐音量，锁屏和切回 Spotify 后歌词仍可逐行实时滚动。")
        }
    }

    // MARK: - Gradient Theme Section

    private var gradientThemeSection: some View {
        Section("锁屏与灵动岛卡片配色") {
            Toggle("自动提取专辑封面渐变色", isOn: $coordinator.settings.preferAlbumGradient)

            if !coordinator.settings.preferAlbumGradient {
                ForEach(gradientPresets, id: \.name) { preset in
                    Button {
                        coordinator.settings.customGradientPrimaryHex = preset.primary
                        coordinator.settings.customGradientSecondaryHex = preset.secondary
                    } label: {
                        HStack {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: preset.primary), Color(hex: preset.secondary)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: 34, height: 22)
                            Text(preset.name)
                                .foregroundStyle(.white)
                            Spacer()
                            if coordinator.settings.customGradientPrimaryHex == preset.primary {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - SideStore Diagnostics

    private var sideStoreDiagnosticSection: some View {
        Section {
            HStack {
                Text("App Group 共享容器")
                Spacer()
                Text(SharedStorage.resolvedAppGroupID != nil ? "正常" : "降级模式")
                    .foregroundStyle(SharedStorage.resolvedAppGroupID != nil ? .green : .orange)
            }
            HStack {
                Text("实时活动系统权限")
                Spacer()
                Text(coordinator.liveActivityManager.areActivitiesEnabled ? "已允许" : "未开启")
                    .foregroundStyle(coordinator.liveActivityManager.areActivitiesEnabled ? .green : .orange)
            }
            HStack {
                Text("当前同步状态")
                Spacer()
                Text(coordinator.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } header: {
            Text("SideStore 运行状态")
        } footer: {
            Text("提示：使用 SideStore 签名安装时，若弹出是否保留 App Extensions（小组件扩展），请务必选择保留（Keep Extensions），以启用灵动岛实时活动与桌面黑胶小组件。")
        }
    }
}
