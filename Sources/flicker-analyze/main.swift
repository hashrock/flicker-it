import FlickerCore
import Foundation

let usage = """
    使い方: flicker-analyze <動画> [--operations <JSON>] [--window <秒>] [--threshold <0-1>] [--output <JSON>]
      --operations  操作記録。省略時は動画の隣の <動画名>.operations.json を使い、なければ「操作不明」
      --window      操作から何秒以内に始まった変化を「操作による」とするか(既定 1.0)
      --threshold   変化とみなす画素差(既定 0.024)。圧縮の強い動画で誤検出が多ければ上げる
      --output      出力先。省略時は標準出力
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

var videoPath: String?
var operationsPath: String?
var outputPath: String?
var operationWindow = 1.0
var settings = AnalysisSettings()

var arguments = CommandLine.arguments.dropFirst()
while let argument = arguments.popFirst() {
    switch argument {
    case "--operations": operationsPath = arguments.popFirst() ?? { fail(usage) }()
    case "--output": outputPath = arguments.popFirst() ?? { fail(usage) }()
    case "--window":
        guard let seconds = arguments.popFirst().flatMap(Double.init), seconds >= 0 else { fail(usage) }
        operationWindow = seconds
    case "--threshold":
        guard let threshold = arguments.popFirst().flatMap(Double.init), threshold > 0 else { fail(usage) }
        settings.threshold = threshold
    default:
        guard videoPath == nil, !argument.hasPrefix("-") else { fail(usage) }
        videoPath = argument
    }
}
guard let videoPath else { fail(usage) }

do {
    let video = URL(filePath: videoPath)
    let log = try operationsPath.map { try OperationLog.load(from: URL(filePath: $0)) }
        ?? OperationLog.load(besideVideo: video)
    let changes = try await VideoAnalyzer.analyze(video, settings: settings)
    let json = try AnalysisReport(changes, operations: log?.operations, operationWindow: operationWindow).json()
    if let outputPath {
        try json.write(to: URL(filePath: outputPath), options: .atomic)
    } else {
        FileHandle.standardOutput.write(json + Data("\n".utf8))
    }
} catch {
    fail("解析できませんでした: \(error.localizedDescription)")
}
