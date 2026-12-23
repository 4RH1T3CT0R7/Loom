import XCTest
@testable import LoomCore

final class VerticalSliderTests: XCTestCase {
    private let slider = LoomVerticalSlider(size: CGSize(width: 30, height: 100), padding: Insets(top: 11, leading: 6, bottom: 11, trailing: 6))

    func testTheKnobIsAsWideAsTheBoxInsideThePaddingAndRunsBetweenItsEnds() {
        XCTAssertEqual(slider.content, CGRect(x: 6, y: 11, width: 18, height: 78))
        XCTAssertEqual(slider.knobFrame(at: 1, scale: 1), CGRect(x: 6, y: 11, width: 18, height: 18))
        XCTAssertEqual(slider.knobFrame(at: 0, scale: 1), CGRect(x: 6, y: 71, width: 18, height: 18))
    }

    func testTheKnobLandsOnWholeDevicePixels() {
        XCTAssertEqual(slider.knobFrame(at: 0.33, scale: 1).minY, 51)
        XCTAssertEqual(slider.knobFrame(at: 0.33, scale: 2).minY, 51)
        XCTAssertEqual(slider.knobFrame(at: 0.33, scale: 3).minY, 51 + 1.0 / 3, accuracy: 1e-9)
        let narrow = LoomVerticalSlider(size: CGSize(width: 21, height: 100), padding: Insets(leading: 0.7))
        XCTAssertEqual(narrow.knobFrame(at: 1, scale: 1).minX, 0)
        XCTAssertEqual(narrow.knobFrame(at: 1, scale: 2).minX, 0.5)
    }

    func testANudgeMovesByTheShareOfTheTrackAndStopsAtItsEnds() throws {
        XCTAssertEqual(try XCTUnwrap(slider.nudged(0.5, by: 15)), 0.75, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(slider.nudged(0.5, by: -15)), 0.25, accuracy: 1e-9)
        XCTAssertEqual(slider.nudged(0.5, by: 40), 1)
        XCTAssertEqual(slider.nudged(0.5, by: -40), 0)
        XCTAssertNil(slider.nudged(0.29, by: 0))
    }

    func testAClickLandsOnAStepCountedFromTheTop() throws {
        XCTAssertEqual(slider.clicked(at: 11, step: 4, span: 10), 1)
        XCTAssertEqual(try XCTUnwrap(slider.clicked(at: 42, step: 4, span: 10)), 0.6, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(slider.clicked(at: 75, step: 4, span: 10)), 0.2, accuracy: 1e-9)
        XCTAssertEqual(slider.clicked(at: 80, step: 4, span: 10), 0)
        XCTAssertEqual(try XCTUnwrap(slider.clicked(at: 65, step: nil, span: 10)), 0.25, accuracy: 1e-9)
        XCTAssertEqual(slider.clicked(at: 95, step: nil, span: 10), 0)
    }

    func testAKnobWithoutRoomToMoveTakesNoInput() {
        let slider = LoomVerticalSlider(size: CGSize(width: 30, height: 16), padding: Insets())
        XCTAssertEqual(slider.length, 0)
        XCTAssertNil(slider.nudged(0.5, by: 4))
        XCTAssertNil(slider.clicked(at: 4, step: nil, span: 1))
    }
}
