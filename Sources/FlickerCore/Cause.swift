import CoreGraphics
import Foundation

public enum Cause: String, Codable, Sendable {
    /// 直前の操作から一定時間内に始まった。ポインタの移動だけは、その近くで始まった変化に限る
    case operation
    /// 直前に操作がないのに始まった
    case spontaneous
    /// 操作の記録がないので判断できない
    case unknown
}

extension Change {
    /// - Parameter operations: 時刻順
    public func cause(operations: [UserOperation]?, operationWindow: Double) -> Cause {
        guard let operations else { return .unknown }
        let earlier = operations.prefix { $0.time <= start }
        let isCaused = earlier.reversed()
            .prefix { start - $0.time <= operationWindow }
            .contains { $0.kind != .move || isHoverResponse(to: $0) }
        return isCaused || isDelayedHoverResponse(after: earlier) ? .operation : .spontaneous
    }

    /// - Parameter operations: 変化より前の操作を時刻順に
    func respondsToHover(_ operations: [UserOperation]) -> Bool {
        operations.contains { $0.kind == .move && start - $0.time <= Hover.tooltipDelay && isHoverResponse(to: $0) }
    }

    private func isHoverResponse(to move: UserOperation) -> Bool {
        guard let position = move.position, initialArea <= Hover.maximumArea else { return false }
        return initialRegion.insetBy(dx: -Hover.reach, dy: -Hover.reach).contains(position)
    }

    /// ツールチップはポインタが止まってから遅れて出るので、止まったままの場所に限って長めに待つ
    private func isDelayedHoverResponse(after operations: ArraySlice<UserOperation>) -> Bool {
        guard let last = operations.last(where: { $0.kind != .key && $0.kind != .scroll }), last.kind == .move
        else { return false }
        return start - last.time <= Hover.tooltipDelay && isHoverResponse(to: last)
    }
}

private enum Hover {
    /// ポインタからこの距離(動画のピクセル)までに始まった変化を、ホバーへの反応とみなす
    static let reach: CGFloat = 80
    /// 画面のこの割合を超える変化は、ポインタの下を含んでいてもホバーへの反応とみなさない
    static let maximumArea = 0.25
    static let tooltipDelay = 2.5
}
