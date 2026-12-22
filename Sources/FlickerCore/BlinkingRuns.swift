extension VideoChanges {
    /// 同じ場所でほぼ等間隔に続く変化。点滅や、秒を刻む表示など。
    func blinkingRuns(_ changes: [IndexedChange]) -> [Set<Int>] {
        var places: [[IndexedChange]] = []
        for item in changes {
            if let same = places.firstIndex(where: { $0[0].change.region.isSamePlace(as: item.change.region) }) {
                places[same].append(item)
            } else {
                places.append([item])
            }
        }
        return places.flatMap(regularRuns)
    }

    private func regularRuns(_ changes: [IndexedChange]) -> [Set<Int>] {
        let count = FindingThresholds.blinkCount
        guard changes.count >= count else { return [] }
        return (0...(changes.count - count)).compactMap { first in
            let run = Array(changes[first..<first + count])
            let intervals = zip(run, run.dropFirst()).map { $1.change.start - $0.change.start }
            // 点いている時間と消えている時間は違ってよいので、1 つおきに比べる
            let isRegular = zip(intervals, intervals.dropFirst(2)).allSatisfy {
                abs($0 - $1) <= $0 * FindingThresholds.blinkIntervalTolerance
            }
            return isRegular ? Set(run.map(\.index)) : nil
        }
    }
}
