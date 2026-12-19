import WerkbankProCore
import XCTest

final class SpaceTests: XCTestCase {
    private func app(_ id: String, q: Int = 0, t: Int = 0, r: Int = 0, agents: Int = 0, open: Int = 0, at: Int64 = 0) -> SpaceApp {
        SpaceApp(id: id, name: id, questions: q, tasks: t, reviews: r, agents: agents, open: open, updatedAt: at)
    }

    func testStatePrecedence() {
        XCTAssertEqual(app("a", q: 1, agents: 3).state, .you)
        XCTAssertEqual(app("a", r: 1).state, .you)
        XCTAssertEqual(app("a", agents: 1).state, .now)
        XCTAssertEqual(app("a", open: 4).state, .off)
    }

    func testContrast() {
        XCTAssertEqual(contrastRatio(0xffffff, 0x000000), 21, accuracy: 0.001)
        let light = SpaceApp(id: "a", name: "a", color: 0x5ec4c0), dark = SpaceApp(id: "a", name: "a", color: 0x202020)
        for fill: UInt32 in [0x0a0e13, 0x10161d] {
            XCTAssertEqual(light.nameColor(onFill: fill), 0x5ec4c0)
            XCTAssertNil(dark.nameColor(onFill: fill))
        }
        XCTAssertNil(app("a").nameColor(onFill: 0x0a0e13))
    }

    func testScore() {
        XCTAssertEqual(app("a", q: 1, t: 2, r: 3, agents: 4, open: 5).score, 3 * 6 + 4 + 5)
    }

    func testRanking() {
        let a = app("b", q: 1, at: 5), b = app("a", agents: 2, at: 9), c = app("C", q: 1, at: 7)
        XCTAssertEqual(spaceRank([a, b, c], by: .needsYou).map(\.id), ["C", "b", "a"])
        XCTAssertEqual(spaceRank([a, b, c], by: .activity).map(\.id), ["a", "C", "b"])
        XCTAssertEqual(spaceRank([a, b, c], by: .name).map(\.id), ["a", "b", "C"])
    }

    func testDiameters() {
        XCTAssertEqual(spaceDiameters(count: 1), [260])
        let d = spaceDiameters(count: 11)
        XCTAssertEqual(d.first, 260)
        XCTAssertEqual(d.last!, 96, accuracy: 0.001)
        XCTAssertEqual(d, d.sorted(by: >))
    }

    func testLayoutHasNoOverlap() {
        for n in [11, 30] {
            let d = spaceDiameters(count: n)
            let c = spaceLayout(diameters: d)
            XCTAssertEqual(c.count, n)
            XCTAssertEqual(c[0].x, 0); XCTAssertEqual(c[0].y, 0)
            for i in 0..<n { for j in (i + 1)..<n {
                XCTAssertGreaterThanOrEqual(hypot(c[i].x - c[j].x, c[i].y - c[j].y), (d[i] + d[j]) / 2, "\(n): \(i) \(j)")
            } }
        }
    }

    func testScaleFits() {
        let d = spaceDiameters(count: 30)
        let c = spaceLayout(diameters: d)
        let s = spaceScale(diameters: d, centers: c, fieldWidth: 1440, fieldHeight: 770)
        XCTAssertLessThanOrEqual(s, 1)
        for (di, ci) in zip(d, c) {
            XCTAssertLessThanOrEqual(abs(ci.x) * s + di * s / 2, 720.001)
            XCTAssertLessThanOrEqual(abs(ci.y) * s + di * s / 2, 385.001)
        }
    }
}
