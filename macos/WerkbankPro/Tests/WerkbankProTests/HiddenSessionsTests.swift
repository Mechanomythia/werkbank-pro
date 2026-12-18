import Foundation
import WerkbankProCore
import XCTest

final class HiddenSessionsTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "HiddenSessionsTests")!
        defaults.removePersistentDomain(forName: "HiddenSessionsTests")
    }

    private func session(_ url: String, seen: Int64) -> FeedSession {
        let json = """
        {"proposalId":1,"proposalTitle":"t","agent":"builder","role":"builder","status":"idle",
         "activity":"","sessionUrl":"\(url)","lastSeenAt":\(seen)}
        """
        return try! JSONDecoder().decode(FeedSession.self, from: Data(json.utf8))
    }

    func testHiddenAfterClose() {
        var h = HiddenSessions(defaults: defaults)
        let s = session("a", seen: 10)
        h.hide(s)
        XCTAssertTrue(h.visible([s]).isEmpty)
    }

    func testVisibleAgainAfterNewerLastSeen() {
        var h = HiddenSessions(defaults: defaults)
        h.hide(session("a", seen: 10))
        XCTAssertTrue(h.visible([session("a", seen: 10)]).isEmpty)
        XCTAssertEqual(h.visible([session("a", seen: 11)]).count, 1)
    }

    func testSurvivesReload() {
        var h = HiddenSessions(defaults: defaults)
        h.hide(session("a", seen: 10))
        let again = HiddenSessions(defaults: defaults)
        XCTAssertTrue(again.visible([session("a", seen: 10)]).isEmpty)
    }

    func testOtherSessionsUnaffected() {
        var h = HiddenSessions(defaults: defaults)
        h.hide(session("a", seen: 10))
        XCTAssertEqual(h.visible([session("a", seen: 10), session("b", seen: 5)]).map(\.sessionUrl), ["b"])
    }

    func testPruneForgetsUnlistedSessions() {
        var h = HiddenSessions(defaults: defaults)
        h.hide(session("a", seen: 10))
        h.prune(keeping: [session("b", seen: 1)])
        XCTAssertEqual(h.visible([session("a", seen: 10)]).count, 1)
        XCTAssertEqual(HiddenSessions(defaults: defaults).visible([session("a", seen: 10)]).count, 1)
    }
}
