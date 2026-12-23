import Foundation
import LoomBenchScenes
import LoomCore

final class Measurer: TextMeasurer {
    func measureText(_ element: Element, maxWidth: CGFloat) -> CGSize {
        let size = element.effectiveFont.size ?? 13, whole = CGFloat(element.style.text.utf8.count) * size / 2
        guard maxWidth.isFinite, maxWidth > 0, whole > maxWidth else { return CGSize(width: whole, height: size * 1.25) }
        return CGSize(width: maxWidth, height: (whole / maxWidth).rounded(.up) * size * 1.25)
    }

    func imageSize(_ element: Element) -> CGSize { CGSize(width: 24, height: 24) }
}

final class Stage: SceneStage {
    var data: SeededData
    private var size: CGSize
    private let session: LoomLayoutSession
    private weak var scroller: Element?

    init(_ scenario: Scenario) throws {
        data = SeededData(seed: scenario.seed)
        size = scenario.size
        session = LoomLayoutSession(document: try scenario.document(), state: scenario.state(&data), measurer: Measurer(), trust: .app, visibleRowsOnly: true)
    }

    func frame() { _ = session.layout(in: size) }

    func hash() -> String {
        var hash: UInt64 = 0xcbf29ce484222325, count = 0
        func add(_ value: CGFloat) { hash = (hash ^ Double(value).bitPattern) &* 0x100000001b3 }
        session.runtime.root.forEachDescendant { e in
            count += 1
            for value in [e.frame.minX, e.frame.minY, e.frame.width, e.frame.height, e.scrollOffset.y] { add(value) }
        }
        return "\(count) elements \(String(hash, radix: 16))"
    }

    func set(_ slot: String, _ value: Value, animation: Double) {
        if animation > 0 { session.runtime.animateNextFlush(animation) }
        session.runtime.set(slot, value)
    }

    func apply(_ slot: String, _ operations: [LoomListOp], animation: Double) {
        if animation > 0 { session.runtime.animateNextFlush(animation) }
        _ = session.runtime.applyListOps(slot, operations)
    }

    func count(_ slot: String) -> Int { session.runtime.value(of: slot)?.asList?.count ?? 0 }

    func wheel(_ dy: Double, dx: Double, phase: Int64, at point: CGPoint) {
        if scroller?.parent == nil {
            var best: Element?
            session.runtime.root.forEachDescendant { e in
                if e.kind == .scroll, e.maxScrollOffset > 0, e.frame.width * e.frame.height > (best.map { $0.frame.width * $0.frame.height } ?? 0) { best = e }
            }
            scroller = best
        }
        guard let scroller else { return }
        scroller.scrollOffset.y = min(max(0, scroller.scrollOffset.y - CGFloat(dy)), scroller.maxScrollOffset)
    }

    func hover(at point: CGPoint) {}
    func press(at point: CGPoint) {}
    func drag(to point: CGPoint) {}
    func beginResize() {}
    func resize(to size: CGSize) { self.size = size }
    func switchTheme(dark: Bool) {}
}

let arguments = CommandLine.arguments, checks = arguments[1] == "check", frames = Int(arguments[3]) ?? 240
let scenario = try Scenario.named(arguments[2]), stage = try Stage(scenario)
for _ in 0..<30 { stage.frame() }
speedMark()
for index in 0..<frames {
    scenario.step(stage, index)
    stage.frame()
    if checks, index % 20 == 19 { print(index, stage.hash()) }
}
speedMark()
