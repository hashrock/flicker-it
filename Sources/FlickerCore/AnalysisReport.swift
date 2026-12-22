import Foundation

/// JSON に書き出す解析結果。
public struct AnalysisReport: Codable, Sendable {
    public struct Entry: Codable, Sendable {
        public var cause: Cause
        public var duration: Double
        public var change: Change
    }

    public var videoSize: CGSize
    public var duration: Double
    public var grid: CellGrid
    public var settings: AnalysisSettings
    public var operationWindow: Double
    /// 操作の記録がなければ null
    public var operations: [UserOperation]?
    public var changes: [Entry]

    public init(_ video: VideoChanges, operations: [UserOperation]?, operationWindow: Double) {
        videoSize = video.videoSize
        duration = video.duration
        grid = video.grid
        settings = video.settings
        self.operationWindow = operationWindow
        self.operations = operations
        changes = video.changes.map {
            Entry(
                cause: $0.cause(operations: operations, operationWindow: operationWindow),
                duration: $0.duration, change: $0)
        }
    }

    public func json() throws -> Data {
        try JSONEncoder.readable.encode(self)
    }
}
