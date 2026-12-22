import FlickerCore
import SwiftUI

/// 操作と変化を時間軸に並べる。変化の近くを押すとその開始時刻へ、それ以外は押した時刻へ飛ぶ。
struct TimelineView: View {
    private static let labelWidth: CGFloat = 76
    private static let laneHeight: CGFloat = 30
    private static let snapDistance: CGFloat = 6

    let review: Review
    let items: [Review.Item]

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .trailing, spacing: 0) {
                Text("操作").frame(height: Self.laneHeight)
                ForEach(causes, id: \.self) { cause in
                    Text(cause.label)
                        .bold(cause == .spontaneous)
                        .foregroundStyle(cause.color)
                        .frame(height: Self.laneHeight)
                }
            }
            .font(.caption)
            .frame(width: Self.labelWidth, alignment: .trailing)
            GeometryReader { geometry in
                lanes
                    .overlay(alignment: .leading) {
                        Rectangle().fill(.red).frame(width: 1.5)
                            .offset(x: x(review.time, width: geometry.size.width))
                    }
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { jump(to: $0.location, width: geometry.size.width) })
            }
        }
        .frame(height: Self.laneHeight * CGFloat(causes.count + 1))
    }

    private var causes: [Cause] {
        review.operations == nil ? [.unknown] : [.spontaneous, .operation]
    }

    private var lanes: some View {
        Canvas { context, size in
            for lane in 0...causes.count {
                let rect = laneRect(lane, width: size.width).insetBy(dx: 0, dy: 2)
                context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(.gray.opacity(0.12)))
            }
            if let operations = review.operations {
                for operation in operations {
                    let left = x(operation.time, width: size.width)
                    guard operation.kind != .move, operation.kind != .drag else {
                        // 途切れなく続くので、記号でなく下端の線で示す
                        let mark = CGRect(x: left, y: Self.laneHeight - 6, width: 1.5, height: 3)
                        context.fill(Path(mark), with: .color(.gray.opacity(operation.kind == .drag ? 1 : 0.4)))
                        continue
                    }
                    let icon = context.resolve(Text(Image(systemName: operation.kind.symbol)).font(.caption2))
                    context.draw(icon, at: CGPoint(x: left, y: Self.laneHeight / 2 - 2))
                }
            } else {
                context.draw(
                    Text("操作の記録がないため、変化の原因は判断できません").font(.caption).foregroundStyle(.secondary),
                    at: CGPoint(x: 8, y: Self.laneHeight / 2), anchor: .leading)
            }
            for item in items {
                guard let lane = causes.firstIndex(of: item.cause) else { continue }
                let left = x(item.change.start, width: size.width)
                let bar = CGRect(
                    x: left, y: laneRect(lane + 1, width: size.width).minY + 6,
                    width: max(4, x(item.change.end, width: size.width) - left), height: Self.laneHeight - 12)
                context.fill(
                    Path(roundedRect: bar, cornerRadius: 2),
                    with: .color(item.cause.color.opacity(item.cause == .operation ? 0.5 : 1)))
            }
        }
    }

    private func laneRect(_ lane: Int, width: CGFloat) -> CGRect {
        CGRect(x: 0, y: CGFloat(lane) * Self.laneHeight, width: width, height: Self.laneHeight)
    }

    private func x(_ time: Double, width: CGFloat) -> CGFloat {
        width * time / max(review.result.duration, 0.001)
    }

    private func jump(to point: CGPoint, width: CGFloat) {
        let lane = Int(point.y / Self.laneHeight) - 1
        let near = items.filter { item in
            causes.firstIndex(of: item.cause) == lane
                && point.x >= x(item.change.start, width: width) - Self.snapDistance
                && point.x <= x(item.change.end, width: width) + Self.snapDistance
        }
        let nearest = near.min {
            abs(x($0.change.start, width: width) - point.x) < abs(x($1.change.start, width: width) - point.x)
        }
        if let nearest {
            review.show(nearest.change)
        } else {
            review.seek(to: point.x / width * review.result.duration)
        }
    }
}
