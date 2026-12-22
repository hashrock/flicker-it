import CoreGraphics

/// ひと続きの操作。押して離すまで、続けたスクロールや入力を 1 つにまとめる。ポインタの移動は含まない。
struct Gesture {
    enum Kind: String {
        case click = "クリック"
        case drag = "ドラッグ"
        case scroll = "スクロール"
        case typing = "キー入力"
    }

    var kind: Kind
    var events: [UserOperation]

    var start: Double { events[0].time }
    var end: Double { events[events.count - 1].time }

    /// 反応の起点になる時刻。続けて行う操作の途中の変化は操作そのものへの追従なので、最後だけを起点とする
    var triggers: [Double] {
        kind == .click ? events.map(\.time) : [end]
    }

    /// - Parameter operations: 時刻順
    static func group(_ operations: [UserOperation]) -> [Gesture] {
        operations.reduce(into: []) { gestures, operation in
            guard let kind = Kind(operation.kind) else { return }
            if var last = gestures.last, last.continues(with: operation, kind: kind) {
                last.events.append(operation)
                if kind == .drag { last.kind = .drag }
                gestures[gestures.count - 1] = last
            } else {
                gestures.append(Gesture(kind: kind, events: [operation]))
            }
        }
    }

    private func continues(with next: UserOperation, kind nextKind: Kind) -> Bool {
        switch next.kind {
        case .click, .move: false
        // 押したままなら、どれだけ間が空いてもひと続き
        case .drag, .release: (kind == .click || kind == .drag) && events.last?.kind != .release
        case .scroll, .key: kind == nextKind && next.time - end <= FindingThresholds.gestureGap
        }
    }
}

extension Gesture.Kind {
    fileprivate init?(_ kind: UserOperation.Kind) {
        switch kind {
        case .click, .release: self = .click
        case .drag: self = .drag
        case .scroll: self = .scroll
        case .key: self = .typing
        case .move: return nil
        }
    }
}
