import CoreGraphics

extension CGRect {
    func isSamePlace(as other: CGRect) -> Bool {
        let common = intersection(other)
        let whole = width * height + other.width * other.height - common.width * common.height
        return whole > 0 && common.width * common.height / whole >= FindingThresholds.samePlaceOverlap
    }
}

extension CGSize {
    var diagonal: CGFloat { hypot(width, height) }

    /// 画面を縦横 3 つずつに分けた呼び名
    func placeName(of point: CGPoint) -> String {
        let column = min(2, max(0, Int(point.x / width * 3)))
        let row = min(2, max(0, Int(point.y / height * 3)))
        return [
            ["左上", "上のほう", "右上"],
            ["左のほう", "中央", "右のほう"],
            ["左下", "下のほう", "右下"],
        ][row][column]
    }

    func placeName(of region: CGRect) -> String {
        let isWide = region.width * region.height >= width * height / 2
        return isWide ? "画面の広い範囲" : placeName(of: CGPoint(x: region.midX, y: region.midY))
    }
}
