import FlickerCore
import SwiftUI

struct ReviewView: View {
    @Bindable var review: Review
    let exportReport: () -> Void

    var body: some View {
        let items = review.items
        HSplitView {
            VStack(spacing: 0) {
                VideoWithChangeMap(review: review, items: items)
                Divider()
                VStack(alignment: .leading, spacing: 12) {
                    playbackControls
                    TimelineView(review: review, items: items)
                    filters
                }
                .padding(12)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minWidth: 520)
            FindingList(review: review, items: items)
                .frame(minWidth: 250, idealWidth: 290, maxWidth: 420)
        }
        .navigationSubtitle(review.video.lastPathComponent)
        .onDisappear { review.player.pause() }
        .toolbar {
            Button("JSON を書き出す", systemImage: "square.and.arrow.up", action: exportReport)
        }
    }

    private var playbackControls: some View {
        HStack(spacing: 16) {
            Button(review.isPlaying ? "一時停止" : "再生", systemImage: review.isPlaying ? "pause.fill" : "play.fill") {
                review.togglePlayback()
            }
            .labelStyle(.iconOnly)
            .keyboardShortcut(.space, modifiers: [])
            Text("\(secondsText(review.time)) / \(secondsText(review.result.duration))").monospacedDigit()
            Spacer()
            Picker("変化マップ", selection: $review.mapRange) {
                ForEach(ChangeMapRange.allCases, id: \.self) { Text($0.label) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }
    }

    private var filters: some View {
        HStack(spacing: 24) {
            LabeledSlider(
                title: "操作による変化とみなす時間", value: $review.operationWindow, range: 0.1...3,
                text: secondsText(review.operationWindow))
            .disabled(review.operations == nil)
            LabeledSlider(
                title: "隠す変化の大きさ", value: $review.minimumArea, range: 0...0.02,
                text: areaText(review.minimumArea) + " 未満")
        }
    }
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(title): \(text)").font(.caption).monospacedDigit()
            Slider(value: $value, in: range) { Text(title) }.labelsHidden().controlSize(.small)
        }
        .frame(maxWidth: 260)
    }
}

func areaText(_ area: Double) -> String {
    area.formatted(.percent.precision(.fractionLength(area < 0.1 ? 2 : 0)))
}
