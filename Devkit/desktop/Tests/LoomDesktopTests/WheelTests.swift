@testable import LoomDesktop
import LoomCompiler
import LoomCore
import XCTest

final class WheelTests: XCTestCase {
    func testOnScrollAndSwallowsScrollStopTheWheel() throws {
        let list = """
        ScrollView {
            VStack(spacing: 0) {
                Rect().frame(width: 100, height: 50).onScroll { emit("wheel") }
                Rect().frame(width: 100, height: 400)
            }
        }.frame(width: 100, height: 100)
        """
        func wheel(_ source: String, at y: CGFloat) throws -> (offset: CGFloat?, events: [String]) {
            let size = CGSize(width: 100, height: 100), point = CGPoint(x: 50, y: y)
            let screen = try Screen(document: try LoomCompiler.compile(source), title: "", size: size, state: [:])
            var events: [String] = []
            screen.emitted = { name, _ in
                events.append(name)
                return true
            }
            screen.frame(size, scale: 1, time: 0)
            screen.scroll(point, dx: 0, dy: -20, precise: true)
            return (screen.hit(point) { $0.kind == .scroll }?.element.scrollOffset.y, events)
        }

        let handled = try wheel(list, at: 25)
        XCTAssertEqual(handled.offset, 0)
        XCTAssertEqual(handled.events, ["wheel"])
        let passed = try wheel(list, at: 75)
        XCTAssertGreaterThan(try XCTUnwrap(passed.offset), 0)

        let covered = "ZStack { \(list)\nRect().frame(width: 100, height: 100).swallowsScroll() }"
        XCTAssertEqual(try wheel(covered, at: 75).offset, 0)

        let below = "ZStack { Rect().frame(width: 100, height: 100).onScroll { emit(\"wheel\") }.yieldsToControls()\n\(list) }"
        let yielded = try wheel(below, at: 75)
        XCTAssertGreaterThan(try XCTUnwrap(yielded.offset), 0)
        XCTAssertEqual(yielded.events, [])
    }

    func testAViewMovedByOnScrollFollowsTheFingersInSpiteOfItsAnimation() throws {
        let size = CGSize(width: 100, height: 100), point = CGPoint(x: 50, y: 50)
        let document = try LoomCompiler.compile("""
        state pos = 0
        ZStack(alignment: .topLeading) {
            ZStack { Image("face").frame(width: 40, height: 40) }.frame(width: 40, height: 40)
                .offset(y: pos).animation(duration: 1, curve: "linear")
        }.frame(width: 100, height: 100).onScroll { pos = pos + dy }
        """)
        let screen = try Screen(document: document, title: "", size: size, state: [:])
        var top: CGFloat?
        screen.draw { _, canvas, rect in
            top = canvas.t.bounds(rect).minY
            return true
        }
        screen.frame(size, scale: 1, time: 0)
        screen.scroll(point, dx: 0, dy: 20, precise: true)
        screen.frame(size, scale: 1, time: 0.1)
        XCTAssertEqual(try XCTUnwrap(top), 20, accuracy: 0.001)
        XCTAssertTrue(screen.glide(point, dx: 0, dy: 10))
        screen.frame(size, scale: 1, time: 0.2)
        XCTAssertEqual(try XCTUnwrap(top), 30, accuracy: 0.001)
    }

    func testOnScrollGetsLinesFromAWheelAndPointsFromATrackpad() throws {
        let size = CGSize(width: 100, height: 100), point = CGPoint(x: 50, y: 50)
        let document = try LoomCompiler.compile("""
        Rect().frame(width: 100, height: 100).onScroll { emit("wheel", dx, dy, phase, precise) }
        """)
        let screen = try Screen(document: document, title: "", size: size, state: [:])
        var events: [[String]] = []
        screen.emitted = { _, args in
            events.append(args.map(\.text))
            return true
        }
        screen.frame(size, scale: 1, time: 0)
        screen.scroll(point, dx: 40, dy: -120, precise: false)
        screen.scroll(point, dx: 5, dy: -20, precise: true)
        XCTAssertEqual(events, [["1", "-3", "", "false"], ["5", "-20", "changed", "true"]])
    }
}
