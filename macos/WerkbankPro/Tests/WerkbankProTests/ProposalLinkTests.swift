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
