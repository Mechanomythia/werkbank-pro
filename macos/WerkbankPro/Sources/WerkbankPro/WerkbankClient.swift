import Foundation
import Observation
import WebKit
import WerkbankProCore

enum ClientError: Error {
    case signedOut
    case http(Int)
}

/// Reads werkbank's JSON endpoints from one hidden web view on werkbank.hyad.app, so
/// requests carry the signed-in cookies and the app stores no token.
@MainActor
@Observable
final class WerkbankClient {
    enum State { case unknown, signedOut, signedIn }
    private(set) var state = State.unknown

    static let home = URL(string: "https://werkbank.hyad.app/")!
    @ObservationIgnored private let web: WKWebView
    @ObservationIgnored private let loader = PageLoader()

    init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        web = WKWebView(frame: .zero, configuration: config)
        web.customUserAgent = WebPool.userAgent
        web.navigationDelegate = loader
    }

    func needsYou() async throws -> NeedsYou {
        try JSONDecoder().decode(NeedsYou.self, from: try await get("/api/needs-you"))
    }

    func sessions(project: String) async throws -> [FeedSession] {
        var c = URLComponents()
        c.path = "/api/sessions"
        c.queryItems = [URLQueryItem(name: "project", value: project)]
        let path = c.string ?? "/api/sessions"
        return try JSONDecoder().decode(SessionsFeed.self, from: try await get(path)).sessions
    }

    /// Throws ClientError.http(404) on a werkbank without the feed.
    func chatThreads(project: String) async throws -> [FeedThread] {
        var c = URLComponents()
        c.path = "/api/chat-threads"
        c.queryItems = [URLQueryItem(name: "project", value: project)]
        let path = c.string ?? "/api/chat-threads"
        return try JSONDecoder().decode(ChatThreadsFeed.self, from: try await get(path)).threads
    }

    /// Loads hyad's one-time handoff link in the hidden view, which sets werkbank's
    /// session cookie, then reads the feed once so the state becomes signed in.
    func signIn(handoff url: URL) async throws {
        await loader.load(url, in: web)
        _ = try await needsYou()
    }

    private func get(_ path: String) async throws -> Data {
        // Werkbank sends a signed-out visitor to sign-in; then the page is no longer on werkbank's origin.
        if web.url?.host != Self.home.host {
            await loader.load(Self.home, in: web)
        }
        guard web.url?.host == Self.home.host else { throw signedOut() }
        let reply: Any?
        do {
            reply = try await web.callAsyncJavaScript("""
                const r = await fetch(path, {credentials: 'include'});
                return {status: r.status, redirected: r.redirected,
                        type: r.headers.get('content-type') || '', body: await r.text()};
                """, arguments: ["path": path], in: nil, contentWorld: .page)
        } catch {
            throw signedOut() // a cross-origin redirect to sign-in makes fetch throw
        }
        guard let r = reply as? [String: Any], let status = r["status"] as? Int,
              let body = r["body"] as? String else { throw ClientError.http(0) }
        let redirected = r["redirected"] as? Bool ?? false
        let type = r["type"] as? String ?? ""
        if status == 401 || status == 403 || redirected || !type.contains("json") && status == 200 {
            throw signedOut()
        }
        guard status == 200 else { throw ClientError.http(status) }
        state = .signedIn
        return Data(body.utf8)
    }

    private func signedOut() -> ClientError {
        state = .signedOut
        return .signedOut
    }
}

/// Loads a page and returns when it finished or failed.
@MainActor
private final class PageLoader: NSObject, WKNavigationDelegate {
    private var waiting: CheckedContinuation<Void, Never>?

    func load(_ url: URL, in web: WKWebView) async {
        await withCheckedContinuation { c in
            waiting = c
            web.load(URLRequest(url: url))
        }
    }

    private func done() {
        waiting?.resume()
        waiting = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { done() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { done() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { done() }
}
