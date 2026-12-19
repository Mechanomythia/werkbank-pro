import WerkbankProCore
import XCTest

final class LinkPolicyTests: XCTestCase {
    private func d(_ s: String) -> LinkDecision { linkDecision(for: URL(string: s)!) }

    func testAllowedHostsStayInside() {
        for h in ["werkbank.hyad.app", "hyad.app", "platform.hyad.app", "claude.ai", "auth.hyad.app"] {
            XCTAssertEqual(d("https://\(h)/x?y=1"), .inside, h)
        }
        XCTAssertEqual(d("https://Claude.AI/chat"), .inside)
    }

    func testSignInFlowStaysInside() {
        for u in ["https://auth.hyad.app/portal/authorize?app=werkbank&return=%2F&state=x",
                  "https://platform.hyad.app/sign-in?next=x"] {
            XCTAssertEqual(linkDecision(for: URL(string: u)!), .inside, u)
        }
        // Google, Apple and GitHub sign-in run in the system sheet now.
        for u in ["https://accounts.google.com/o/oauth2/auth", "https://appleid.apple.com/auth/authorize",
                  "https://github.com/login/oauth/authorize?client_id=x", "https://github.com/login", "https://github.com/session",
                  "https://github.com/Mechanomythia/werkbank-pro", "https://github.com/"] {
            XCTAssertEqual(linkDecision(for: URL(string: u)!), .browser, u)
        }
    }

    func testHttpAndOtherSchemesGoToBrowser() {
        XCTAssertEqual(d("http://werkbank.hyad.app/"), .browser)
        XCTAssertEqual(d("mailto:a@claude.ai"), .browser)
    }

    func testOtherAndLookalikeHostsGoToBrowser() {
        for u in ["https://example.com", "https://werkbank.hyad.app.evil.com/", "https://evilclaude.ai/",
                  "https://www.claude.ai/", "https://other.hyad.app/", "https://claude.ai.evil.com/"] {
            XCTAssertEqual(d(u), .browser, u)
        }
    }
}

final class FeedTests: XCTestCase {
    func testNeedsYou() throws {
        let json = """
        {"projects":[{"id":"p1","title":"App","url":"https://werkbank.hyad.app/p/app","proposals":{"total":3,"active":1},
        "openQuestions":2,"openTasks":1,"reviews":0,"activeAgents":1,"updatedAt":1766000000000,"extra":true}],
        "questions":[{"id":"q1","projectId":"p1","proposalTitle":"T","header":"H","question":"Q?","mode":"choice",
        "createdAt":1766000000001,"url":"https://werkbank.hyad.app/q/1"}],"truncated":false}
        """
        let n = try JSONDecoder().decode(NeedsYou.self, from: Data(json.utf8))
        XCTAssertEqual(n.projects[0].proposals.active, 1)
        XCTAssertEqual(n.projects[0].updatedAt, 1_766_000_000_000)
        XCTAssertEqual(n.questions[0].question, "Q?")
        XCTAssertFalse(n.truncated)
    }

    func testProjectColor() throws {
        func color(_ field: String) throws -> UInt32? {
            let json = """
            {"id":"p","title":"P","url":"u","proposals":{"total":1,"active":1},"openQuestions":0,
            "openTasks":0,"reviews":0,"activeAgents":0,"updatedAt":1\(field)}
            """
            return parseHexColor(try JSONDecoder().decode(FeedProject.self, from: Data(json.utf8)).color)
        }
        XCTAssertEqual(try color(##","color":"#5EC4c0""##), 0x5ec4c0)
        XCTAssertNil(try color(""))
        XCTAssertNil(try color(##","color":"teal""##))
        XCTAssertNil(try color(##","color":"#fff""##))
        XCTAssertNil(try color(##","color":"#+12345""##))
        XCTAssertNil(try color(##","color":null"##))
    }

    func testSessions() throws {
        let json = """
        {"sessions":[{"proposalId":59,"proposalTitle":"Pro","agent":"claude","role":"builder","status":"working",
        "activity":"editing","sessionUrl":"https://claude.ai/code/session_1","lastSeenAt":1766000000000}]}
        """
        let s = try JSONDecoder().decode(SessionsFeed.self, from: Data(json.utf8))
        XCTAssertEqual(s.sessions[0].proposalId, 59)
        XCTAssertEqual(s.sessions[0].status, "working")
    }
}
