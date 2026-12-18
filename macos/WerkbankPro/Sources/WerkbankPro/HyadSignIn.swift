import AppKit
import AuthenticationServices
import Foundation
import WerkbankProCore

/// Signs in through hyad's app OAuth in the system sheet (passkeys, password manager, Google,
/// GitHub), then trades the bearer for a one-time handoff link. Nothing is stored but the
/// client id: the bearer and any refresh token are dropped when `handoffURL()` returns.
@MainActor
final class HyadSignIn: NSObject, ASWebAuthenticationPresentationContextProviding {
    private static let clientKey = "hyadClientID" // not a secret
    private var session: ASWebAuthenticationSession?

    /// Runs the sheet and returns the handoff URL to load in the sign-in webview.
    func handoffURL() async throws -> URL {
        let meta = try HyadAuth.metadata(from: try await fetch(URLRequest(url: HyadAuth.metadataURL)).0)
        let token: String
        do {
            token = try await accessToken(meta)
        } catch HyadAuth.Failure.invalidClient {
            UserDefaults.standard.removeObject(forKey: Self.clientKey)
            token = try await accessToken(meta) // registers again, once
        }
        var req = URLRequest(url: HyadAuth.handoffURL)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, status) = try await fetch(req)
        guard status == 200 else { throw HyadAuth.handoffFailure(status: status) }
        return try HyadAuth.handoff(from: data)
    }

    private func accessToken(_ meta: HyadAuth.Metadata) async throws -> String {
        let clientID = try await registeredClient(meta)
        let verifier = HyadAuth.randomToken(), state = HyadAuth.randomToken()
        let url = HyadAuth.authorizeURL(endpoint: meta.authorization_endpoint, clientID: clientID,
                                        challenge: HyadAuth.challenge(for: verifier), state: state)
        let callback = try await authenticate(url)
        let code = try HyadAuth.code(fromCallback: callback, state: state)
        var req = URLRequest(url: meta.token_endpoint)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = HyadAuth.tokenBody(code: code, clientID: clientID, verifier: verifier)
        let (data, status) = try await fetch(req)
        guard status == 200 else { throw HyadAuth.failure(status: status, data: data) }
        return try HyadAuth.accessToken(from: data)
    }

    private func registeredClient(_ meta: HyadAuth.Metadata) async throws -> String {
        if let id = UserDefaults.standard.string(forKey: Self.clientKey) { return id }
        var req = URLRequest(url: meta.registration_endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try HyadAuth.registrationBody()
        let (data, status) = try await fetch(req)
        guard (200..<300).contains(status) else { throw HyadAuth.failure(status: status, data: data) }
        let id = try HyadAuth.clientID(from: data)
        UserDefaults.standard.set(id, forKey: Self.clientKey)
        return id
    }

    private func fetch(_ req: URLRequest) async throws -> (Data, Int) {
        let (data, resp) = try await URLSession.shared.data(for: req)
        return (data, (resp as? HTTPURLResponse)?.statusCode ?? 0)
    }

    private func authenticate(_ url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { cont in
            let s = ASWebAuthenticationSession(url: url, callbackURLScheme: HyadAuth.callbackScheme) { callback, error in
                if let callback { cont.resume(returning: callback) }
                else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { cont.resume(throwing: HyadAuth.Failure.denied) }
                else { cont.resume(throwing: error ?? HyadAuth.Failure.noCode) }
            }
            s.presentationContextProvider = self
            s.prefersEphemeralWebBrowserSession = false // Safari's passkeys and sign-ins
            session = s
            if !s.start() { cont.resume(throwing: HyadAuth.Failure.server("sheet")) }
        }
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated { NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first ?? ASPresentationAnchor() }
    }

    static func message(_ error: Error) -> String {
        switch error as? HyadAuth.Failure {
        case .denied: return "Sign-in was cancelled."
        case .unauthorized: return "The sign-in did not go through."
        case .noAccess: return "This account has no access to werkbank."
        case .retry: return "werkbank is busy right now."
        default: return "Could not sign in."
        }
    }
}
