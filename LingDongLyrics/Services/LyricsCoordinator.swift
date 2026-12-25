import Combine
import Foundation
import SwiftUI
import UIKit
import WidgetKit

@MainActor
final class LyricsCoordinator: ObservableObject {
    @Published var currentTrack: TrackInfo
    @Published var artworkImage: UIImage?
    @Published var isPlaying: Bool = false
    @Published var progressSeconds: TimeInterval = 0
    @Published var lyrics: [LyricLine] = []
    @Published var activeLineIndex: Int = -1
    @Published var lyricsSource: LyricsSource = .demo
    @Published var isFetchingLyrics: Bool = false
    @Published var statusMessage: String = "连接 Spotify 后将自动同步中文歌词"
    @Published var gradientPrimaryHex: String = "#A83B4A"
    @Published var gradientSecondaryHex: String = "#5E2678"
    @Published var settings: AppSettings {
        didSet {
            SharedStorage.saveSettings(settings)
            handleSettingsChanged(from: oldValue, to: settings)
        }
    }

    let authManager = SpotifyAuthManager()
    let liveActivityManager = LiveActivityManager()
    let pipController = PiPLyricsController()

    private lazy var spotifyAPI = SpotifyAPIService(authManager: authManager)
    private let lyricsEngine = LyricsEngine()

    private var pollTask: Task<Void, Never>?
    private var tickTask: Task<Void, Never>?
    private var lyricFetchTask: Task<Void, Never>?

    private var lastSyncedProgress: TimeInterval = 0
    private var lastSyncTimestamp: Date = Date()
    private var lastLoadedTrackID: String?
    private var artworkVersion: Int = 0
    private var lastWidgetReloadAt: Date = .distantPast
    private var rateLimitUntil: Date = .distantPast

    init() {
        let savedSettings = SharedStorage.loadSettings()
        self.settings = savedSettings
        self.currentTrack = Self.demoTrack
        self.lyrics = Self.demoLyrics
        self.activeLineIndex = 1
        self.progressSeconds = 12.0
        self.gradientPrimaryHex = savedSettings.customGradientPrimaryHex
        self.gradientSecondaryHex = savedSettings.customGradientSecondaryHex

        pipController.configureCallbacks(
            onTogglePlayPause: { [weak self] in self?.togglePlayPause() },
            onSkipTrack: { [weak self] forward in
                if forward { self?.nextTrack() } else { self?.previousTrack() }
            }
        )

        registerDarwinNotificationObserver()
        startLoops()

        if liveActivityManager.isActive {
            settings.liveActivityEnabled = true
            if settings.backgroundKeepAliveEnabled {
                BackgroundKeepAlive.shared.start()
            }
        }
    }

    // MARK: - Current Display Lines

    var previousDisplayLine: String {
        guard activeLineIndex > 0, activeLineIndex - 1 < lyrics.count else { return "" }
        let line = lyrics[activeLineIndex - 1]
        if let trans = line.translation, !trans.isEmpty {
            return trans
        }
        return line.original
    }

    var currentPrimaryLine: String {
        guard activeLineIndex >= 0, activeLineIndex < lyrics.count else {
            if isFetchingLyrics { return "正在匹配中文歌词..." }
            return currentTrack.title
        }
        let line = lyrics[activeLineIndex]
        switch settings.displayMode {
        case .bilingual, .originalOnly:
            return line.original
        case .chineseOnly:
            return line.translation?.isEmpty == false ? line.translation! : line.original
        }
    }

    var currentSecondaryLine: String {
        guard activeLineIndex >= 0, activeLineIndex < lyrics.count else {
            if isFetchingLyrics { return "网易云 / QQ 音乐 / LRCLIB" }
            return authManager.isAuthenticated ? currentTrack.artist : "请在设置中登录 Spotify"
        }
        let line = lyrics[activeLineIndex]
        switch settings.displayMode {
        case .bilingual:
            return line.translation ?? ""
        case .chineseOnly, .originalOnly:
            return ""
        }
    }

    var nextPrimaryLine: String {
        let nextIdx = activeLineIndex + 1
        guard nextIdx >= 0, nextIdx < lyrics.count else { return "" }
        let line = lyrics[nextIdx]
        switch settings.displayMode {
        case .bilingual, .originalOnly:
            return line.original
        case .chineseOnly:
            return line.translation?.isEmpty == false ? line.translation! : line.original
        }
    }

    var nextSecondaryLine: String {
        let nextIdx = activeLineIndex + 1
        guard nextIdx >= 0, nextIdx < lyrics.count else { return "" }
        let line = lyrics[nextIdx]
        switch settings.displayMode {
        case .bilingual:
            return line.translation ?? ""
        case .chineseOnly, .originalOnly:
            return ""
        }
    }

