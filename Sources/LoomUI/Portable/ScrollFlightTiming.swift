import Foundation
import LoomCore

enum LoomScrollFlightTiming {
    static let counterKeyPruneThreshold = 32
    static let glidePinHoldDuration: TimeInterval = 3600

    struct GlideKeyframes: Equatable {
        let span: TimeInterval
        let offsets: [CGFloat]
        let keyTimes: [Double]
    }

    static func glideKeyframes(_ track: LoomGlideTrack, hold: TimeInterval = LoomGlidePlan.hold) -> GlideKeyframes? {
        guard let first = track.times.first, let last = track.times.last else { return nil }
        let span = max(last - first, 0) + hold
        let offsets = track.offsets.map { -$0 - track.position }
        let keyTimes = track.times.map { ($0 - first) / span } + [1]
        return GlideKeyframes(span: span, offsets: offsets, keyTimes: keyTimes)
    }

    static func trackingBlendFrom(moved: CGFloat, existing: LoomTrackingBlend?, at start: TimeInterval) -> CGFloat {
        moved + (existing?.remaining(at: start) ?? 0)
    }

    static func shouldPruneCounterKeys(count: Int) -> Bool {
        count > counterKeyPruneThreshold
    }

    static func revealDisplacement(from p0: CGFloat, target: CGFloat, scale: CGFloat) -> CGFloat {
        let s = max(1, scale)
        return (p0 * s).rounded() / s - (-target * s).rounded() / s
    }
}
