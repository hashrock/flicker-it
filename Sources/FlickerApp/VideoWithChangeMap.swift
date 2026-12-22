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
                    if let finding = review.selectedFinding {
                        draw(finding.highlight, in: context, scale: scale)
                    }
                }
            }
            .aspectRatio(review.result.videoSize, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
    }

    private func draw(_ highlight: Finding.Highlight, in context: GraphicsContext, scale: CGFloat) {
        let line = 4 / scale
        switch highlight {
        case .regions(let regions):
            for region in regions {
                context.fill(Path(region), with: .color(.findingHighlight.opacity(0.2)))
                context.stroke(Path(region), with: .color(.findingHighlight), lineWidth: line)
            }
        case .path(let from, let to):
            let path = Path { $0.move(to: from); $0.addLine(to: to) }
            context.stroke(path, with: .color(.findingHighlight), lineWidth: line)
            // 輪が始点、塗りつぶしが終点
            context.stroke(circle(at: from, radius: 10 / scale), with: .color(.findingHighlight), lineWidth: line)
            context.fill(circle(at: to, radius: 12 / scale), with: .color(.findingHighlight))
        }
    }

    private func circle(at center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    /// 全期間では、何度も変わった場所ほど濃く重なる
    private var fillOpacity: Double { review.mapRange == .whole ? 0.2 : 0.35 }

    private var visibleItems: [Review.Item] {
        switch review.mapRange {
        case .hidden: []
        case .whole: items
        // 指摘を見ている間は、その場所だけを示す
        case .current where review.selectedFinding != nil: []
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
