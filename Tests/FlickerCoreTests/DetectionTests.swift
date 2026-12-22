import FlickerCore
import Foundation
import Testing

/// 正解は scripts/make-fixtures.sh で ffmpeg が描いた時刻と座標。
struct DetectionTests {
    static let frame = 1.0 / 30
    static let notification = CGRect(x: 440, y: 20, width: 180, height: 60)
    static let menu = CGRect(x: 20, y: 30, width: 120, height: 160)

    @Test func 出現と消失を時刻と領域で見つけ操作の有無で分ける() async throws {
        let changes = try await detect("notification-and-menu")
        try #require(changes.count == 3)
        for (change, expected) in zip(changes, [(1.0, Self.notification), (2.0, Self.notification), (3.0, Self.menu)]) {
            #expect(abs(change.start - expected.0) <= Self.frame)
            #expect(change.duration <= 0.1)
            expectRegion(change.region, matches: expected.1)
        }

        let click = [UserOperation(time: 2.9, kind: .click)]
        let causes = { (operations: [UserOperation]?, window: Double) -> [Cause] in
            changes.map { $0.cause(operations: operations, operationWindow: window) }
        }
        #expect(causes(click, 1.0) == [.spontaneous, .spontaneous, .operation])
        #expect(causes(click, 0.05) == [.spontaneous, .spontaneous, .spontaneous])
        #expect(causes([], 1.0) == [.spontaneous, .spontaneous, .spontaneous])
        #expect(causes(nil, 1.0) == [.unknown, .unknown, .unknown])
    }

    @Test func ポインタの移動は近くで始まった変化だけを操作によるとする() async throws {
        let changes = try await detect("pointer")
        try #require(changes.map { $0.start.rounded() } == [2, 4, 6, 8])

        let move = { (x: Double, y: Double, time: Double) in
            UserOperation(time: time, kind: .move, position: CGPoint(x: x, y: y))
        }
        // 0.5秒にツールチップの場所で止まる。3.5秒からは通知と離れた場所を、7.5秒からは全面が変わる中を動く
        let moves = [0.3, 0.5].map { move(110, 190, $0) }
            + stride(from: 3.5, through: 4.2, by: 0.05).map { move(120 + $0 * 10, 210, $0) }
            + stride(from: 7.5, through: 8.2, by: 0.05).map { move(320, 200, $0) }
        let drag = stride(from: 5.5, through: 6.2, by: 0.05).map { UserOperation(time: $0, kind: .drag) }
        let causes = { (operations: [UserOperation]) -> [Cause] in
            let log = OperationLog(operations: operations)
            return changes.map { $0.cause(operations: log.operations, operationWindow: 1.0) }
        }
        #expect(causes(moves + drag) == [.operation, .spontaneous, .operation, .spontaneous])
        #expect(causes([move(110, 190, 0.5), move(600, 390, 0.8)])
            .first == .spontaneous, "通り過ぎた後に出た変化は、ホバーへの反応ではない")
    }

    @Test func 静止画面では何も検出しない() async throws {
        #expect(try await detect("still").isEmpty)
    }

    @Test func ゆっくりしたフェードもひとつの変化になる() async throws {
        let changes = try await detect("slow-fade")
        try #require(changes.count == 1)
        #expect((1.0...1.5).contains(changes[0].start))
        #expect((2.5...3.1).contains(changes[0].end))
        expectRegion(changes[0].region, matches: CGRect(x: 240, y: 160, width: 160, height: 80))
    }

    @Test func フレームが途切れても時刻はタイムスタンプに従う() async throws {
        let changes = try await detect("sparse-frames")
        try #require(changes.count == 1)
        #expect(abs(changes[0].start - 2.5) <= Self.frame)
        expectRegion(changes[0].region, matches: CGRect(x: 480, y: 320, width: 96, height: 48))
    }

    private func detect(_ name: String) async throws -> [Change] {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "mp4", subdirectory: "Fixtures"))
        return try await VideoAnalyzer.analyze(url).changes
    }

    /// 領域はセル単位なので、各辺 1 セルまでのずれを許す
    private func expectRegion(_ region: CGRect, matches expected: CGRect) {
        let cell = CGFloat(AnalysisSettings().cellSize)
        #expect(abs(region.minX - expected.minX) <= cell)
        #expect(abs(region.minY - expected.minY) <= cell)
        #expect(abs(region.maxX - expected.maxX) <= cell)
        #expect(abs(region.maxY - expected.maxY) <= cell)
    }
}
