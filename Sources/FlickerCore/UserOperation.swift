import CoreGraphics
import Foundation

/// ユーザーの操作。キーの種類は扱わない。
public struct UserOperation: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// ボタンを押した
        case click
        case drag
        /// ボタンを離した
        case release
        case scroll
        case key
        /// ボタンを押さずにポインタを動かした
        case move
    }

    /// 動画の先頭からの秒数
    public var time: Double
    public var kind: Kind
    /// ポインタの位置(動画のピクセル、左上原点)。move だけが持つ
    public var position: CGPoint?

    public init(time: Double, kind: Kind) {
        self.time = time
        self.kind = kind
    }

    public static func move(to position: CGPoint, time: Double) -> UserOperation {
        var operation = UserOperation(time: time, kind: .move)
        operation.position = position
        return operation
    }
}

/// 動画の隣に置く操作記録。ファイルがなければ「操作不明」で、空の記録(操作なし)とは区別する。
public struct OperationLog: Codable, Sendable {
    public var operations: [UserOperation]

    public init(operations: [UserOperation]) {
        self.operations = operations.sorted { $0.time < $1.time }
    }

    public static func url(forVideo video: URL) -> URL {
        video.deletingPathExtension().appendingPathExtension("operations.json")
    }

    public static func load(from url: URL) throws -> OperationLog {
        let log = try JSONDecoder().decode(OperationLog.self, from: Data(contentsOf: url))
        return OperationLog(operations: log.operations)
    }

    public static func load(besideVideo video: URL) throws -> OperationLog? {
        let url = url(forVideo: video)
        return FileManager.default.fileExists(atPath: url.path) ? try load(from: url) : nil
    }

    public func write(to url: URL) throws {
        try JSONEncoder.readable.encode(self).write(to: url, options: .atomic)
    }
}

extension JSONEncoder {
    static var readable: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}