    var compactIslandText: String {
        switch settings.dynamicIslandMode {
        case .chinesePreferred:
            if !currentSecondaryLine.isEmpty { return currentSecondaryLine }
            return currentPrimaryLine
        case .originalPreferred:
            return currentPrimaryLine
        }
    }

    // MARK: - Controls & Actions

    func syncNow(forceReloadLyrics: Bool = false) {
        Task {
            await pollSpotifyOnce(forceReloadLyrics: forceReloadLyrics)
        }
    }

    func toggleLiveActivity(_ enabled: Bool) {
        settings.liveActivityEnabled = enabled
        if enabled {
            if settings.backgroundKeepAliveEnabled {
                BackgroundKeepAlive.shared.start()
            }
            liveActivityManager.start(with: makeActivityState())
            pushSnapshotToWidget(reloadImmediately: true)
        } else {
            liveActivityManager.stopAll()
            BackgroundKeepAlive.shared.stop()
        }
    }

    func togglePlayPause() {
        guard authManager.isAuthenticated else {
            isPlaying.toggle()
            return
        }
        let targetPlaying = !isPlaying
        isPlaying = targetPlaying
        lastSyncTimestamp = Date()
        lastSyncedProgress = progressSeconds
        updateLiveOutputs(forceWidget: true)

        Task {
            do {
                if targetPlaying {
                    try await spotifyAPI.play()
                } else {
                    try await spotifyAPI.pause()
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
                await pollSpotifyOnce(forceReloadLyrics: false)
            } catch {
                statusMessage = "播放控制失败：\(error.localizedDescription)"
            }
        }
    }

    func nextTrack() {
        guard authManager.isAuthenticated else { return }
        Task {
            try? await spotifyAPI.nextTrack()
            try? await Task.sleep(nanoseconds: 700_000_000)
            await pollSpotifyOnce(forceReloadLyrics: false)
        }
    }

    func previousTrack() {
        guard authManager.isAuthenticated else { return }
        Task {
            try? await spotifyAPI.previousTrack()
            try? await Task.sleep(nanoseconds: 700_000_000)
            await pollSpotifyOnce(forceReloadLyrics: false)
        }
    }

    func seek(to seconds: TimeInterval) {
        progressSeconds = max(0, seconds)
        lastSyncedProgress = progressSeconds
        lastSyncTimestamp = Date()
        recomputeActiveLine(forceLiveUpdate: true)

        guard authManager.isAuthenticated else { return }
        Task {
            try? await spotifyAPI.seek(positionMs: Int(seconds * 1000))
        }
    }

    func searchLyricCandidates(query: String) async -> [LyricSearchCandidate] {
        await lyricsEngine.searchCandidates(query: query)
    }

    func applyManualCandidate(_ candidate: LyricSearchCandidate) {
        isFetchingLyrics = true
        statusMessage = "正在加载 \(candidate.source.rawValue) 歌词..."
        lyricFetchTask?.cancel()
        lyricFetchTask = Task {
            if let result = await lyricsEngine.loadLyrics(
                for: candidate,
                convertToSimplified: settings.convertToSimplifiedChinese,
                autoTranslate: settings.autoTranslateMissingChinese
            ) {
                self.lyrics = result.lines
                self.lyricsSource = result.source
                self.statusMessage = "已切换：\(result.source.rawValue)"
                self.recomputeActiveLine(forceLiveUpdate: true)
                self.pushSnapshotToWidget(reloadImmediately: true)
            } else {
                self.statusMessage = "所选条目暂无同步时间轴歌词"
            }
            self.isFetchingLyrics = false
        }
    }

    func retranslateCurrentLyrics() {
        guard !lyrics.isEmpty else { return }
        isFetchingLyrics = true
        statusMessage = "正在生成简体中文翻译..."
        Task {
            let translated = await lyricsEngine.attachAutoTranslation(
                lines: lyrics,
                convertToSimplified: settings.convertToSimplifiedChinese
            )
            self.lyrics = translated
            self.statusMessage = "已补充中文翻译"
            self.isFetchingLyrics = false
            self.recomputeActiveLine(forceLiveUpdate: true)
            self.pushSnapshotToWidget(reloadImmediately: true)
        }
    }

    // MARK: - Internal Loops

    private func startLoops() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                if self.authManager.isAuthenticated {
                    await self.pollSpotifyOnce(forceReloadLyrics: false)
                }
                let sleepSeconds: UInt64 = self.isPlaying ? 4 : 8
                try? await Task.sleep(nanoseconds: sleepSeconds * 1_000_000_000)
            }
        }

        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                if self.isPlaying {
                    let elapsed = Date().timeIntervalSince(self.lastSyncTimestamp)
                    let maxSec = max(1, Double(self.currentTrack.durationMs) / 1000.0)
                    let nextProgress = min(self.lastSyncedProgress + elapsed, maxSec)
                    self.progressSeconds = nextProgress
                    self.recomputeActiveLine(forceLiveUpdate: false)
                }
                try? await Task.sleep(nanoseconds: 220_000_000)
            }
        }
    }

    private func pollSpotifyOnce(forceReloadLyrics: Bool) async {
        guard authManager.isAuthenticated else { return }
        if Date() < rateLimitUntil { return }

        do {
            guard let state = try await spotifyAPI.fetchCurrentPlayback() else {
                isPlaying = false
                statusMessage = "Spotify 当前未在播放歌曲"
                updateLiveOutputs(forceWidget: false)
                return
            }

            let trackChanged = (state.track.id != lastLoadedTrackID)
            currentTrack = state.track
            isPlaying = state.isPlaying
            lastSyncedProgress = Double(state.progressMs) / 1000.0
            lastSyncTimestamp = state.fetchedAt
            progressSeconds = lastSyncedProgress

            if trackChanged || forceReloadLyrics {
                lastLoadedTrackID = state.track.id
                loadArtwork(from: state.track.artworkURL)
                loadLyrics(for: state.track)
            } else {
                recomputeActiveLine(forceLiveUpdate: false)
            }
        } catch let error as SpotifyError {
            if case .rateLimited(let retryAfter) = error {
                rateLimitUntil = Date().addingTimeInterval(retryAfter)
            }
            statusMessage = error.localizedDescription
        } catch {
            statusMessage = "同步异常：\(error.localizedDescription)"
        }
    }

    private func loadLyrics(for track: TrackInfo) {
        lyricFetchTask?.cancel()
        isFetchingLyrics = true
        statusMessage = "正在匹配《\(track.title)》中文歌词..."
        lyrics = []
        activeLineIndex = -1
        updateLiveOutputs(forceWidget: true)

        lyricFetchTask = Task { [weak self] in
            guard let self else { return }
            let result = await self.lyricsEngine.fetchBestLyrics(
                for: track,
                convertToSimplified: self.settings.convertToSimplifiedChinese,
                autoTranslate: self.settings.autoTranslateMissingChinese
            )
            guard !Task.isCancelled else { return }

            self.isFetchingLyrics = false
            if let result {
                self.lyrics = result.lines
                self.lyricsSource = result.source
                self.statusMessage = "歌词来源：\(result.source.rawValue)"
            } else {
                self.lyrics = []
                self.statusMessage = "未找到同步歌词，可点右上角手动搜歌"
            }
            self.recomputeActiveLine(forceLiveUpdate: true)
            self.pushSnapshotToWidget(reloadImmediately: true)
        }
    }

    private func loadArtwork(from urlString: String?) {
        guard let urlString, let url = URL(string: urlString) else { return }
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data) else {
                return
            }
            self.artworkImage = image
            self.artworkVersion = SharedStorage.saveArtwork(image)
            if self.settings.preferAlbumGradient {
                let colors = LiveActivityManager.extractGradientHex(from: image)
                self.gradientPrimaryHex = colors.primary
                self.gradientSecondaryHex = colors.secondary
            }
            self.updateLiveOutputs(forceWidget: true)
        }
    }

    private func recomputeActiveLine(forceLiveUpdate: Bool) {
        let effectiveTime = progressSeconds + settings.lyricOffsetSeconds
        let newIndex = LRCParser.activeLineIndex(in: lyrics, at: effectiveTime)
        if newIndex != activeLineIndex || forceLiveUpdate {
            activeLineIndex = newIndex
            updateLiveOutputs(forceWidget: forceLiveUpdate)
        }
    }

    private func updateLiveOutputs(forceWidget: Bool) {
        let activityState = makeActivityState()
        if settings.liveActivityEnabled {
            liveActivityManager.update(with: activityState, force: forceWidget)
        }

        pipController.updateLyric(
            header: currentTrack.displaySubtitle,
            primary: currentPrimaryLine,
            secondary: currentSecondaryLine,
            isPlaying: isPlaying
        )

        let shouldReloadWidget = forceWidget || Date().timeIntervalSince(lastWidgetReloadAt) > 12
        pushSnapshotToWidget(reloadImmediately: shouldReloadWidget)
    }

    private func makeActivityState() -> LyricsActivityAttributes.ContentState {
        LyricsActivityAttributes.ContentState(
            trackTitle: currentTrack.title,
            artistName: currentTrack.artist,
            isPlaying: isPlaying,
            previousLine: previousDisplayLine,
            currentOriginal: currentPrimaryLine,
            currentTranslation: currentSecondaryLine,
            nextOriginal: nextPrimaryLine,
            nextTranslation: nextSecondaryLine,
            compactLine: compactIslandText,
            primaryHex: settings.preferAlbumGradient ? gradientPrimaryHex : settings.customGradientPrimaryHex,
            secondaryHex: settings.preferAlbumGradient ? gradientSecondaryHex : settings.customGradientSecondaryHex,
            artworkVersion: artworkVersion
        )
    }

    private func pushSnapshotToWidget(reloadImmediately: Bool) {
        var upcoming: [SharedTimedLyric] = []
        if isPlaying && !lyrics.isEmpty {
            let startIdx = max(0, activeLineIndex + 1)
            let endIdx = min(lyrics.count, startIdx + 24)
            let effectiveNow = progressSeconds + settings.lyricOffsetSeconds
            for idx in startIdx..<endIdx {
                let delta = lyrics[idx].time - effectiveNow
                guard delta > 0.2 && delta < 180 else { continue }
                let prevText: String = idx > 0
                    ? (lyrics[idx - 1].translation ?? lyrics[idx - 1].original)
                    : ""
                let curr = lyrics[idx]
                let next = (idx + 1 < lyrics.count) ? lyrics[idx + 1] : nil

                let currPrim = settings.displayMode == .chineseOnly
                    ? (curr.translation ?? curr.original)
                    : curr.original
                let currSec = settings.displayMode == .bilingual ? (curr.translation ?? "") : ""
                let nextPrim: String
                let nextSec: String
                if let next {
                    nextPrim = settings.displayMode == .chineseOnly
                        ? (next.translation ?? next.original)
                        : next.original
                    nextSec = settings.displayMode == .bilingual ? (next.translation ?? "") : ""
                } else {
                    nextPrim = ""
                    nextSec = ""
                }

                upcoming.append(
                    SharedTimedLyric(
                        offsetFromSync: delta,
                        previousLine: prevText,
                        currentOriginal: currPrim,
                        currentTranslation: currSec,
                        nextOriginal: nextPrim,
                        nextTranslation: nextSec
                    )
                )
            }
        }

        let snapshot = SharedPlaybackSnapshot(
            trackTitle: currentTrack.title,
            artistName: currentTrack.artist,
            isPlaying: isPlaying,
            syncDate: Date(),
            primaryHex: settings.preferAlbumGradient ? gradientPrimaryHex : settings.customGradientPrimaryHex,
            secondaryHex: settings.preferAlbumGradient ? gradientSecondaryHex : settings.customGradientSecondaryHex,
            previousLine: previousDisplayLine,
            currentOriginal: currentPrimaryLine,
            currentTranslation: currentSecondaryLine,
            nextOriginal: nextPrimaryLine,
            nextTranslation: nextSecondaryLine,
            upcomingLines: upcoming,
            sourceName: lyricsSource.rawValue,
            artworkVersion: artworkVersion
        )
        SharedStorage.saveSnapshot(snapshot)

        if reloadImmediately {
            lastWidgetReloadAt = Date()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func handleSettingsChanged(from old: AppSettings, to new: AppSettings) {
        if !new.preferAlbumGradient {
            gradientPrimaryHex = new.customGradientPrimaryHex
            gradientSecondaryHex = new.customGradientSecondaryHex
        }
        if new.liveActivityEnabled && new.backgroundKeepAliveEnabled {
            BackgroundKeepAlive.shared.start()
        } else if !new.backgroundKeepAliveEnabled || !new.liveActivityEnabled {
            BackgroundKeepAlive.shared.stop()
        }
        if old.convertToSimplifiedChinese != new.convertToSimplifiedChinese && authManager.isAuthenticated {
            loadLyrics(for: currentTrack)
        } else {
            recomputeActiveLine(forceLiveUpdate: true)
        }
    }

    private func registerDarwinNotificationObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let coord = Unmanaged<LyricsCoordinator>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    coord.syncNow(forceReloadLyrics: false)
                }
            },
            SharedStorage.darwinSyncNotificationName as CFString,
            nil,
            .deliverImmediately
        )
    }

    // MARK: - Demo Preview Track (shown before first Spotify login)

    static let demoTrack = TrackInfo(
        id: "demo-people-pt2",
        title: "People Pt.2 (feat. IU)",
        artist: "Agust D",
        album: "D-DAY",
        durationMs: 213_000,
        artworkURL: nil
    )

    static let demoLyrics: [LyricLine] = [
        LyricLine(time: 0, original: "Not the time yet", translation: "现在时间未到"),
        LyricLine(time: 8, original: "Right here to go", translation: "此时此刻准备启程"),
        LyricLine(time: 16, original: "Nobody doesn't know anymore", translation: "无人不知"),
        LyricLine(time: 24, original: "So time is yet now", translation: "所以此刻恰逢其时"),
        LyricLine(time: 32, original: "People are always changing", translation: "人们总是在不断变化")
    ]
}
