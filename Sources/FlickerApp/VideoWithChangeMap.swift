import AVFoundation
import FlickerCore
import SwiftUI

enum ChangeMapRange: CaseIterable {
    case current, whole, hidden

    var label: String {
        switch self {
        case .current: "今の変化"
        case .whole: "全期間"
        case .hidden: "なし"
        }
    }
}

struct VideoWithChangeMap: View {
    /// 一瞬の変化も目で追えるように、終わった後も残す秒数
    private static let afterglow = 0.6

    let review: Review
    let items: [Review.Item]

    var body: some View {
        PlayerView(player: review.player)
            .overlay {
                Canvas { context, size in
                    let scale = size.width / review.result.videoSize.width
                    context.scaleBy(x: scale, y: scale)
                    for item in visibleItems {
                        context.fill(review.outlines[item.id].path, with: .color(item.cause.color.opacity(fillOpacity)))
                        if review.mapRange == .current {
                            context.stroke(
                                Path(item.change.region), with: .color(item.cause.color),
                                lineWidth: (item.cause == .operation ? 1.5 : 4) / scale)
                        }
                    }
                }
            }
            .aspectRatio(review.result.videoSize, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
    }

    /// 全期間では、何度も変わった場所ほど濃く重なる
    private var fillOpacity: Double { review.mapRange == .whole ? 0.2 : 0.35 }

    private var visibleItems: [Review.Item] {
        switch review.mapRange {
        case .hidden: []
        case .whole: items
        case .current:
            items.filter { $0.change.start <= review.time + 0.001 && review.time <= $0.change.end + Self.afterglow }
        }
    }
}

private struct PlayerView: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.layer = AVPlayerLayer(player: player)
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
