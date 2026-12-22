import SwiftUI

struct ContentView: View {
    @Bindable var model: AppModel

    var body: some View {
        Group {
            switch model.phase {
            case .start:
                StartView(model: model)
            case .choosingWindow:
                ProgressView("録画するウィンドウを選んでください")
            case .recording(let since):
                RecordingView(since: since, isTargetOffScreen: model.isTargetOffScreen, stop: model.stopRecording)
            case .saving:
                ProgressView("保存しています")
            case .analyzing(let progress):
                VStack {
                    ProgressView("変化を探しています", value: progress).frame(width: 280)
                    Button("キャンセル", action: model.cancelAnalysis)
                }
            case .review(let review):
                ReviewView(review: review, exportReport: { model.exportReport(of: review) }).id(ObjectIdentifier(review))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar {
            Button("ウィンドウを録画", systemImage: "record.circle", action: model.chooseWindowAndRecord)
                .disabled(!model.canStartNewSession)
            Button("動画を開く", systemImage: "folder", action: model.chooseVideo)
                .keyboardShortcut("o")
                .disabled(!model.canStartNewSession)
        }
        .alert("エラー", isPresented: Binding { model.errorMessage != nil } set: { _ in model.errorMessage = nil }) {
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

private struct StartView: View {
    let model: AppModel

    var body: some View {
        ContentUnavailableView {
            Label("操作していないのに動いた箇所を探す", systemImage: "sparkle.magnifyingglass")
        } description: {
            Text("ウィンドウを録画すると、クリックやキー入力の後に起きた変化と、勝手に起きた変化を分けて表示します。\nどのキーを押したかは記録しません。")
        } actions: {
            Button("ウィンドウを録画", action: model.chooseWindowAndRecord).buttonStyle(.borderedProminent)
            Button("動画を開く", action: model.chooseVideo)
        }
    }
}

private struct RecordingView: View {
    let since: Date
    let isTargetOffScreen: Bool
    let stop: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Label { Text(since, style: .timer).monospacedDigit() } icon: {
                Image(systemName: "record.circle.fill").foregroundStyle(.red)
            }
            .font(.largeTitle)
            Text("録画中です。対象のウィンドウをいつもどおり操作してください。").foregroundStyle(.secondary)
            if isTargetOffScreen {
                Label("対象のウィンドウが見えません。閉じた場合は停止してください。ここまでの録画は残ります。", systemImage: "eye.slash")
                    .foregroundStyle(.orange)
            }
            Button("停止して解析", action: stop)
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }
}
