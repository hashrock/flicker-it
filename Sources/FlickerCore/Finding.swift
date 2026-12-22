import CoreGraphics

/// 録画から読み取れた事実の指摘。良し悪しは判断しない。
public struct Finding: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// 操作していないのに動いた
        case unpromptedMotion
        /// 操作の後、落ち着くまでに何度も変化した
        case repeatedSettling
        /// 続けてクリックした場所が離れている
        case distantClicks
    }

    public enum Highlight: Codable, Equatable, Sendable {
        case regions(rects: [CGRect])
        case path(from: CGPoint, to: CGPoint)
    }

    public var kind: Kind
    public var start: Double
    public var end: Double
    public var message: String
    public var highlight: Highlight
    /// 根拠にした変化の、VideoChanges.changes での番号
    public var evidence: [Int]
}

extension VideoChanges {
    /// 時刻順の指摘。どの指摘も操作との関係を述べるので、操作の記録がなければ nil。
    public func findings(operations: [UserOperation]?, operationWindow: Double) -> [Finding]? {
        guard let operations else { return nil }
        let gestures = Gesture.group(operations)
        let indexed = changes.enumerated().map { IndexedChange(index: $0.offset, change: $0.element) }

        let blinking = blinkingRuns(indexed)
        let settling = repeatedSettling(
            indexed.filter { !blinking.joined().contains($0.index) },
            gestures: gestures, operations: operations, operationWindow: operationWindow)
        let explained = Set(settling.flatMap(\.evidence))
        let unprompted = Set(
            indexed.filter { $0.change.cause(operations: operations, operationWindow: operationWindow) == .spontaneous }
                .map(\.index))
        // 操作のないときにも続く点滅は、たまたま操作の直後に当たった回も含めて数える
        let selfRunning = Set(blinking.filter { !unprompted.isDisjoint(with: $0) }.joined())
        let spontaneous = indexed.filter {
            !explained.contains($0.index) && (unprompted.contains($0.index) || selfRunning.contains($0.index))
        }
        return (settling + unpromptedMotion(spontaneous) + distantClicks(gestures)).sorted { $0.start < $1.start }
    }
}

struct IndexedChange {
    var index: Int
    var change: Change

    var isCaretSized: Bool {
        change.region.width <= FindingThresholds.caretSize.width && change.region.height <= FindingThresholds.caretSize.height
    }
}

/// 同時に起きた変化のまとまり。
struct ChangeStep {
    var start: Double
    var changes: [IndexedChange]

    var end: Double { changes.map(\.change.end).max() ?? start }
    var region: CGRect { changes.reduce(.null) { $0.union($1.change.region) } }

    /// - Parameter changes: 時刻順
    static func group(_ changes: [IndexedChange]) -> [ChangeStep] {
        changes.reduce(into: []) { steps, item in
            if let last = steps.last, item.change.start - last.start <= FindingThresholds.simultaneous {
                steps[steps.count - 1].changes.append(item)
            } else {
                steps.append(ChangeStep(start: item.change.start, changes: [item]))
            }
        }
    }
}
