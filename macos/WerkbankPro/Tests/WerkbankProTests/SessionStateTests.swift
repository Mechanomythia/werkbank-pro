import Foundation
import WerkbankProCore
import XCTest

final class SessionStateTests: XCTestCase {
    private func session(status: String, state: String?) -> FeedSession {
        let stateField = state.map { ",\"state\":\"\($0)\"" } ?? ""
        let json = """
        {"proposalId":1,"proposalTitle":"t","agent":"builder","role":"builder","status":"\(status)",
         "activity":"","sessionUrl":"u","lastSeenAt":1\(stateField)}
        """
        return try! JSONDecoder().decode(FeedSession.self, from: Data(json.utf8))
    }

    func testStateWins() {
        XCTAssertEqual(session(status: "idle", state: "needs-you").panelState, .needsYou)
        XCTAssertEqual(session(status: "idle", state: "working").panelState, .working)
        XCTAssertEqual(session(status: "working", state: "quiet").panelState, .quiet)
    }

    func testUnknownStateFallsBackToStatus() {
        XCTAssertEqual(session(status: "working", state: "dancing").panelState, .working)
        XCTAssertEqual(session(status: "idle", state: "dancing").panelState, .quiet)
    }

    func testMissingStateFallsBackToStatus() {
        XCTAssertEqual(session(status: "waiting", state: nil).panelState, .needsYou)
        XCTAssertEqual(session(status: "working", state: nil).panelState, .working)
        XCTAssertEqual(session(status: "done", state: nil).panelState, .quiet)
    }
}
