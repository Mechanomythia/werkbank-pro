import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The pure pieces of the sign-in through hyad's app OAuth (public client, PKCE S256).
public enum HyadAuth {
    public static let metadataURL = URL(string: "https://auth.hyad.app/.well-known/oauth-authorization-server")!
    public static let resource = "https://werkbank.hyad.app"
    public static let handoffURL = URL(string: "https://werkbank.hyad.app/__hyad/handoff")!
    public static let callbackScheme = "com.mechanomythia.werkbank-pro"
    public static let redirectURI = "com.mechanomythia.werkbank-pro:/oauth"
    public static let scope = "openid offline_access"

    public enum Failure: Error, Equatable {
        case denied, stateMismatch, noCode, invalidClient, unauthorized, noAccess, retry, server(String)
    }

    public static func base64url(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /// 32 random bytes as base64url: 43 characters from the unreserved set. Also used for `state`.
    public static func randomToken() -> String {
        var g = SystemRandomNumberGenerator()
        return base64url(Data((0..<32).map { _ in UInt8.random(in: 0...255, using: &g) }))
    }

    #if canImport(CryptoKit)
    public static func challenge(for verifier: String) -> String {
        base64url(Data(SHA256.hash(data: Data(verifier.utf8))))
    }
    #endif

    // MARK: answers

    public struct Metadata: Decodable, Equatable {
        public let authorization_endpoint: URL
        public let token_endpoint: URL
        public let registration_endpoint: URL
    }
    struct ClientAnswer: Decodable { let client_id: String }
    struct TokenAnswer: Decodable { let access_token: String }
    struct HandoffAnswer: Decodable { let url: URL }
    struct ErrorAnswer: Decodable { let error: String }

    public static func metadata(from data: Data) throws -> Metadata { try JSONDecoder().decode(Metadata.self, from: data) }
    public static func clientID(from data: Data) throws -> String { try JSONDecoder().decode(ClientAnswer.self, from: data).client_id }
    /// Only the access token; any refresh token in the answer is ignored.
    public static func accessToken(from data: Data) throws -> String { try JSONDecoder().decode(TokenAnswer.self, from: data).access_token }
    public static func handoff(from data: Data) throws -> URL { try JSONDecoder().decode(HandoffAnswer.self, from: data).url }

    /// Maps an error response of the token or authorize step; invalid_client means register again.
    public static func failure(status: Int, data: Data) -> Failure {
        let code = (try? JSONDecoder().decode(ErrorAnswer.self, from: data))?.error ?? "http \(status)"
        return code == "invalid_client" ? .invalidClient : .server(code)
    }

    /// Handoff answers: 401 sign in again, 403 no access, 503 retry.
    public static func handoffFailure(status: Int) -> Failure {
        switch status {
        case 401: return .unauthorized
        case 403: return .noAccess
        case 503: return .retry
        default: return .server("http \(status)")
        }
    }

    // MARK: requests

    public static func registrationBody() throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "client_name": "werkbank pro",
            "redirect_uris": [redirectURI],
            "token_endpoint_auth_method": "none",
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
        ] as [String: Any], options: [.sortedKeys])
    }

    static func query(_ items: [(String, String)]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return items.map { "\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }.joined(separator: "&")
    }

    public static func authorizeURL(endpoint: URL, clientID: String, challenge: String, state: String) -> URL {
        let q = query([("response_type", "code"), ("client_id", clientID), ("redirect_uri", redirectURI),
                       ("code_challenge", challenge), ("code_challenge_method", "S256"),
                       ("state", state), ("resource", resource), ("scope", scope)])
        return URL(string: endpoint.absoluteString + (endpoint.query == nil ? "?" : "&") + q)!
    }

    public static func tokenBody(code: String, clientID: String, verifier: String) -> Data {
        Data(query([("grant_type", "authorization_code"), ("code", code), ("redirect_uri", redirectURI),
                    ("client_id", clientID), ("code_verifier", verifier), ("resource", resource)]).utf8)
    }

    /// The code from the redirect back to the app; checks `state`.
    public static func code(fromCallback url: URL, state: String) throws -> String {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ n: String) -> String? { items.first { $0.name == n }?.value }
        if let e = value("error") { throw e == "access_denied" ? Failure.denied : Failure.server(e) }
        guard value("state") == state else { throw Failure.stateMismatch }
        guard let code = value("code"), !code.isEmpty else { throw Failure.noCode }
        return code
    }
}
