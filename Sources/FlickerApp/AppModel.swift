import AppKit
import FlickerCapture
import FlickerCore
import Observation
import ScreenCaptureKit

@MainActor @Observable
final class AppModel {
    enum Phase {
        case start
        case choosingWindow
        case recording(since: Date)
        case saving
        case analyzing(progress: Double)
        case review(Review)
    }

    private(set) var phase = Phase.start
    private(set) var isTargetOffScreen = false
    var errorMessage: String?

    private let windowPicker = WindowPicker()
    private var recording: WindowRecording?
    private var saving: Task<Void, Never>?
    private var analysis: Task<Void, Never>?

    var canStartNewSession: Bool {
        switch phase {
        case .start, .review: true
        case .choosingWindow, .recording, .saving, .analyzing: false
        }
    }

    // MARK: 録画

    func chooseWindowAndRecord() {
        guard canStartNewSession else { return }
        phase = .choosingWindow
        Task {
            do {
                guard let filter = try await windowPicker.pick() else {
                    phase = .start
                    return
                }
                recording = try await WindowRecording.start(filter: filter, saveTo: try newVideoURL()) { visibility in
                    Task { @MainActor in self.targetChanged(to: visibility) }
                }
                isTargetOffScreen = false
                phase = .recording(since: .now)
            } catch {
                fail("録画を始められませんでした。", error)
            }
        }
    }

    private func targetChanged(to visibility: TargetVisibility) {
        isTargetOffScreen = visibility == .offScreen
        if visibility == .gone { stopRecording() }
    }

    func stopRecording() {
        guard let recording else { return }
        self.recording = nil
        phase = .saving
        saving = Task {
            do {
                try await recording.stop()
                analyze(recording.videoURL, savesReport: true)
            } catch {
                fail("録画を保存できませんでした。", error)
            }
            saving = nil
        }
    }

    var hasUnsavedRecording: Bool { recording != nil || saving != nil }

    func saveRecordingBeforeQuit() async {
        stopRecording()
        await saving?.value
    }

    private func newVideoURL() throws -> URL {
        let folder = URL.moviesDirectory.appending(path: "flicker-it")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        return folder.appending(path: formatter.string(from: .now) + ".mov")
    }

    // MARK: 解析

    func chooseVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie]
        if panel.runModal() == .OK, let url = panel.url { open(url) }
    }

    func open(_ video: URL) {
        guard canStartNewSession else { return }
        analyze(video, savesReport: false)
    }

    func cancelAnalysis() {
        analysis?.cancel()
    }

    private func analyze(_ video: URL, savesReport: Bool) {
        phase = .analyzing(progress: 0)
        analysis = Task {
            do {
                let operations = try OperationLog.load(besideVideo: video)?.operations
                let (updates, continuation) = AsyncStream.makeStream(of: Double.self, bufferingPolicy: .bufferingNewest(1))
                async let result = VideoAnalyzer.analyze(video) { continuation.yield($0) }
                let showProgress = Task {
                    for await progress in updates {
                        if case .analyzing = phase { phase = .analyzing(progress: progress) }
                    }
                }
                defer { showProgress.cancel() }
                let review = Review(video: video, result: try await result, operations: operations)
                if savesReport {
                    try review.reportJSON().write(
                        to: video.deletingPathExtension().appendingPathExtension("changes.json"), options: .atomic)
                }
                phase = .review(review)
            } catch is CancellationError {
                phase = .start
            } catch {
                fail("解析できませんでした。", error)
            }
        }
    }

    func exportReport(of review: Review) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = review.video.deletingPathExtension().lastPathComponent + ".changes.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try review.reportJSON().write(to: url, options: .atomic)
        } catch {
            errorMessage = "書き出せませんでした。\n" + error.localizedDescription
        }
    }

    private func fail(_ message: String, _ error: any Error) {
        errorMessage = message + "\n" + error.localizedDescription
        phase = .start
    }
}
