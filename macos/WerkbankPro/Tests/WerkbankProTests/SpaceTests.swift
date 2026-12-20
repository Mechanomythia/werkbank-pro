import Foundation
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
        XCTAssertEqual(spaceRank([a, b, c], by: .needsYou, now: 10).map(\.id), ["C", "b", "a"])
        XCTAssertEqual(spaceRank([a, b, c], by: .activity, now: 10).map(\.id), ["a", "C", "b"])
        XCTAssertEqual(spaceRank([a, b, c], by: .name, now: 10).map(\.id), ["a", "b", "C"])
    }

    func testFade() {
        let day = spaceDayMs
        XCTAssertEqual(spaceFade(ageMs: 0), 1)
        XCTAssertEqual(spaceFade(ageMs: day), 1)
        XCTAssertEqual(spaceFade(ageMs: day * 15 / 2), 0.5, accuracy: 0.0001)
        XCTAssertEqual(spaceFade(ageMs: 14 * day), 0)
        XCTAssertEqual(spaceFade(ageMs: 30 * day), 0)
        XCTAssertEqual(spaceFade(ageMs: -day), 1) // the future
        XCTAssertEqual(app("a", q: 1).fade(now: 30 * day), 1) // unknown updatedAt
        XCTAssertEqual(app("a", agents: 1, at: 1).fade(now: 30 * day), 1) // working
        XCTAssertEqual(app("a", q: 1, at: 1).fade(now: 30 * day), 0)
        XCTAssertEqual(app("a", at: 1).quietDays(now: 3 * day + 2), 3)
    }

    func testFadeScaleAndOpacity() {
        XCTAssertEqual(spaceFadeScale(1), 1); XCTAssertEqual(spaceFadeOpacity(1), 1)
        XCTAssertEqual(spaceFadeScale(0), 0.6, accuracy: 0.0001)
        XCTAssertEqual(spaceFadeOpacity(0), 0.4, accuracy: 0.0001)
    }

    func testOldAppsRankLower() {
        let day = spaceDayMs, now = 100 * day
        let old = app("old", q: 5, at: now - 20 * day), fresh = app("fresh", q: 1, at: now - day / 2)
        XCTAssertEqual(spaceRank([old, fresh], by: .needsYou, now: now).map(\.id), ["fresh", "old"])
        // Working apps (state .now) never drop, however old their last activity.
        let busy = app("busy", agents: 5, at: now - 20 * day)
        XCTAssertEqual(spaceRank([fresh, busy], by: .needsYou, now: now).map(\.id), ["busy", "fresh"])
        // Fully faded apps order newest first.
        let older = app("older", q: 9, at: now - 30 * day)
        XCTAssertEqual(spaceRank([older, old], by: .needsYou, now: now).map(\.id), ["old", "older"])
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

final class SpaceDotsTests: XCTestCase {
    private func session(_ id: Int) -> FeedSession {
        let json = """
        {"proposalId":\(id),"proposalTitle":"t","agent":"a","role":"builder","status":"working",
         "activity":"","sessionUrl":"u\(id)","lastSeenAt":1}
        """
        return try! JSONDecoder().decode(FeedSession.self, from: Data(json.utf8))
    }

    func testSatellitesOnTheRingFromTheTopClockwise() {
        let p = spaceSatellites(count: 4, diameter: 100)
        XCTAssertEqual(p.count, 4)
        for q in p { XCTAssertEqual(hypot(q.x, q.y), 50 + spaceDotRing, accuracy: 0.001) }
        XCTAssertEqual(p[0].x, 0, accuracy: 0.001); XCTAssertEqual(p[0].y, -68, accuracy: 0.001) // top
        XCTAssertEqual(p[1].x, 68, accuracy: 0.001); XCTAssertEqual(p[1].y, 0, accuracy: 0.001)  // right
        XCTAssertEqual(p[2].y, 68, accuracy: 0.001)                                              // bottom
        XCTAssertTrue(spaceSatellites(count: 0, diameter: 100).isEmpty)
    }

    func testDotsSortedAndCapped() {
        let few = spaceDots([session(9), session(3), session(5)])
        XCTAssertEqual(few.shown.map(\.proposalId), [3, 5, 9])
        XCTAssertEqual(few.more, 0)
        let eight = spaceDots((1...8).map(session))
        XCTAssertEqual(eight.shown.count, 8); XCTAssertEqual(eight.more, 0)
        let many = spaceDots((1...12).reversed().map(session))
        XCTAssertEqual(many.shown.map(\.proposalId), Array(1...7))
        XCTAssertEqual(many.more, 5)
    }

    func testHoverKeepsTheHoveredBubbleOutToItsDots() {
        let c = [(x: 0.0, y: 0.0), (x: 200.0, y: 0.0)], d = [100.0, 100.0]
        XCTAssertEqual(spaceHover(at: (x: 10, y: 10), centers: c, diameters: d, current: nil), 0)
        XCTAssertNil(spaceHover(at: (x: 70, y: 0), centers: c, diameters: d, current: nil))
        XCTAssertEqual(spaceHover(at: (x: 70, y: 0), centers: c, diameters: d, current: 0), 0)
        XCTAssertNil(spaceHover(at: (x: 0, y: 95), centers: c, diameters: d, current: 0))
        XCTAssertEqual(spaceHover(at: (x: 190, y: 0), centers: c, diameters: d, current: nil), 1)
    }

    func testEllipsized() {
        XCTAssertEqual(ellipsized("short", to: 40), "short")
        let cut = ellipsized(String(repeating: "x", count: 50), to: 40)
        XCTAssertEqual(cut.count, 40)
        XCTAssertTrue(cut.hasSuffix("…"))
    }
}
