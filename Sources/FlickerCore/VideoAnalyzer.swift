import AVFoundation

public struct AnalysisSettings: Codable, Equatable, Sendable {
    /// 比較の単位(動画のピクセル、偶数)
    public var cellSize = 16
    /// セル内の画素の平均変化量がこれ以上なら変化とみなす(0...1)
    public var threshold = 0.024
    /// 同じ場所の変化がこの秒数以内に続けば、ひとつの変化とみなす
    public var mergeGap = 0.3

    public init() {}
}

public struct VideoChanges: Codable, Sendable {
    public var videoSize: CGSize
    public var duration: Double
    public var grid: CellGrid
    public var settings: AnalysisSettings
    public var changes: [Change]
}

public enum AnalysisError: LocalizedError {
    case noVideoTrack
    case unreadable(String)

    public var errorDescription: String? {
        switch self {
        case .noVideoTrack: "動画の映像が見つかりません。"
        case .unreadable(let reason): "動画を読み取れません: \(reason)"
        }
    }
}

public enum VideoAnalyzer {
    @concurrent
    public static func analyze(
        _ url: URL, settings: AnalysisSettings = .init(), progress: @Sendable (Double) -> Void = { _ in }
    ) async throws -> VideoChanges {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw AnalysisError.noVideoTrack
        }
        let duration = try await asset.load(.duration).seconds

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else {
            throw AnalysisError.unreadable(reader.error?.localizedDescription ?? "不明")
        }

        var pipeline: (comparator: FrameComparator, tracker: ChangeTracker, size: CGSize)?
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let frame = sample.imageBuffer else { continue }
            let time = sample.presentationTimeStamp.seconds
            if pipeline == nil {
                let (width, height) = (CVPixelBufferGetWidth(frame), CVPixelBufferGetHeight(frame))
                let size = CGSize(width: width, height: height)
                let comparator = FrameComparator(
                    videoWidth: width, videoHeight: height,
                    cellSize: settings.cellSize, threshold: settings.threshold)
                pipeline = (comparator, ChangeTracker(grid: comparator.grid, videoSize: size, mergeGap: settings.mergeGap), size)
            }
            let cells = pipeline!.comparator.changedCells(in: frame)
            pipeline!.tracker.add(changedCells: cells, at: time)
            progress(min(1, time / max(duration, 0.001)))
        }
        guard reader.status == .completed, var pipeline else {
            throw AnalysisError.unreadable(reader.error?.localizedDescription ?? "フレームがありません")
        }
        return VideoChanges(
            videoSize: pipeline.size, duration: duration, grid: pipeline.comparator.grid,
            settings: settings, changes: pipeline.tracker.finish())
    }
}
