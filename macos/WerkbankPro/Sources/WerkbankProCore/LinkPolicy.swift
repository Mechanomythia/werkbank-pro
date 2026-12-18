import Foundation

public enum LinkDecision: Equatable {
    case inside, browser
}

/// Which links stay in the app's webviews. Exact https hosts only.
/// Sign-in with a passkey, Google or GitHub runs in the system sheet (HyadSignIn), so
/// their pages open in the browser. auth.hyad.app stays inside: the webview's own
/// fallback sign-in (werkbank -> auth.hyad.app -> platform.hyad.app/sign-in -> auth.hyad.app
/// -> werkbank) and the handoff can pass it.
public func linkDecision(for url: URL) -> LinkDecision {
    let allowed: Set<String> = [
        "werkbank.hyad.app", "hyad.app", "platform.hyad.app", "auth.hyad.app", "claude.ai",
    ]
    guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return .browser }
    return allowed.contains(host) ? .inside : .browser
}
