import Foundation

public enum LinkDecision: Equatable {
    case inside, browser
}

/// Which links stay in the app's webviews. Exact https hosts only.
/// accounts.google.com and appleid.apple.com stay inside because "Sign in with
/// Google/Apple" on hyad's sign-in page navigates there; sent to the browser,
/// the sign-in would finish in the wrong cookie jar and never reach the app.
/// werkbank's sign-in runs through auth.hyad.app (werkbank -> auth.hyad.app ->
/// platform.hyad.app/sign-in -> auth.hyad.app -> werkbank). "Continue with GitHub"
/// goes to github.com's sign-in pages only, so other GitHub links still open in the browser.
public func linkDecision(for url: URL) -> LinkDecision {
    let allowed: Set<String> = [
        "werkbank.hyad.app", "hyad.app", "platform.hyad.app", "auth.hyad.app", "claude.ai",
        "accounts.google.com", "appleid.apple.com",
    ]
    guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return .browser }
    if allowed.contains(host) { return .inside }
    if host == "github.com", ["/login", "/session", "/sessions"].contains(where: { url.path == $0 || url.path.hasPrefix($0 + "/") }) {
        return .inside
    }
    return .browser
}
