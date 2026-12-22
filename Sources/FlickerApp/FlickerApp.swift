import SwiftUI

@main
struct FlickerApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        Window("flicker-it", id: "main") {
            ContentView(model: appDelegate.model)
                .frame(minWidth: 860, minHeight: 560)
                .onOpenURL { appDelegate.model.open($0) }
        }
        .defaultSize(width: 1180, height: 760)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // SwiftUI の @State は Xcode 付属のマクロが要るため、このアプリでは状態を Observable に置く
    let model = AppModel()

    /// メインウィンドウを閉じたときもここを通る
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.hasUnsavedRecording else { return .terminateNow }
        Task {
            await model.saveRecordingBeforeQuit()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
