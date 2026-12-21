import Foundation
import WerkbankProCore
import XCTest

final class ChatSeenTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "ChatSeenTests")!
        defaults.removePersistentDomain(forName: "ChatSeenTests")
    }

    private func thread(_ id: Int, seq: Int) -> FeedThread {
        let json = #"{"id":\#(id),"title":"t","proposalId":null,"lastSeq":\#(seq),"updatedAt":1}"#
        return try! JSONDecoder().decode(FeedThread.self, from: Data(json.utf8))
    }

    func testDecodesFeed() throws {
        let json = #"{"threads":[{"id":0,"title":"General","proposalId":null,"lastSeq":12,"updatedAt":1797800000000},{"id":5,"title":"x","proposalId":5,"lastSeq":1,"updatedAt":2}]}"#
        let f = try JSONDecoder().decode(ChatThreadsFeed.self, from: Data(json.utf8))
        XCTAssertEqual(f.threads.map(\.id), [0, 5])
        XCTAssertNil(f.threads[0].proposalId)
        XCTAssertEqual(f.threads[1].proposalId, 5)
    }

    func testUnreadUntilSeen() {
        var s = ChatSeen(defaults: defaults)
        XCTAssertFalse(s.isUnread(project: "p", thread(0, seq: 0)))
        XCTAssertTrue(s.isUnread(project: "p", thread(0, seq: 3)))
        s.markSeen(project: "p", thread(0, seq: 3))
        XCTAssertFalse(s.isUnread(project: "p", thread(0, seq: 3)))
        XCTAssertTrue(s.isUnread(project: "p", thread(0, seq: 4)))
    }

    func testPerProjectAndThread() {
        var s = ChatSeen(defaults: defaults)
        s.markSeen(project: "a", thread(1, seq: 5))
        XCTAssertTrue(s.isUnread(project: "b", thread(1, seq: 5)))
        XCTAssertTrue(s.isUnread(project: "a", thread(2, seq: 5)))
    }

    func testSurvivesReload() {
        var s = ChatSeen(defaults: defaults)
        s.markSeen(project: "p", thread(2, seq: 9))
        XCTAssertFalse(ChatSeen(defaults: defaults).isUnread(project: "p", thread(2, seq: 9)))
    }
}
