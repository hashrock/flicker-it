import CoreGraphics

extension VideoChanges {
    /// 続けてクリックした 2 点が離れているところ。同じ方向の往復は 1 件にする。
    func distantClicks(_ gestures: [Gesture]) -> [Finding] {
        struct Trip {
            var from: UserOperation
            var to: UserOperation
            var start: CGPoint
            var end: CGPoint
            var ratio: Double
        }

        let frame = CGRect(origin: .zero, size: videoSize)
        let clicksAndDrags = gestures.filter { $0.kind == .click || $0.kind == .drag }
        let trips = zip(clicksAndDrags, clicksAndDrags.dropFirst()).compactMap { first, second -> Trip? in
            guard first.kind == .click, second.kind == .click,
                  let start = first.events[0].position, frame.contains(start),
                  let end = second.events[0].position, frame.contains(end),
                  second.start - first.start <= FindingThresholds.clickInterval
            else { return nil }
            let ratio = hypot(end.x - start.x, end.y - start.y) / videoSize.diagonal
            guard ratio >= FindingThresholds.clickDistance else { return nil }
            return Trip(from: first.events[0], to: second.events[0], start: start, end: end, ratio: ratio)
        }

        let routes = Dictionary(grouping: trips) {
            "\(videoSize.placeName(of: $0.start))から\(videoSize.placeName(of: $0.end))へ"
        }
        return routes.map { route, trips in
            let longest = trips.max { $0.ratio < $1.ratio }!
            let percent = longest.ratio.formatted(.percent.precision(.fractionLength(0)))
            let detail = trips.count == 1 ? "対角線の\(percent)" : "\(trips.count)回、最も遠いときで対角線の\(percent)"
            return Finding(
                kind: .distantClicks, start: longest.from.time, end: longest.to.time,
                message: "クリックの位置が\(route)離れた(\(detail))",
                highlight: .path(from: longest.start, to: longest.end), evidence: [])
        }
    }
}
