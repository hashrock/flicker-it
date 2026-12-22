import FlickerCore
import SwiftUI

struct FindingList: View {
    let review: Review
    let items: [Review.Item]

    var body: some View {
        List {
            Section("指摘") {
                if let findings = review.findings {
                    if findings.isEmpty {
                        Text("指摘はありません").foregroundStyle(.secondary)
                    }
                    ForEach(findings.indices, id: \.self) { index in
                        let finding = findings[index]
                        Button { review.show(finding) } label: { FindingRow(finding: finding) }
                            .buttonStyle(.plain)
                            .listRowBackground(finding == review.selectedFinding ? Color.findingHighlight.opacity(0.15) : nil)
                    }
                } else {
                    Text("操作の記録がないため、指摘は出せません").foregroundStyle(.secondary)
                }
            }
            Section("根拠") {
                ChangeList(review: review, items: items)
            }
        }
    }
}

private struct FindingRow: View {
    let finding: Finding

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: finding.kind.symbol).foregroundStyle(Color.findingHighlight).frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.start.formatted(.number.precision(.fractionLength(1))) + "秒")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                Text(finding.message).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }
}
