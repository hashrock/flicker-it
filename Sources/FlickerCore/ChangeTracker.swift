import CoreGraphics

/// フレームごとの変化セルを、場所と時間の近さでひとつの変化にまとめる。
struct ChangeTracker {
    private static let reach = 2

    private let grid: CellGrid
    private let videoSize: CGSize
    private let mergeGap: Double
    private var ongoing: [OngoingChange] = []
    private var finished: [Change] = []

    init(grid: CellGrid, videoSize: CGSize, mergeGap: Double) {
        self.grid = grid
        self.videoSize = videoSize
        self.mergeGap = mergeGap
    }

    mutating func add(changedCells: [Float], at time: Double) {
        finishChanges(endedBefore: time - mergeGap)
        for cluster in clusters(of: changedCells) {
            var change = OngoingChange(start: time, extent: extent(of: cluster), cellCount: grid.count)
            for index in ongoing.indices.reversed()
            where cluster.contains(where: { ongoing[index].nearby[$0] }) {
                change.merge(ongoing.remove(at: index))
            }
            change.end = time
            let total = cluster.reduce(Float(0)) { $0 + changedCells[$1] }
            change.strength = max(change.strength, Double(total) / Double(cluster.count))
            for cell in cluster where !change.cells[cell] {
                change.cells[cell] = true
                forEachNeighbor(of: cell) { change.nearby[$0] = true }
            }
            ongoing.append(change)
        }
    }

    mutating func finish() -> [Change] {
        finishChanges(endedBefore: .infinity)
        return finished.sorted { ($0.start, $0.region.minY, $0.region.minX) < ($1.start, $1.region.minY, $1.region.minX) }
    }

    private mutating func finishChanges(endedBefore time: Double) {
        finished += ongoing.filter { $0.end < time }.map(makeChange)
        ongoing.removeAll { $0.end < time }
    }

    private func clusters(of changedCells: [Float]) -> [[Int]] {
        var visited = [Bool](repeating: false, count: grid.count)
        var clusters: [[Int]] = []
        for first in changedCells.indices where changedCells[first] > 0 && !visited[first] {
            visited[first] = true
            var cluster = [first]
            var next = 0
            while next < cluster.count {
                forEachNeighbor(of: cluster[next]) { cell in
                    guard changedCells[cell] > 0, !visited[cell] else { return }
                    visited[cell] = true
                    cluster.append(cell)
                }
                next += 1
            }
            clusters.append(cluster)
        }
        return clusters
    }

    private func forEachNeighbor(of cell: Int, _ body: (Int) -> Void) {
        let (row, column) = cell.quotientAndRemainder(dividingBy: grid.columns)
        for y in max(0, row - Self.reach)...min(grid.rows - 1, row + Self.reach) {
            for x in max(0, column - Self.reach)...min(grid.columns - 1, column + Self.reach) {
                body(y * grid.columns + x)
            }
        }
    }

    private func makeChange(_ change: OngoingChange) -> Change {
        let whole = extent(of: change.cells.indices.filter { change.cells[$0] })
        return Change(
            start: change.start, end: change.end, region: whole.region, area: whole.area,
            initialRegion: change.initial.region, initialArea: change.initial.area,
            strength: change.strength, cells: CellMask(change.cells))
    }

    private func extent(of cells: [Int]) -> Extent {
        let size = CGFloat(grid.cellSize)
        let frame = CGRect(origin: .zero, size: videoSize)
        var extent = Extent(region: .null, area: 0)
        for cell in cells {
            let (row, column) = cell.quotientAndRemainder(dividingBy: grid.columns)
            let rect = CGRect(x: CGFloat(column) * size, y: CGFloat(row) * size, width: size, height: size)
                .intersection(frame)
            extent.region = extent.region.union(rect)
            extent.area += rect.width * rect.height / (frame.width * frame.height)
        }
        return extent
    }
}

private struct Extent {
    var region: CGRect
    var area: Double
}

private struct OngoingChange {
    var start: Double
    var end: Double
    var initial: Extent
    var strength = 0.0
    var cells: [Bool]
    /// cells とその周囲。ここに触れた変化は同じものとみなす
    var nearby: [Bool]

    init(start: Double, extent: Extent, cellCount: Int) {
        self.start = start
        end = start
        initial = extent
        cells = [Bool](repeating: false, count: cellCount)
        nearby = cells
    }

    mutating func merge(_ other: OngoingChange) {
        if other.start < start {
            start = other.start
            initial = other.initial
        }
        strength = max(strength, other.strength)
        for index in cells.indices {
            cells[index] = cells[index] || other.cells[index]
            nearby[index] = nearby[index] || other.nearby[index]
        }
    }
}
