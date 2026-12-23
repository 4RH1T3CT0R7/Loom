import Foundation

public struct LoomRevealGeometry: Equatable {
    public var viewport: CGFloat
    public var insetTop: CGFloat
    public var insetBottom: CGFloat
    public var contentHeight: CGFloat
    public var scale: CGFloat

    public init(viewport: CGFloat, insetTop: CGFloat, insetBottom: CGFloat, contentHeight: CGFloat, scale: CGFloat) {
        self.viewport = viewport
        self.insetTop = insetTop
        self.insetBottom = insetBottom
        self.contentHeight = contentHeight
        self.scale = scale
    }

    public func centeredOffset(rowY: CGFloat, rowHeight: CGFloat) -> CGFloat? {
        let height = max(0, viewport - insetBottom)
        let document = contentHeight - insetTop - insetBottom
        guard document >= height else { return nil }
        let rowMinY = rowY - insetTop
        var y: CGFloat
        if rowHeight > height {
            y = rowMinY
        } else if rowMinY + rowHeight > height / 2 {
            y = rowMinY - floor((height - rowHeight) / 2 * scale) / scale
        } else {
            y = 0
        }
        y = (min(max(y, -insetTop), document - height)).rounded()
        y = min(y, document - viewport + insetBottom)
        return min(max(0, y + insetTop), max(0, contentHeight - viewport))
    }
}
