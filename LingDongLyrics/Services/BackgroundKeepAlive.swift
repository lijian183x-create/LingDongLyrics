import AVFoundation
import Foundation

/// Plays an inaudible silent PCM loop mixed with other audio (.mixWithOthers)
/// so the app stays alive in the background to keep Spotify Live Activities synced
/// without ever interrupting or ducking Spotify playback.
final class BackgroundKeepAlive: NSObject {
    static let shared = BackgroundKeepAlive()

    private var player: AVAudioPlayer?
    private(set) var isRunning = false

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption(_:)),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }

    func start() {
        guard !isRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let wavData = Self.makeSilentWAVData(durationSeconds: 1, sampleRate: 8000)
            let audioPlayer = try AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue)
            audioPlayer.numberOfLoops = -1
            audioPlayer.volume = 0.0001
            audioPlayer.prepareToPlay()
            audioPlayer.play()

            self.player = audioPlayer
            self.isRunning = true
        } catch {
            self.isRunning = false
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isRunning = false
    }

    @objc private func handleInterruption(_ notification: Notification) {
        guard isRunning,
              let info = notification.userInfo,
              let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        if type == .ended {
            try? AVAudioSession.sharedInstance().setActive(true)
            player?.play()
        }
    }

    private static func makeSilentWAVData(durationSeconds: Int, sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let numSamples = durationSeconds * sampleRate
        let subchunk2Size = UInt32(numSamples * Int(numChannels) * Int(bitsPerSample / 8))
        let chunkSize = 36 + subchunk2Size
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)

        var data = Data()
        data.append(contentsOf: "RIFF".utf8)
        data.append(littleEndian: chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.append(littleEndian: UInt32(16))
        data.append(littleEndian: UInt16(1))
        data.append(littleEndian: numChannels)
        data.append(littleEndian: UInt32(sampleRate))
        data.append(littleEndian: byteRate)
        data.append(littleEndian: blockAlign)
        data.append(littleEndian: bitsPerSample)
        data.append(contentsOf: "data".utf8)
        data.append(littleEndian: subchunk2Size)
        data.append(Data(count: Int(subchunk2Size)))
        return data
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }
}
