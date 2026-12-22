import ScreenCaptureKit

/// システム標準の選択画面でウィンドウを 1 つ選んでもらう。
@MainActor
final class WindowPicker: NSObject {
    private var continuation: CheckedContinuation<SCContentFilter?, any Error>?

    /// キャンセルされたら nil
    func pick() async throws -> SCContentFilter? {
        let picker = SCContentSharingPicker.shared
        var configuration = SCContentSharingPickerConfiguration()
        configuration.allowedPickerModes = .singleWindow
        configuration.allowsChangingSelectedContent = false
        picker.defaultConfiguration = configuration
        picker.add(self)
        picker.isActive = true
        defer {
            picker.remove(self)
            picker.isActive = false
        }
        return try await withCheckedThrowingContinuation {
            continuation = $0
            picker.present(using: .window)
        }
    }

    private func finish(_ result: sending Result<SCContentFilter?, any Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }
}

extension WindowPicker: SCContentSharingPickerObserver {
    nonisolated func contentSharingPicker(
        _ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?
    ) {
        nonisolated(unsafe) let filter = filter
        Task { @MainActor in finish(.success(filter)) }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in finish(.success(nil)) }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: any Error) {
        Task { @MainActor in finish(.failure(error)) }
    }
}
