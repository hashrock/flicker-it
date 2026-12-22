import FlickerCore
import SwiftUI

extension Cause {
    var label: String {
        switch self {
        case .spontaneous: "自発的"
        case .operation: "操作による"
        case .unknown: "操作不明"
        }
    }

    var sectionTitle: String {
        switch self {
        case .spontaneous: "自発的な変化"
        case .operation: "操作による変化"
        case .unknown: "変化(操作不明)"
        }
    }

    var color: Color {
        switch self {
        case .spontaneous: .orange
        case .operation: .blue
        case .unknown: .purple
        }
    }
}

extension UserOperation.Kind {
    var symbol: String {
        switch self {
        case .click: "cursorarrow.click"
        case .drag: "hand.draw"
        case .release: "cursorarrow.rays"
        case .scroll: "arrow.up.and.down"
        case .key: "keyboard"
        case .move: "cursorarrow"
        }
    }
}

func secondsText(_ seconds: Double) -> String {
    seconds.formatted(.number.precision(.fractionLength(2))) + " 秒"
}
