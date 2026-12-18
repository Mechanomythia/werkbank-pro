import XCTest
@testable import WerkbankProCore

final class HyadAuthTests: XCTestCase {
    func testVerifierShape() {
        let v = HyadAuth.randomToken()
        XCTAssertTrue((43...128).contains(v.count))
        XCTAssertTrue(v.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "-._~".contains($0)) })
        XCTAssertNotEqual(v, HyadAuth.randomToken())
    }

    #if canImport(CryptoKit)
    func testChallengeRFC7636Vector() {
        XCTAssertEqual(HyadAuth.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
                       "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }
    #endif

    func testBase64urlHasNoPaddingOrUnsafeChars() {
        XCTAssertEqual(HyadAuth.base64url(Data([0xfb, 0xff, 0xfe, 0x01])), "-__-AQ")
    }

    func testAuthorizeURL() {
        let u = HyadAuth.authorizeURL(endpoint: URL(string: "https://auth.hyad.app/api/auth/oauth2/authorize")!,
                                      clientID: "c 1", challenge: "ch", state: "st")
        let c = URLComponents(url: u, resolvingAgainstBaseURL: false)!
        let q = Dictionary(uniqueKeysWithValues: c.queryItems!.map { ($0.name, $0.value!) })
        XCTAssertEqual(q, ["response_type": "code", "client_id": "c 1", "redirect_uri": "com.mechanomythia.werkbank-pro:/oauth",
                           "code_challenge": "ch", "code_challenge_method": "S256", "state": "st",
                           "resource": "https://werkbank.hyad.app", "scope": "openid offline_access"])
        XCTAssertTrue(u.absoluteString.contains("scope=openid%20offline_access"))
        XCTAssertTrue(u.absoluteString.contains("resource=https%3A%2F%2Fwerkbank.hyad.app"))
        XCTAssertTrue(u.absoluteString.contains("client_id=c%201"))
    }

    func testRegistrationBody() throws {
        let o = try JSONSerialization.jsonObject(with: HyadAuth.registrationBody()) as! [String: Any]
        XCTAssertEqual(o["token_endpoint_auth_method"] as? String, "none")
        XCTAssertEqual(o["grant_types"] as? [String], ["authorization_code", "refresh_token"])
        XCTAssertEqual(o["response_types"] as? [String], ["code"])
        XCTAssertEqual(o["client_name"] as? String, "werkbank pro")
        XCTAssertEqual(o["redirect_uris"] as? [String], ["com.mechanomythia.werkbank-pro:/oauth"])
    }

    func testAnswers() throws {
        let m = try HyadAuth.metadata(from: Data(#"{"issuer":"x","authorization_endpoint":"https://a/authorize","token_endpoint":"https://a/token","registration_endpoint":"https://a/register"}"#.utf8))
        XCTAssertEqual(m.token_endpoint.absoluteString, "https://a/token")
        XCTAssertEqual(try HyadAuth.clientID(from: Data(#"{"client_id":"abc","client_id_issued_at":1}"#.utf8)), "abc")
        XCTAssertEqual(try HyadAuth.accessToken(from: Data(#"{"access_token":"t","refresh_token":"r","token_type":"Bearer"}"#.utf8)), "t")
        XCTAssertEqual(try HyadAuth.handoff(from: Data(#"{"url":"https://werkbank.hyad.app/__hyad/h?code=1"}"#.utf8)).host, "werkbank.hyad.app")
        XCTAssertThrowsError(try HyadAuth.handoff(from: Data("{}".utf8)))
    }

    func testTokenBody() {
        let s = String(decoding: HyadAuth.tokenBody(code: "a+b", clientID: "c", verifier: "v"), as: UTF8.self)
        XCTAssertTrue(s.contains("grant_type=authorization_code"))
        XCTAssertTrue(s.contains("code=a%2Bb"))
        XCTAssertTrue(s.contains("redirect_uri=com.mechanomythia.werkbank-pro%3A%2Foauth"))
        XCTAssertTrue(s.contains("resource=https%3A%2F%2Fwerkbank.hyad.app"))
        XCTAssertTrue(s.contains("code_verifier=v") && s.contains("client_id=c"))
    }

    func testCallback() throws {
        func cb(_ q: String) -> URL { URL(string: "com.mechanomythia.werkbank-pro:/oauth?\(q)")! }
        XCTAssertEqual(try HyadAuth.code(fromCallback: cb("code=abc&state=s"), state: "s"), "abc")
        XCTAssertThrowsError(try HyadAuth.code(fromCallback: cb("code=abc&state=x"), state: "s")) { XCTAssertEqual($0 as? HyadAuth.Failure, .stateMismatch) }
        XCTAssertThrowsError(try HyadAuth.code(fromCallback: cb("error=access_denied&state=s"), state: "s")) { XCTAssertEqual($0 as? HyadAuth.Failure, .denied) }
        XCTAssertThrowsError(try HyadAuth.code(fromCallback: cb("state=s"), state: "s")) { XCTAssertEqual($0 as? HyadAuth.Failure, .noCode) }
    }

    func testFailures() {
        XCTAssertEqual(HyadAuth.failure(status: 401, data: Data(#"{"error":"invalid_client"}"#.utf8)), .invalidClient)
        XCTAssertEqual(HyadAuth.failure(status: 400, data: Data(#"{"error":"invalid_grant"}"#.utf8)), .server("invalid_grant"))
        XCTAssertEqual(HyadAuth.handoffFailure(status: 401), .unauthorized)
        XCTAssertEqual(HyadAuth.handoffFailure(status: 403), .noAccess)
        XCTAssertEqual(HyadAuth.handoffFailure(status: 503), .retry)
    }
}
