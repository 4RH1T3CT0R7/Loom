import LoomCore
import XCTest

final class RevealMotionTests: XCTestCase {
    private func assert(_ curve: LoomCurve, _ samples: [(elapsed: Double, progress: Double)], line: UInt = #line) {
        for (elapsed, progress) in samples {
            XCTAssertEqual(curve.progress(at: elapsed), progress, accuracy: 0.0001, "after \(elapsed) s", line: line)
        }
    }

    func testANearRevealSpringsAndAFarOneRunsPastItsTarget() {
        assert(LoomRevealMotion.position(near: true), [(0, 0), (0.05, 0.3746), (0.1, 0.7342), (0.2, 0.9663), (0.3, 0.9965), (0.35, 1)])
        assert(LoomRevealMotion.position(near: false), [(0, 0), (0.05, 0.2913), (0.1, 0.5244), (0.2, 0.8444), (0.3, 0.9938), (0.33, 1.0048), (0.35, 1)])
    }

    func testAFlashSpringsForHalfASecond() {
        assert(LoomRevealMotion.flashCurve, [(0, 0), (0.1, 0.5448), (0.2, 0.8793), (0.5, 1)])
    }

    func testAScrollSettlesWithinItsDuration() {
        assert(LoomScrollNavigationPlan.spring(duration: LoomRevealMotion.duration), [(0, 0), (0.05, 0.3797), (0.1, 0.7397), (0.2, 0.9679), (0.3, 0.9967), (0.35, 1)])
        for duration in [0.05, 0.35, 2] {
            XCTAssertEqual(LoomScrollNavigationPlan.spring(duration: duration).progress(at: duration * 0.9999), 0.999, accuracy: 0.0001)
        }
        XCTAssertEqual(LoomScrollNavigationPlan.spring(duration: 0.01).kind, LoomScrollNavigationPlan.spring(duration: 0.05).kind)
    }
}
