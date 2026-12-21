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
    private var owned: [String: LinkDelegate] = [:]

    /// The view for `key` if it was made already.
    func existing(_ key: String) -> WKWebView? { views[key] }

    /// The view for `key`; created and loaded with `url` on first use. `makeDelegate` replaces
    /// the link policy for this view (kept alive here, as a web view holds its delegate weakly).
    func view(_ key: String, url: URL, makeDelegate: (() -> LinkDelegate)? = nil) -> WKWebView {
        if let v = views[key] { return v }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let v = WKWebView(frame: .zero, configuration: config)
        v.customUserAgent = Self.userAgent
        let d = makeDelegate?() ?? delegate
        owned[key] = d
        v.navigationDelegate = d
        v.uiDelegate = d
        v.load(URLRequest(url: url))
        views[key] = v
        return v
    }
}

/// The link policy as navigation delegate: allowed hosts load inside, everything else
/// and every new-window request goes to the default browser.
@MainActor
class LinkDelegate: NSObject, WKNavigationDelegate, WKUIDelegate {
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

/// The chat view's link policy: a main-frame link to one of the project's proposal pages is
/// not loaded; `openProposal` gets its number. Every other link follows LinkDelegate.
final class ChatLinkDelegate: LinkDelegate {
    private let project: String
    private let openProposal: (Int) -> Void

    init(project: String, openProposal: @escaping (Int) -> Void) {
        self.project = project
        self.openProposal = openProposal
    }

    override func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                          decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.targetFrame?.isMainFrame ?? false, let url = navigationAction.request.url,
           let n = proposalNumber(in: url, project: project) {
            decisionHandler(.cancel)
            openProposal(n)
        } else {
            super.webView(webView, decidePolicyFor: navigationAction, decisionHandler: decisionHandler)
        }
    }

    override func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                          for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, let n = proposalNumber(in: url, project: project) {
            openProposal(n)
            return nil
        }
        return super.webView(webView, createWebViewWith: configuration, for: navigationAction, windowFeatures: windowFeatures)
    }
}

/// Shows the pooled web view for `key` in SwiftUI, at `zoom`. With `onClick`, a click
/// runs it instead of reaching the page, while scrolling still reaches the page.
struct WebHost: NSViewRepresentable {
    let key: String
    let url: URL
    var zoom: CGFloat = 1
    var makeDelegate: (() -> LinkDelegate)? = nil
    var onClick: (() -> Void)? = nil

    func makeCoordinator() -> ClickCatcher { ClickCatcher() }

    func makeNSView(context: Context) -> WKWebView {
        let v = WebPool.shared.view(key, url: url, makeDelegate: makeDelegate)
        updateNSView(v, context: context)
        return v
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        if nsView.pageZoom != zoom { nsView.pageZoom = zoom }
        context.coordinator.attach(to: nsView, action: onClick)
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: ClickCatcher) {
        coordinator.attach(to: nsView, action: nil)
    }
}

/// One host's click recognizer on a pooled web view. The view is shared between a small
/// and an enlarged panel, so each host adds and removes only its own recognizer.
@MainActor
final class ClickCatcher: NSObject {
    private var recognizer: NSClickGestureRecognizer?
    private var action: (() -> Void)?

    func attach(to view: NSView, action: (() -> Void)?) {
        self.action = action
        if action == nil {
            if let r = recognizer { r.view?.removeGestureRecognizer(r) }
            recognizer = nil
        } else if recognizer == nil {
            let r = NSClickGestureRecognizer(target: self, action: #selector(clicked))
            r.delaysPrimaryMouseButtonEvents = true // the click does not also land in the page
            view.addGestureRecognizer(r)
            recognizer = r
        }
    }

    @objc private func clicked() { action?() }
}
