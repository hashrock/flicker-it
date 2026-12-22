import FlickerCore
import SwiftUI

/// 根拠として残す、検出した変化の全件。
struct ChangeList: View {
    let review: Review
    let items: [Review.Item]

    var body: some View {
        DisclosureGroup("検出した変化(\(review.result.changes.count) 件)") {
            ForEach(causes, id: \.self) { cause in
                let matching = items.filter { $0.cause == cause }
                Text("\(cause.label)(\(matching.count) 件)").font(.caption).foregroundStyle(.secondary)
                ForEach(matching) { item in
                    Button { review.show(item.change) } label: { ChangeRow(item: item) }
                        .buttonStyle(.plain)
                }
            }
            let hiddenCount = review.result.changes.count - items.count
            if hiddenCount > 0 {
                Text("小さな変化を \(hiddenCount) 件隠しています").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var causes: [Cause] {
        review.operations == nil ? [.unknown] : [.spontaneous, .operation]
    }
}

private struct ChangeRow: View {
    let item: Review.Item

    var body: some View {
        HStack {
            RoundedRectangle(cornerRadius: 2).fill(item.cause.color).frame(width: 4)
            VStack(alignment: .leading) {
                Text(secondsText(item.change.start)).bold().monospacedDigit()
                Text("続いた時間 \(durationText)・面積 \(areaText(item.change.area))・強さ \(strengthText)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }

    private var durationText: String {
        item.change.duration == 0 ? "一瞬" : secondsText(item.change.duration)
    }

    private var strengthText: String {
        item.change.strength.formatted(.percent.precision(.fractionLength(0)))
    }
}
