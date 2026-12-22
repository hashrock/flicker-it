import AppKit
import AVFoundation
import FlickerCore
import Observation

/// 解析済みの動画 1 本の再生と絞り込み。
@MainActor @Observable
final class Review {
    struct Item: Identifiable {
        let id: Int
        let change: Change
        let cause: Cause
    }

    let video: URL
    let result: VideoChanges
    let operations: [UserOperation]?
    let player: AVPlayer
    let outlines: [ChangeOutline]

    /// 操作から何秒以内に始まった変化を「操作による」とするか
    var operationWindow = 1.0 { didSet { updateItems(); updateFindings() } }
    /// 画面に占める割合がこれ未満の変化を隠す
    var minimumArea = 0.0 { didSet { updateItems() } }
    private(set) var items: [Item] = []
    /// 操作の記録がなければ nil
    private(set) var findings: [Finding]?
    private(set) var selectedFinding: Finding?
    var mapRange = ChangeMapRange.current
    private(set) var time = 0.0
    private(set) var isPlaying = false

    init(video: URL, result: VideoChanges, operations: [UserOperation]?) {
        self.video = video
        self.result = result
        self.operations = operations
        outlines = result.changes.map { ChangeOutline($0, grid: result.grid) }
        player = AVPlayer(url: video)
        updateItems()
        updateFindings()
        player.actionAtItemEnd = .pause
        player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                self?.time = time.seconds
                self?.isPlaying = self?.player.rate != 0
            }
        }
    }

    private func updateItems() {
        items = result.changes.enumerated()
            .filter { $0.element.area >= minimumArea }
            .map { index, change in
                Item(id: index, change: change, cause: change.cause(operations: operations, operationWindow: operationWindow))
            }
    }

    private func updateFindings() {
        findings = result.findings(operations: operations, operationWindow: operationWindow)
        selectedFinding = nil
    }

    func seek(to seconds: Double) {
        time = min(max(0, seconds), result.duration)
        player.seek(to: CMTime(seconds: time, preferredTimescale: 6000), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func show(_ finding: Finding) {
        player.pause()
        seek(to: finding.start)
        selectedFinding = finding
    }

    func show(_ change: Change) {
        player.pause()
        selectedFinding = nil
        seek(to: change.start)
    }

    func jump(to seconds: Double) {
        selectedFinding = nil
        seek(to: seconds)
    }

    func togglePlayback() {
        if isPlaying {
            player.pause()
        } else {
            if time >= result.duration - 0.05 { seek(to: 0) }
            player.play()
        }
    }

    func reportJSON() throws -> Data {
        try AnalysisReport(result, operations: operations, operationWindow: operationWindow).json()
    }
}
