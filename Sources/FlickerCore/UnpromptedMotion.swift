import CoreGraphics

extension VideoChanges {
    /// 操作していないのに動いた箇所。同じ場所のくり返しは 1 件にする。
    func unpromptedMotion(_ spontaneous: [IndexedChange]) -> [Finding] {
        // 文字カーソルは入力につれて場所が変わるので、小さな変化は場所を問わずまとめる
        let small = spontaneous.filter(\.isCaretSized)
        let steps = ChangeStep.group(spontaneous.filter { !$0.isCaretSized })
        return groupByPlace(steps).map { motion($0, subject: videoSize.placeName(of: $0[0].region)) }
            + (small.isEmpty ? [] : [smallMotion(ChangeStep.group(small))])
    }

    private func smallMotion(_ steps: [ChangeStep]) -> Finding {
        let places = groupByPlace(steps)
        let subject = places.count == 1
            ? videoSize.placeName(of: steps[0].region) + "の小さな箇所" : "\(places.count)か所の小さな箇所"
        return motion(steps, subject: subject)
    }

    private func motion(_ steps: [ChangeStep], subject: String) -> Finding {
        let count = steps.count == 1 ? "" : "(\(steps.count)回)"
        return Finding(
            kind: .unpromptedMotion, start: steps[0].start, end: steps.map(\.end).max() ?? steps[0].end,
            message: "操作していないのに\(subject)が動いた\(count)",
            highlight: .regions(rects: groupByPlace(steps).flatMap { $0[0].changes.map(\.change.region) }),
            evidence: steps.flatMap { $0.changes.map(\.index) })
    }

    private func groupByPlace(_ steps: [ChangeStep]) -> [[ChangeStep]] {
        steps.reduce(into: []) { groups, step in
            if let same = groups.firstIndex(where: { $0[0].region.isSamePlace(as: step.region) }) {
                groups[same].append(step)
            } else {
                groups.append([step])
            }
        }
    }
}
