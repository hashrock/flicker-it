import CoreGraphics

extension VideoChanges {
    /// 1 回の操作の後、次の操作までに、間を空けずに何度も変化したところ。
    func repeatedSettling(
        _ changes: [IndexedChange], gestures: [Gesture], operations: [UserOperation], operationWindow: Double
    ) -> [Finding] {
        let candidates = changes.filter { !$0.isCaretSized }

        return gestures.enumerated().compactMap { index, gesture in
            let nextStart = index + 1 < gestures.count ? gestures[index + 1].start : .infinity
            let reactions = candidates.filter {
                $0.change.start >= gesture.triggers[0] && $0.change.start < nextStart
                    && !isHoverHighlight($0.change, operations: operations, after: gesture.start)
            }
            let steps = ChangeStep.group(reactions)
            guard let first = steps.first,
                  let trigger = gesture.triggers.first(where: { (0...operationWindow).contains(first.start - $0) })
            else { return nil }

            let chain = settlingChain(steps, trigger: trigger)
            guard chain.count >= FindingThresholds.settlingSteps, let end = chain.map(\.end).max() else { return nil }
            let seconds = (end - trigger).formatted(.number.precision(.fractionLength(1)))
            return Finding(
                kind: .repeatedSettling, start: trigger, end: end,
                message: "\(gesture.kind.rawValue)の後、落ち着くまでに\(chain.count)回変化した(\(seconds)秒)",
                highlight: .regions(rects: chain.flatMap { $0.changes.map(\.change.region) }),
                evidence: chain.flatMap { $0.changes.map(\.index) })
        }
    }

    private func settlingChain(_ steps: [ChangeStep], trigger: Double) -> [ChangeStep] {
        var chain: [ChangeStep] = []
        var settledAt = steps[0].start
        for step in steps {
            guard step.start - settledAt <= FindingThresholds.settlingGap,
                  step.start - trigger <= FindingThresholds.settlingLimit
            else { break }
            chain.append(step)
            settledAt = max(settledAt, step.end)
        }
        return chain
    }

    private func isHoverHighlight(_ change: Change, operations: [UserOperation], after time: Double) -> Bool {
        change.initialArea <= FindingThresholds.settlingHoverArea
            && change.respondsToHover(operations.filter { $0.time > time && $0.time <= change.start })
    }
}
