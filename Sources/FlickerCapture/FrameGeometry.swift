import CoreMedia
import ScreenCaptureKit
import Synchronization

/// 画面上の位置と動画のピクセルの対応。ウィンドウの移動やサイズ変更で変わる。
struct FrameGeometry {
    private let windowOrigin: CGPoint
    private let contentOrigin: CGPoint
    private let pixelsPerPoint: CGFloat

    /// ウィンドウ全体が動画いっぱいに写っているとき
    init(windowFrame: CGRect, pixelsPerPoint: CGFloat) {
        windowOrigin = windowFrame.origin
        contentOrigin = .zero
        self.pixelsPerPoint = pixelsPerPoint
    }

    init?(_ frameInfo: [SCStreamFrameInfo: Any]) {
        guard let window = Self.rect(frameInfo[.screenRect]), let content = Self.rect(frameInfo[.contentRect]),
              let displayScale = frameInfo[.scaleFactor] as? CGFloat,
              let contentScale = frameInfo[.contentScale] as? CGFloat
        else { return nil }
        windowOrigin = window.origin
        contentOrigin = CGPoint(x: content.minX * displayScale, y: content.minY * displayScale)
        pixelsPerPoint = displayScale * contentScale
    }

    func videoPosition(ofScreenPoint point: CGPoint) -> CGPoint {
        CGPoint(
            x: contentOrigin.x + (point.x - windowOrigin.x) * pixelsPerPoint,
            y: contentOrigin.y + (point.y - windowOrigin.y) * pixelsPerPoint)
    }

    private static func rect(_ value: Any?) -> CGRect? {
        (value as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
    }
}

/// フレームを受け取るスレッドが更新し、操作を記録するスレッドが読む。
final class CurrentGeometry: Sendable {
    private let value = Mutex<FrameGeometry?>(nil)

    func update(_ geometry: FrameGeometry) { value.withLock { $0 = geometry } }

    func videoPosition(ofScreenPoint point: CGPoint) -> CGPoint? {
        value.withLock { $0?.videoPosition(ofScreenPoint: point) }
    }
}
