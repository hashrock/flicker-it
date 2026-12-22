import FlickerCore
import SwiftUI

/// 変化したセルの形。座標は動画のピクセル。
struct ChangeOutline {
    let path: Path

    init(_ change: Change, grid: CellGrid) {
        let region = change.region
        let cell = CGFloat(grid.cellSize)
        var path = Path()
        for row in Int(region.minY / cell)..<Int((region.maxY / cell).rounded(.up)) {
            var runStart: Int?
            for column in 0...grid.columns {
                let isChanged = column < grid.columns && change.cells[row * grid.columns + column]
                if isChanged, runStart == nil {
                    runStart = column
                } else if !isChanged, let start = runStart {
                    path.addRect(CGRect(
                        x: CGFloat(start) * cell, y: CGFloat(row) * cell,
                        width: CGFloat(column - start) * cell, height: cell))
                    runStart = nil
                }
            }
        }
        self.path = path
    }
}
