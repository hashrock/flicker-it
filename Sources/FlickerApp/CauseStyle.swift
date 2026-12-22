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

extension Color {
    static let findingHighlight = Color.pink
}

extension Finding.Kind {
    var symbol: String {
        switch self {
        case .unpromptedMotion: "sparkles"
        case .repeatedSettling: "arrow.triangle.2.circlepath"
        case .distantClicks: "arrow.up.left.and.arrow.down.right"
        }
    }
}

func secondsText(_ seconds: Double) -> String {
    seconds.formatted(.number.precision(.fractionLength(2))) + " 秒"
}
