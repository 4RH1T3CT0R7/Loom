@testable import LoomDesktop
import XCTest

final class ImageShotTests: XCTestCase {
    private func shot(_ body: String) throws -> Data {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for (name, color, ratio) in [("red", "#ff0000", "xMidYMid"), ("blue", "#0000ff", "xMidYMid"), ("loose", "#ff0000", "none")] {
            let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"10\" height=\"10\" preserveAspectRatio=\"\(ratio)\"><rect width=\"10\" height=\"10\" fill=\"\(color)\"/></svg>"
            try svg.write(to: folder.appendingPathComponent(name + ".svg"), atomically: true, encoding: .utf8)
        }
        let devkit = (0..<4).reduce(URL(fileURLWithPath: #filePath)) { path, _ in path.deletingLastPathComponent() }
        try FileManager.default.copyItem(at: devkit.appendingPathComponent("media/fixtures/sample.png"), to: folder.appendingPathComponent("photo.png"))
        try "{\"photo\": {\"file\": \"photo.png\"}}".write(to: folder.appendingPathComponent("icons.json"), atomically: true, encoding: .utf8)
        let page = folder.appendingPathComponent("page.loom"), file = folder.appendingPathComponent("shot.png")
        try "ZStack { \(body) }".write(to: page, atomically: true, encoding: .utf8)
        let options = try Options([page.path, "--icons", folder.path, "--size", "60x60", "--shot", file.path])
        XCTAssertTrue(try Desktop.run(Screen(options), options))
        return try Data(contentsOf: file)
    }

    func testAnSVGIconIsCutToItsFrame() throws {
        for (mode, side) in [("fill", 40), ("center", 6)] {
            let image = "Image(\"red\").contentMode(\"\(mode)\").frame(width: \(side), height: \(side / 2))"
            XCTAssertEqual(try shot(image), try shot("ZStack { \(image) }.frame(width: \(side), height: \(side / 2)).clip()"), mode)
        }
    }

    func testAnSVGIconStretchesToItsFrame() throws {
        func drawn(_ name: String, _ mode: String) throws -> Data {
            try shot("Image(\"\(name)\").contentMode(\"\(mode)\").frame(width: 40, height: 20)")
        }
        XCTAssertNotEqual(try drawn("red", "stretch"), try drawn("red", "fit"))
        XCTAssertEqual(try drawn("red", "stretch"), try drawn("loose", "stretch"))
    }

    func testATransparentTintHidesABitmap() throws {
        func drawn(_ modifier: String) throws -> Data { try shot("Image(\"photo\")\(modifier).frame(width: 40, height: 40)") }
        let empty = try drawn(".hidden(true)")
        XCTAssertNotEqual(try drawn(""), empty)
        for blur in ["", ".blur(4)"] {
            XCTAssertNotEqual(try drawn(".tint(.red)" + blur), empty, blur)
            XCTAssertEqual(try drawn(".tint(.red, opacity: 0)" + blur), empty, blur)
        }
    }
}
