import AVFoundation
import FlickerCore
import ScreenCaptureKit

public enum RecordingError: LocalizedError {
    case noWindow
    case noFrames

    public var errorDescription: String? {
        switch self {
        case .noWindow: "録画するウィンドウを特定できませんでした。"
        case .noFrames: "画面を 1 枚も受け取れませんでした。画面収録の許可を確認してください。"
        }
    }
}

/// 1 つのウィンドウの録画。stop で動画と操作記録を保存する。
public final class WindowRecording: NSObject, @unchecked Sendable {
    public let videoURL: URL

    private let queue = DispatchQueue(label: "flicker-it.frames", qos: .userInitiated)
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let operations: OperationRecorder
    private let geometry = CurrentGeometry()
    private var windowWatch: (any DispatchSourceTimer)?
    private let onTargetChange: @Sendable (TargetVisibility) -> Void
    private var stream: SCStream?
    private var firstFrameTime: CMTime?
    private var lastFrameTime = CMTime.negativeInfinity

    /// - Parameter onTargetChange: 対象が見えなくなった・戻ったときと、gone で録画を続けられなくなったときに呼ばれる
    @MainActor public static func start(
        filter: SCContentFilter, saveTo videoURL: URL, onTargetChange: @escaping @Sendable (TargetVisibility) -> Void
    ) async throws -> WindowRecording {
        guard let window = filter.includedWindows.first, let app = window.owningApplication else {
            throw RecordingError.noWindow
        }
        let target = CaptureTarget(windowID: window.windowID, processID: app.processID)
        let configuration = SCStreamConfiguration()
        let scale = CGFloat(filter.pointPixelScale)
        configuration.width = evenPixels(filter.contentRect.width * scale)
        configuration.height = evenPixels(filter.contentRect.height * scale)
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        configuration.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true

        let recording = try WindowRecording(
            videoURL: videoURL, configuration: configuration, target: target, onTargetChange: onTargetChange)
        let stream = SCStream(filter: filter, configuration: configuration, delegate: recording)
        try stream.addStreamOutput(recording, type: .screen, sampleHandlerQueue: recording.queue)
        recording.stream = stream
        do {
            try await stream.startCapture()
            recording.watchVisibility(of: target)
            // macOS が対象に付ける「共有中」の印を、変化として記録しないように待つ
            try await Task.sleep(for: .milliseconds(500))
            try await recording.captureInitialImage(of: target, filter: filter, configuration: configuration)
        } catch {
            recording.windowWatch?.cancel()
            try? await stream.stopCapture()
            // 書きかけの空の動画も消える
            recording.writer.cancelWriting()
            throw error
        }
        return recording
    }

    private init(
        videoURL: URL, configuration: SCStreamConfiguration, target: CaptureTarget,
        onTargetChange: @escaping @Sendable (TargetVisibility) -> Void
    ) throws {
        self.videoURL = videoURL
        self.onTargetChange = onTargetChange
        writer = try AVAssetWriter(outputURL: videoURL, fileType: .mov)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: configuration.width,
            AVVideoHeightKey: configuration.height,
            AVVideoCompressionPropertiesKey: [AVVideoQualityKey: 0.8],
        ])
        input.expectsMediaDataInRealTime = true
        writer.add(input)
        operations = OperationRecorder(target: target, geometry: geometry)
        super.init()
        guard writer.startWriting() else { throw writer.error ?? RecordingError.noFrames }
    }

    /// 静止したウィンドウでは最初のフレームが届かないので、静止画を先頭に置く
    @MainActor
    private func captureInitialImage(
        of target: CaptureTarget, filter: SCContentFilter, configuration: SCStreamConfiguration
    ) async throws {
        let requested = HostClock.now
        let image = try await SCScreenshotManager.captureSampleBuffer(contentFilter: filter, configuration: configuration)
        let frame = try CMSampleBuffer(
            copying: image, withNewTiming: [CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: requested, decodeTimeStamp: .invalid)])
        if let windowFrame = target.windowFrame {
            geometry.update(FrameGeometry(windowFrame: windowFrame, pixelsPerPoint: CGFloat(filter.pointPixelScale)))
        }
        queue.sync {
            firstFrameTime = requested
            writer.startSession(atSourceTime: requested)
            append(frame)
        }
    }

    private func append(_ frame: CMSampleBuffer) {
        guard frame.presentationTimeStamp > lastFrameTime else { return }
        if input.isReadyForMoreMediaData {
            input.append(frame)
            lastFrameTime = frame.presentationTimeStamp
        }
    }

    /// ウィンドウが見えなくなっても ScreenCaptureKit は知らせてこないので、自分で確かめる
    private func watchVisibility(of target: CaptureTarget) {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        var last = TargetVisibility.onScreen
        timer.setEventHandler { [onTargetChange] in
            let current = target.visibility
            if current != last { onTargetChange(current) }
            last = current
        }
        timer.resume()
        windowWatch = timer
    }

    public func stop() async throws {
        windowWatch?.cancel()
        // 外から止められた後は失敗するが、それまでの録画は保存する
        try? await stream?.stopCapture()
        let end = HostClock.now
        let start = queue.sync { firstFrameTime }
        let log = operations.stop(videoStart: start ?? end)
        guard start != nil else {
            writer.cancelWriting()
            throw RecordingError.noFrames
        }
        input.markAsFinished()
        // 画面が止まっている間はフレームが来ないので、最後の画を停止時刻まで延ばす
        writer.endSession(atSourceTime: end)
        await writer.finishWriting()
        if let error = writer.error { throw error }
        try log.write(to: OperationLog.url(forVideo: videoURL))
    }

    private static func evenPixels(_ length: CGFloat) -> Int {
        max(2, Int(length / 2) * 2)
    }
}

extension WindowRecording: SCStreamOutput, SCStreamDelegate {
    public func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, firstFrameTime != nil, let info = sample.newImageInfo else { return }
        if let current = FrameGeometry(info) { geometry.update(current) }
        append(sample)
    }

    public func stream(_ stream: SCStream, didStopWithError error: any Error) {
        onTargetChange(.gone)
    }
}

extension CMSampleBuffer {
    /// 画面が変わったフレームの付属情報。変わっていなければ nil
    fileprivate var newImageInfo: [SCStreamFrameInfo: Any]? {
        guard imageBuffer != nil,
              let attachments = CMSampleBufferGetSampleAttachmentsArray(self, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
              let info = attachments.first,
              info[.status] as? Int == SCFrameStatus.complete.rawValue
        else { return nil }
        return info
    }
}
