import WerkbankProCore
import XCTest

final class ProposalLinkTests: XCTestCase {
    func testProposalPage() {
        XCTAssertEqual(proposalURL(project: "app-werkbank", proposal: 65).absoluteString,
                       "https://werkbank.hyad.app/p/app-werkbank/65")
        XCTAssertEqual(proposalURL(project: "app-zzp-admin-ybtmdn5s", proposal: 1).absoluteString,
                       "https://werkbank.hyad.app/p/app-zzp-admin-ybtmdn5s/1")
    }

    func testStaysInsideTheApp() {
        XCTAssertEqual(linkDecision(for: proposalURL(project: "k10s", proposal: 7)), .inside)
    }
}

final class ProposalNumberTests: XCTestCase {
    private func n(_ s: String, _ project: String = "k10s") -> Int? {
        proposalNumber(in: URL(string: s)!, project: project)
    }

    func testProposalPage() {
        XCTAssertEqual(n("https://werkbank.hyad.app/p/k10s/68"), 68)
        XCTAssertEqual(n("https://WERKBANK.hyad.app/p/k10s/7?x=1#top"), 7)
        XCTAssertEqual(n(proposalURL(project: "k10s", proposal: 12).absoluteString), 12)
        // URL.path drops a trailing slash; werkbank serves the same proposal page there.
        XCTAssertEqual(n("https://werkbank.hyad.app/p/k10s/68/"), 68)
    }

    func testNotAProposalPage() {
        XCTAssertNil(n("http://werkbank.hyad.app/p/k10s/68"))
        XCTAssertNil(n("https://evil.example/p/k10s/68"))
        XCTAssertNil(n("https://werkbank.hyad.app.evil.example/p/k10s/68"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/other/68"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s/"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s/chat?t=3"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s/68x"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s/-1"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s/68/chat"))
        XCTAssertNil(n("https://werkbank.hyad.app/p/k10s/99999999999999999999"))
    }
}
