import AVFoundation
import AVKit
import CoreMedia
import CoreVideo
import Foundation
import SwiftUI
import UIKit

@MainActor
final class PiPLyricsController: NSObject, ObservableObject {
    @Published private(set) var isPiPActive: Bool = false
    @Published private(set) var isSupported: Bool = AVPictureInPictureController.isPictureInPictureSupported()

    let displayLayer = AVSampleBufferDisplayLayer()
    private var pipController: AVPictureInPictureController?
    private var currentPrimary: String = "灵动歌词"
    private var currentSecondary: String = "画中画悬浮双语歌词已就绪"
    private var currentHeader: String = "Spotify"
    private var isPlaying: Bool = true
    private var onTogglePlayPause: (() -> Void)?
    private var onSkipTrack: ((Bool) -> Void)?

    private let renderSize = CGSize(width: 680, height: 220)

    override init() {
        super.init()
        displayLayer.videoGravity = .resizeAspect
        setupController()
    }

    func configureCallbacks(
        onTogglePlayPause: @escaping () -> Void,
        onSkipTrack: @escaping (Bool) -> Void
    ) {
        self.onTogglePlayPause = onTogglePlayPause
        self.onSkipTrack = onSkipTrack
    }

    private func setupController() {
        guard AVPictureInPictureController.isPictureInPictureSupported() else { return }
        let contentSource = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: displayLayer,
            playbackDelegate: self
        )
        let controller = AVPictureInPictureController(contentSource: contentSource)
        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = false
        self.pipController = controller
    }

    func togglePiP() {
        guard let pipController else { return }
        if pipController.isPictureInPictureActive {
            pipController.stopPictureInPicture()
        } else {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            renderCurrentFrame()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                self?.pipController?.startPictureInPicture()
            }
        }
    }

    func stopPiP() {
        pipController?.stopPictureInPicture()
    }

    func updateLyric(header: String, primary: String, secondary: String, isPlaying: Bool) {
        let changed = (header != currentHeader)
            || (primary != currentPrimary)
            || (secondary != currentSecondary)
            || (isPlaying != self.isPlaying)
        currentHeader = header
        currentPrimary = primary
        currentSecondary = secondary
        self.isPlaying = isPlaying

        if changed || isPiPActive {
            renderCurrentFrame()
            pipController?.invalidatePlaybackState()
        }
    }

    func renderCurrentFrame() {
        guard let pixelBuffer = makePixelBuffer() else { return }
        guard let sampleBuffer = makeSampleBuffer(from: pixelBuffer) else { return }
        displayLayer.sampleBufferRenderer.flush()
        displayLayer.sampleBufferRenderer.enqueue(sampleBuffer)
    }

    private func makePixelBuffer() -> CVPixelBuffer? {
        let width = Int(renderSize.width)
        let height = Int(renderSize.height)
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &buffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer = buffer else { return nil }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        guard let cgContext = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        // Flip to UIKit top-left coordinates
        cgContext.translateBy(x: 0, y: CGFloat(height))
        cgContext.scaleBy(x: 1.0, y: -1.0)

        UIGraphicsPushContext(cgContext)
        drawLyricFrame(in: CGRect(origin: .zero, size: renderSize))
        UIGraphicsPopContext()

        return pixelBuffer
    }

    private func drawLyricFrame(in rect: CGRect) {
        let colors = [
            UIColor(red: 0.11, green: 0.10, blue: 0.16, alpha: 1.0).cgColor,
            UIColor(red: 0.06, green: 0.06, blue: 0.09, alpha: 1.0).cgColor
        ] as CFArray
        if let ctx = UIGraphicsGetCurrentContext(),
           let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: rect.width, y: rect.height),
                options: []
            )
        }

        let centerParagraph = NSMutableParagraphStyle()
        centerParagraph.alignment = .center
        centerParagraph.lineBreakMode = .byTruncatingTail

        // Top track header
        let headerAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 20, weight: .medium),
            .foregroundColor: UIColor.white.withAlphaComponent(0.55),
            .paragraphStyle: centerParagraph
        ]
        (currentHeader as NSString).draw(
            in: CGRect(x: 24, y: 18, width: rect.width - 48, height: 28),
            withAttributes: headerAttrs
        )

        // Primary lyric line
        let primaryAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 34, weight: .bold),
            .foregroundColor: UIColor.white,
            .paragraphStyle: centerParagraph
        ]
        let hasSecondary = !currentSecondary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let primaryY: CGFloat = hasSecondary ? 64 : 88
        (currentPrimary as NSString).draw(
            in: CGRect(x: 24, y: primaryY, width: rect.width - 48, height: 48),
            withAttributes: primaryAttrs
        )

        // Chinese translation line
        if hasSecondary {
            let secondaryAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
                .foregroundColor: UIColor(red: 0.96, green: 0.78, blue: 0.86, alpha: 0.95),
                .paragraphStyle: centerParagraph
            ]
            (currentSecondary as NSString).draw(
                in: CGRect(x: 24, y: 124, width: rect.width - 48, height: 44),
                withAttributes: secondaryAttrs
            )
        }
    }

    private func makeSampleBuffer(from pixelBuffer: CVPixelBuffer) -> CMSampleBuffer? {
        var formatDesc: CMVideoFormatDescription?
        let status1 = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescriptionOut: &formatDesc
        )
        guard status1 == noErr, let formatDescription = formatDesc else { return nil }

        var timingInfo = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
            decodeTimeStamp: .invalid
        )

        var sampleBuffer: CMSampleBuffer?
        let status2 = CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescription: formatDescription,
            sampleTiming: &timingInfo,
            sampleBufferOut: &sampleBuffer
        )
        guard status2 == noErr, let buffer = sampleBuffer else { return nil }

        if let attachments = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: true) {
            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
            CFDictionarySetValue(
                dict,
                Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                Unmanaged.passUnretained(kCFBooleanTrue).toOpaque()
            )
        }
        return buffer
    }
}

extension PiPLyricsController: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor in
            self.isPiPActive = true
            self.renderCurrentFrame()
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(
        _ pictureInPictureController: AVPictureInPictureController
    ) {
        Task { @MainActor in
            self.isPiPActive = false
        }
    }
}

extension PiPLyricsController: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {
        Task { @MainActor in
            self.onTogglePlayPause?()
        }
    }

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: CMTime(seconds: 3600, preferredTimescale: 600))
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        false
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {
        Task { @MainActor in
            self.renderCurrentFrame()
        }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        let forward = CMTimeGetSeconds(skipInterval) >= 0
        Task { @MainActor in
            self.onSkipTrack?(forward)
            completionHandler()
        }
    }
}

struct PiPHostLayerView: UIViewRepresentable {
    let displayLayer: AVSampleBufferDisplayLayer

    func makeUIView(context: Context) -> PiPHostUIView {
        let view = PiPHostUIView()
        view.attach(displayLayer)
        return view
    }

    func updateUIView(_ uiView: PiPHostUIView, context: Context) {
        uiView.attach(displayLayer)
    }
}

final class PiPHostUIView: UIView {
    private weak var attachedLayer: AVSampleBufferDisplayLayer?

    func attach(_ sampleLayer: AVSampleBufferDisplayLayer) {
        if sampleLayer.superlayer !== self.layer {
            sampleLayer.removeFromSuperlayer()
            self.layer.addSublayer(sampleLayer)
        }
        attachedLayer = sampleLayer
        sampleLayer.frame = bounds
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        attachedLayer?.frame = bounds
    }
}
