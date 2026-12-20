import Foundation
import WerkbankProCore
import XCTest

final class ProjectLayoutTests: XCTestCase {
    private let window = CGSize(width: 1440, height: 818)

    func testNoSessionsGivesThePageEverything() {
        let l = ProjectLayout(size: window, sessionCount: 0)
        XCTAssertEqual(l.stripHeight, 0)
        XCTAssertEqual(l.pageWidth, 1440 - 32)
        XCTAssertEqual(l.pageHeight, 818 - 20)
    }

    func testSessionsLeaveAPeekStrip() {
        let l = ProjectLayout(size: window, sessionCount: 1)
        XCTAssertEqual(l.stripHeight, 40)
        XCTAssertEqual(l.pageHeight, 818 - 20 - 40)
        XCTAssertEqual(l.rowWidth, 1440)
        XCTAssertEqual(l.edgeStart(0), 720, accuracy: 0.001)
        XCTAssertEqual(l.edgeEnd(0), 720, accuracy: 0.001)
    }

    func testEdgesStartSpreadOverTheFullWidth() {
        let l = ProjectLayout(size: window, sessionCount: 3)
        let span: CGFloat = 1440 - 32
        for i in 0..<3 {
            XCTAssertEqual(l.edgeStart(i), 16 + span * CGFloat(i + 1) / 4, accuracy: 0.001)
        }
        XCTAssertLessThan(l.edgeStart(0), 1440 * 0.3)
        XCTAssertGreaterThan(l.edgeStart(2), 1440 * 0.7)
        XCTAssertEqual(l.edgeEnd(1), 720, accuracy: 0.001)
        XCTAssertEqual(l.edgeEnd(2) - l.edgeEnd(1), l.pitch, accuracy: 0.001)
    }

    func testManySessionsMakeTheRowWiderThanTheWindow() {
        let l = ProjectLayout(size: window, sessionCount: 8)
        XCTAssertEqual(l.rowWidth, 8 * l.pitch, accuracy: 0.001)
        XCTAssertGreaterThan(l.rowWidth, 1440)
        XCTAssertEqual(l.pageWidth, 1440 - 32)
        XCTAssertGreaterThan(l.edgeEnd(0), 0)
        XCTAssertLessThan(l.edgeEnd(7), l.rowWidth)
    }

    func testFloorsAtTheSmallestWindow() {
        let l = ProjectLayout(size: CGSize(width: 960, height: 520), sessionCount: 2)
        XCTAssertEqual(l.pageHeight, 460)
        XCTAssertEqual(l.panelSize.width, 260)
        XCTAssertEqual(l.panelSize.height, 280)
        XCTAssertEqual(l.edgeHeight, 60)
        let tiny = ProjectLayout(size: CGSize(width: 960, height: 300), sessionCount: 2)
        XCTAssertEqual(tiny.pageHeight, 400)
    }
}
