import ActivityKit
import CoreImage
import Foundation
import UIKit

@MainActor
final class LiveActivityManager: ObservableObject {
    @Published private(set) var isActive: Bool = false
    @Published private(set) var lastError: String?

    private var currentActivity: Activity<LyricsActivityAttributes>?
    private var lastSentState: LyricsActivityAttributes.ContentState?

    init() {
        if let existing = Activity<LyricsActivityAttributes>.activities.first {
            self.currentActivity = existing
            self.isActive = true
        }
    }

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func start(with state: LyricsActivityAttributes.ContentState) {
        lastError = nil
        guard areActivitiesEnabled else {
            lastError = "请在系统「设置 → 灵动歌词 → 实时活动」中开启权限"
            isActive = false
            return
        }

        if let existing = currentActivity ?? Activity<LyricsActivityAttributes>.activities.first {
            currentActivity = existing
            isActive = true
            update(with: state, force: true)
            return
        }

        let attributes = LyricsActivityAttributes(sessionId: UUID().uuidString)
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(600))

        do {
            let activity = try Activity<LyricsActivityAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            currentActivity = activity
            lastSentState = state
            isActive = true
        } catch {
            lastError = "启动实时活动失败：\(error.localizedDescription)"
            isActive = false
        }
    }

    func update(with state: LyricsActivityAttributes.ContentState, force: Bool = false) {
        guard let activity = currentActivity ?? Activity<LyricsActivityAttributes>.activities.first else {
            isActive = false
            return
        }
        currentActivity = activity
        isActive = true

        if !force && lastSentState == state {
            return
        }
        lastSentState = state

        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(600))
        Task {
            await activity.update(content)
        }
    }

    func stopAll() {
        let allActivities = Activity<LyricsActivityAttributes>.activities
        currentActivity = nil
        lastSentState = nil
        isActive = false
        Task {
            for activity in allActivities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    // MARK: - Album Gradient Extraction

    static func extractGradientHex(from image: UIImage) -> (primary: String, secondary: String) {
        guard let cgImage = image.cgImage else {
            return ("#A83B4A", "#5E2678")
        }
        let ciImage = CIImage(cgImage: cgImage)
        let extent = ciImage.extent
        guard extent.width > 4 && extent.height > 4 else {
            return ("#A83B4A", "#5E2678")
        }

        let topRect = CGRect(x: extent.minX, y: extent.midY, width: extent.width, height: extent.height / 2)
        let bottomRect = CGRect(x: extent.minX, y: extent.minY, width: extent.width, height: extent.height / 2)

        let topColor = averageColor(in: ciImage, rect: topRect)
        let bottomColor = averageColor(in: ciImage, rect: bottomRect)

        let primary = tuneForDarkBanner(topColor, fallbackHex: "#A83B4A")
        let secondary = tuneForDarkBanner(bottomColor, fallbackHex: "#5E2678", shiftHue: 0.08)
        return (primary, secondary)
    }

    private static func averageColor(in ciImage: CIImage, rect: CGRect) -> UIColor? {
        let context = CIContext(options: [.workingColorSpace: kCFNull as Any])
        guard let filter = CIFilter(
            name: "CIAreaAverage",
            parameters: [
                kCIInputImageKey: ciImage,
                kCIInputExtentKey: CIVector(cgRect: rect)
            ]
        ), let output = filter.outputImage else {
            return nil
        }
        var bitmap = [UInt8](repeating: 0, count: 4)
        context.render(
            output,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: nil
        )
        return UIColor(
            red: CGFloat(bitmap[0]) / 255.0,
            green: CGFloat(bitmap[1]) / 255.0,
            blue: CGFloat(bitmap[2]) / 255.0,
            alpha: 1.0
        )
    }

    private static func tuneForDarkBanner(
        _ color: UIColor?,
        fallbackHex: String,
        shiftHue: CGFloat = 0
    ) -> String {
        guard let color else { return fallbackHex }
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard color.getHue(&h, saturation: &s, brightness: &b, alpha: &a) else {
            return fallbackHex
        }
        // Avoid muddy gray/black/over-bright white so white lyrics always stay high contrast
        let tunedH = (h + shiftHue).truncatingRemainder(dividingBy: 1.0)
        let tunedS = s < 0.14 ? 0.22 : min(max(s * 1.15, 0.35), 0.78)
        let tunedB = min(max(b, 0.36), 0.62)
        let tuned = UIColor(hue: tunedH, saturation: tunedS, brightness: tunedB, alpha: 1.0)
        return hexString(from: tuned)
    }

    private static func hexString(from color: UIColor) -> String {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}
