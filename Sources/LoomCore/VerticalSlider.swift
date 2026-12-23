import Foundation

public struct LoomVerticalSlider {
    public let content: CGRect
    public let knob: CGFloat
    public let top: CGFloat
    public let length: CGFloat

    public init(size: CGSize, padding: Insets) {
        content = CGRect(x: padding.leading, y: padding.top, width: max(0, size.width - padding.horizontal), height: max(0, size.height - padding.vertical))
        knob = content.width
        top = content.minY + knob / 2
        length = max(0, content.height - knob)
    }

    public func knobFrame(at fraction: CGFloat, scale: CGFloat) -> CGRect {
        let scale = max(1, scale)
        let x = content.midX - knob / 2, y = top - knob / 2 + (1 - fraction) * length
        return CGRect(x: (x * scale).rounded(.down) / scale, y: (y * scale).rounded() / scale, width: knob, height: knob)
    }

    public func nudged(_ fraction: Double, by points: CGFloat) -> Double? {
        length > 0 && points != 0 ? max(0, min(1, fraction + Double(points / length))) : nil
    }

    public func clicked(at y: CGFloat, step: Double?, span: Double) -> Double? {
        guard length > 0 else { return nil }
        var fromTop = Double((y - top) / length)
        if let step, step > 0, span > 0 {
            let unit = step / span
            fromTop = (fromTop / unit).rounded() * unit
        }
        return max(0, min(1, 1 - fromTop))
    }
}
