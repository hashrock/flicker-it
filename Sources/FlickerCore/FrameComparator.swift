import CoreVideo

/// セルごとに「最後に変化と認めた画」と比べる。直前のフレームとは比べないので、ゆっくりしたフェードも積み上がって検出される。
struct FrameComparator {
    let grid: CellGrid
    private let threshold: Double
    private var luma: ReferencePlane
    private var chroma: ReferencePlane
    private var hasReference = false

    init(videoWidth: Int, videoHeight: Int, cellSize: Int, threshold: Double) {
        grid = CellGrid(videoWidth: videoWidth, videoHeight: videoHeight, cellSize: cellSize)
        self.threshold = threshold
        luma = ReferencePlane(bytesPerRow: videoWidth, rows: videoHeight, cellBytes: cellSize, cellRows: cellSize)
        // 420v/f の色差は縦横半分で、CbCr が交互に並ぶ
        chroma = ReferencePlane(
            bytesPerRow: (videoWidth + 1) / 2 * 2, rows: (videoHeight + 1) / 2,
            cellBytes: cellSize, cellRows: cellSize / 2)
    }

    /// 変わったセルの変化量(0...1)。変わっていないセルは 0。
    mutating func changedCells(in frame: CVPixelBuffer) -> [Float] {
        CVPixelBufferLockBaseAddress(frame, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        let lumaPixels = PlanePixels(frame, plane: 0)
        let chromaPixels = PlanePixels(frame, plane: 1)

        var changes = [Float](repeating: 0, count: grid.count)
        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                if hasReference {
                    let difference = max(
                        luma.meanDifference(from: lumaPixels, column: column, row: row),
                        chroma.meanDifference(from: chromaPixels, column: column, row: row))
                    guard difference >= threshold else { continue }
                    changes[row * grid.columns + column] = Float(difference)
                }
                luma.replaceCell(with: lumaPixels, column: column, row: row)
                chroma.replaceCell(with: chromaPixels, column: column, row: row)
            }
        }
        hasReference = true
        return changes
    }
}

private struct PlanePixels {
    let base: UnsafePointer<UInt8>
    let stride: Int

    init(_ buffer: CVPixelBuffer, plane: Int) {
        base = UnsafePointer(CVPixelBufferGetBaseAddressOfPlane(buffer, plane)!.assumingMemoryBound(to: UInt8.self))
        stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, plane)
    }
}

/// 動画圧縮で静止部分にも出る画素値のずれ(0...255)。これ未満の差は無視する
private let compressionNoise: UInt32 = 8

private struct ReferencePlane {
    let bytesPerRow: Int
    let rows: Int
    let cellBytes: Int
    let cellRows: Int
    private var bytes: [UInt8]

    init(bytesPerRow: Int, rows: Int, cellBytes: Int, cellRows: Int) {
        self.bytesPerRow = bytesPerRow
        self.rows = rows
        self.cellBytes = cellBytes
        self.cellRows = cellRows
        bytes = [UInt8](repeating: 0, count: bytesPerRow * rows)
    }

    func meanDifference(from pixels: PlanePixels, column: Int, row: Int) -> Double {
        let (x, y) = cellRange(column: column, row: row)
        guard !x.isEmpty, !y.isEmpty else { return 0 }
        let sum = bytes.withUnsafeBufferPointer { reference in
            var sum: UInt32 = 0
            for line in y {
                let old = reference.baseAddress! + line * bytesPerRow + x.lowerBound
                let new = pixels.base + line * pixels.stride + x.lowerBound
                for offset in 0..<x.count {
                    let difference = UInt32(abs(Int32(old[offset]) &- Int32(new[offset])))
                    sum &+= difference >= compressionNoise ? difference : 0
                }
            }
            return sum
        }
        return Double(sum) / Double(x.count * y.count * 255)
    }

    mutating func replaceCell(with pixels: PlanePixels, column: Int, row: Int) {
        let (x, y) = cellRange(column: column, row: row)
        bytes.withUnsafeMutableBufferPointer { reference in
            for line in y {
                (reference.baseAddress! + line * bytesPerRow + x.lowerBound)
                    .update(from: pixels.base + line * pixels.stride + x.lowerBound, count: x.count)
            }
        }
    }

    private func cellRange(column: Int, row: Int) -> (x: Range<Int>, y: Range<Int>) {
        let left = min(column * cellBytes, bytesPerRow)
        let top = min(row * cellRows, rows)
        return (left..<min(left + cellBytes, bytesPerRow), top..<min(top + cellRows, rows))
    }
}
