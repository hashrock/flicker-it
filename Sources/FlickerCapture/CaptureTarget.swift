import AppKit
import FlickerCore

public enum TargetVisibility: Sendable {
    case onScreen
    /// 閉じた、最小化した、隠した、別のデスクトップにある、のどれか。追加の権限なしには見分けられない
    case offScreen
    /// 対象のアプリが終了した
    case gone
}

struct CaptureTarget: Sendable {
    let windowID: CGWindowID
    let processID: pid_t

    var visibility: TargetVisibility {
        let windows = CGWindowListCopyWindowInfo(.optionAll, kCGNullWindowID) as? [[CFString: Any]] ?? []
        guard let window = windows.first(where: { $0[kCGWindowNumber] as? CGWindowID == windowID }) else { return .gone }
        return window[kCGWindowIsOnscreen] as? Bool == true ? .onScreen : .offScreen
    }

    func receives(_ kind: UserOperation.Kind) -> Bool {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == processID { return true }
        // 背面のウィンドウもクリックとスクロールは受け取る
        guard kind != .key, let windowFrame, let pointer = CGEvent(source: nil)?.location else { return false }
        return windowFrame.contains(pointer)
    }

    var windowFrame: CGRect? {
        let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, windowID) as? [[CFString: Any]]
        return (info?.first?[kCGWindowBounds] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
    }
}
