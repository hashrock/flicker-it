import CoreGraphics
import Foundation

/// 画面の一部が続けて変わった、ひとまとまりの出来事。
public struct Change: Codable, Equatable, Sendable {
    /// 最初に変わったフレームの時刻(秒)
    public var start: Double
    /// 最後に変わったフレームの時刻(秒)。一瞬で切り替わった変化は start と同じ
    public var end: Double
    /// 変わったセルを囲む矩形(動画のピクセル、左上原点)
    public var region: CGRect
    /// 画面全体に対する、変わったセルの割合(0...1)
    public var area: Double
    /// 最初のフレームで変わった範囲。広がる前の、変化が始まった場所を示す
    public var initialRegion: CGRect
    public var initialArea: Double
    /// 1 フレームでの画素の変化量の最大(0...1)
    public var strength: Double
    public var cells: CellMask

    public var duration: Double { end - start }
}

public struct CellGrid: Codable, Equatable, Sendable {
    public var columns: Int
    public var rows: Int
    public var cellSize: Int

    public init(videoWidth: Int, videoHeight: Int, cellSize: Int) {
        self.cellSize = cellSize
        columns = (videoWidth + cellSize - 1) / cellSize
        rows = (videoHeight + cellSize - 1) / cellSize
    }

    public var count: Int { columns * rows }
}

/// 行優先で 1 セル 1 ビット。JSON では base64 になる。
public struct CellMask: Codable, Equatable, Sendable {
    private var bits: Data

    init(_ cells: [Bool]) {
        bits = Data(count: (cells.count + 7) / 8)
        for (index, isSet) in cells.enumerated() where isSet {
            bits[index / 8] |= 1 << (index % 8)
        }
    }

    public subscript(index: Int) -> Bool {
        bits[index / 8] & (1 << (index % 8)) != 0
    }

    public init(from decoder: any Decoder) throws {
        bits = try decoder.singleValueContainer().decode(Data.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(bits)
    }
}
