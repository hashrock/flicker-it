import AppKit
import CoreMedia
import FlickerCore

/// 録画対象のウィンドウへの操作時刻を集める。
/// OS が公開している「操作の回数」と「最後の操作から何秒か」、ポインタの位置だけを読むので、権限は要らず、キーの種類は取得できない。
final class OperationRecorder: @unchecked Sendable {
    private static let kinds: [(CGEventType, UserOperation.Kind)] = [
        (.leftMouseDown, .click), (.rightMouseDown, .click), (.otherMouseDown, .click),
        (.leftMouseDragged, .drag), (.rightMouseDragged, .drag), (.otherMouseDragged, .drag),
        (.leftMouseUp, .release), (.rightMouseUp, .release), (.otherMouseUp, .release),
        (.scrollWheel, .scroll), (.keyDown, .key), (.mouseMoved, .move),
    ]
    /// 続けて起きる操作は、この秒数ごとに 1 件にまとめる
    private static let repeatInterval = 0.03

    private let target: CaptureTarget
    private let geometry: CurrentGeometry
    private let queue = DispatchQueue(label: "flicker-it.operations", qos: .userInteractive)
    private let timer: any DispatchSourceTimer
    private var counts: [UInt32]
    /// time は HostClock の秒数
    private var recorded: [UserOperation] = []

    init(target: CaptureTarget, geometry: CurrentGeometry) {
        self.target = target
        self.geometry = geometry
        counts = Self.kinds.map { Self.count(of: $0.0) }
        timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .milliseconds(8), leeway: .milliseconds(1))
        timer.setEventHandler { [unowned self] in poll() }
        timer.resume()
    }

    func stop(videoStart: CMTime) -> OperationLog {
        timer.cancel()
        return queue.sync {
            OperationLog(operations: recorded.map {
                var operation = $0
                operation.time -= videoStart.seconds
                return operation
            })
        }
    }

    private func poll() {
        for (index, (type, kind)) in Self.kinds.enumerated() {
            let count = Self.count(of: type)
            guard count != counts[index] else { continue }
            counts[index] = count
            let elapsed = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
            let time = HostClock.now.seconds - elapsed
            switch kind {
            // 移動は位置で変化と結びつけるので、ポインタがウィンドウの外へ出たことも残す
            case .move:
                if let position = pointerPosition { record(UserOperation(time: time, kind: kind, position: position)) }
            case .click:
                if target.receives(kind) { record(UserOperation(time: time, kind: kind, position: pointerPosition)) }
            case .drag, .release, .scroll, .key:
                if target.receives(kind) { record(UserOperation(time: time, kind: kind)) }
            }
        }
    }

    private var pointerPosition: CGPoint? {
        CGEvent(source: nil).flatMap { geometry.videoPosition(ofScreenPoint: $0.location) }
    }

    private func record(_ operation: UserOperation) {
        let previous = recorded.suffix(2)
        let isRepeat = previous.count == 2 && previous.allSatisfy { $0.kind == operation.kind }
            && previous.last!.time - previous.first!.time < Self.repeatInterval
        if isRepeat { recorded.removeLast() }
        recorded.append(operation)
    }

    private static func count(of type: CGEventType) -> UInt32 {
        CGEventSource.counterForEventType(.combinedSessionState, eventType: type)
    }
}
