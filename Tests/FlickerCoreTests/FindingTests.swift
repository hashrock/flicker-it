import CoreGraphics
import Testing

@testable import FlickerCore

/// 1000×800 の画面で起きた変化と操作を手で書き、出るべき指摘を先に決めておく。
struct FindingTests {
    static let panel = CGRect(x: 100, y: 100, width: 300, height: 400)
    static let notification = CGRect(x: 800, y: 20, width: 180, height: 60)
    static let caret = CGRect(x: 496, y: 400, width: 16, height: 48)

    struct Example: CustomTestStringConvertible, Sendable {
        var testDescription: String
        var changes: [Change] = []
        var operations: [UserOperation] = []
        var expected: [String]
    }

    @Test(arguments: [
        Example(testDescription: "静かな画面", operations: click(1, 500, 400), expected: []),
        Example(
            testDescription: "1回だけ開くメニュー",
            changes: [change(1.15, panel)], operations: click(1, 150, 90), expected: []),
        Example(
            testDescription: "通知が出て消え、また出る",
            changes: [change(3, notification), change(6, notification), change(20, notification)],
            operations: click(1, 500, 400),
            expected: ["操作していないのに右上が動いた(3回)"]),
        Example(
            // 操作の直後に当たった回も数え、20 + 10 回
            testDescription: "クリックした欄で文字カーソルが点滅し、入力につれて動く",
            changes: blink(caret, from: 1.5, count: 20) + blink(caret.offsetBy(dx: 200, dy: 0), from: 15, count: 10),
            operations: click(1, 500, 420) + [UserOperation(time: 14.8, kind: .key)],
            expected: ["操作していないのに2か所の小さな箇所が動いた(30回)"]),
        Example(
            testDescription: "クリックの後の読み込み。後半は操作から1秒以上離れる",
            changes: [
                change(5.1, panel), change(5.7, CGRect(x: 450, y: 100, width: 400, height: 100)),
                change(6.3, CGRect(x: 450, y: 250, width: 400, height: 200)), change(6.8, CGRect(x: 450, y: 500, width: 400, height: 200)),
            ],
            operations: click(5, 150, 90),
            expected: ["クリックの後、落ち着くまでに4回変化した(1.8秒)"]),
        Example(
            testDescription: "同時に5か所が変わるだけなら1回",
            changes: (0..<5).map { change(5.1, CGRect(x: 50 + $0 * 180, y: 100, width: 100, height: 100)) },
            operations: click(5, 150, 90), expected: []),
        Example(
            testDescription: "クリックの後に、大きめの印が点滅し続ける",
            changes: [change(1.1, panel)] + blink(notification, from: 1.5, count: 12),
            operations: click(1, 150, 90),
            expected: ["操作していないのに右上が動いた(12回)"]),
        Example(
            testDescription: "1秒ごとの表示の途中で、何度もクリックする",
            changes: (0..<6).map { change(1.1 + Double($0), notification) },
            operations: click(0.9, 500, 400) + click(4, 520, 400) + click(6, 540, 400),
            expected: ["操作していないのに右上が動いた(6回)"]),
        Example(
            testDescription: "連続スクロールとドラッグと入力の間、画面が変わり続ける",
            changes: stride(from: 1.05, to: 10, by: 0.4).map { change($0, panel) },
            operations: repeated(.scroll, from: 1, to: 4) + [UserOperation(time: 4.1, kind: .click)]
                + repeated(.drag, from: 4.2, to: 7) + [UserOperation(time: 7.1, kind: .release)]
                + repeated(.key, from: 7.3, to: 10),
            expected: []),
        Example(
            testDescription: "メニューを開いて項目の上を動く",
            changes: [change(1.1, panel)] + (0..<5).map { change(1.6 + Double($0) * 0.4, CGRect(x: 100, y: 120 + $0 * 40, width: 300, height: 32)) },
            operations: click(1, 150, 90)
                + (0..<5).map { UserOperation(time: 1.55 + Double($0) * 0.4, kind: .move, position: CGPoint(x: 200, y: 136 + $0 * 40)) },
            expected: []),
        Example(testDescription: "近いクリック", operations: click(1, 100, 100) + click(3, 300, 200), expected: []),
        Example(
            testDescription: "左上と右下を往復する。3-4-5の三角形なので対角線は1280.6",
            operations: click(1, 100, 100) + click(3, 900, 700) + click(5, 100, 100) + click(7, 900, 700),
            expected: ["クリックの位置が左上から右下へ離れた(2回、最も遠いときで対角線の78%)", "クリックの位置が右下から左上へ離れた(対角線の78%)"]),
        Example(
            testDescription: "ウィンドウの外のクリックと、間の空いたクリック",
            operations: click(1, 100, 100) + click(3, 1200, 700) + click(5, 100, 100) + click(40, 900, 700),
            expected: []),
    ])
    func 出るべき指摘だけが出る(_ example: Example) {
        let findings = Self.video(example.changes).findings(
            operations: OperationLog(operations: example.operations).operations, operationWindow: 1.0)
        #expect(findings?.map(\.message) == example.expected)
    }

    @Test func 操作の記録がなければ指摘を出さない() {
        #expect(Self.video([Self.change(3, Self.notification)]).findings(operations: nil, operationWindow: 1.0) == nil)
    }

    // MARK: 例の部品

    static func video(_ changes: [Change]) -> VideoChanges {
        VideoChanges(
            videoSize: CGSize(width: 1000, height: 800), duration: 60,
            grid: CellGrid(videoWidth: 1000, videoHeight: 800, cellSize: 16), settings: AnalysisSettings(),
            changes: changes.sorted { $0.start < $1.start })
    }

    static func change(_ time: Double, _ region: CGRect) -> Change {
        let area = region.width * region.height / (1000 * 800)
        return Change(
            start: time, end: time, region: region, area: area, initialRegion: region, initialArea: area,
            strength: 0.5, cells: CellMask([]))
    }

    static func blink(_ region: CGRect, from start: Double, count: Int) -> [Change] {
        (0..<count).map { change(start + Double($0) * 0.5, region) }
    }

    static func click(_ time: Double, _ x: Double, _ y: Double) -> [UserOperation] {
        [
            UserOperation(time: time, kind: .click, position: CGPoint(x: x, y: y)),
            UserOperation(time: time + 0.08, kind: .release),
        ]
    }

    static func repeated(_ kind: UserOperation.Kind, from start: Double, to end: Double) -> [UserOperation] {
        stride(from: start, to: end, by: 0.1).map { UserOperation(time: $0, kind: kind) }
    }
}
