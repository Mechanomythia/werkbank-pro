import AppKit
import SwiftUI
import WebKit
import WerkbankProCore

/// Keeps WKWebViews alive by key while the app runs, so a page keeps its
/// scroll, input and session when the user leaves and comes back. All views
/// share WKWebsiteDataStore.default(): one sign-in to hyad and to claude.ai.
@MainActor
final class WebPool {
    static let shared = WebPool()
    /// Safari's UA, so Google sign-in does not refuse the embedded view (disallowed_useragent).
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Safari/605.1.15"

    private var views: [String: WKWebView] = [:]
    private let delegate = LinkDelegate()

    /// The view for `key` if it was made already.
    func existing(_ key: String) -> WKWebView? { views[key] }

    /// The view for `key`; created and loaded with `url` on first use.
    func view(_ key: String, url: URL) -> WKWebView {
        if let v = views[key] { return v }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let v = WKWebView(frame: .zero, configuration: config)
        v.customUserAgent = Self.userAgent
        v.navigationDelegate = delegate
        v.uiDelegate = delegate
        v.load(URLRequest(url: url))
        views[key] = v
        return v
    }
}

/// The link policy as navigation delegate: allowed hosts load inside, everything else
/// and every new-window request goes to the default browser.
@MainActor
final class LinkDelegate: NSObject, WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard navigationAction.targetFrame?.isMainFrame ?? false, let url = navigationAction.request.url else {
            decisionHandler(.allow) // subframes (embeds, sign-in widgets) load as the page asks
            return
        }
        if linkDecision(for: url) == .inside {
            decisionHandler(.allow)
        } else {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url { NSWorkspace.shared.open(url) }
        return nil
    }
}

/// Shows the pooled web view for `key` in SwiftUI.
struct WebHost: NSViewRepresentable {
    let key: String
    let url: URL

    func makeNSView(context: Context) -> WKWebView { WebPool.shared.view(key, url: url) }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
