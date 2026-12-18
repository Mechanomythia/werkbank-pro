import Foundation

public enum LinkDecision: Equatable {
    case inside, browser
}

/// Which links stay in the app's webviews. Exact https hosts only.
/// accounts.google.com and appleid.apple.com stay inside because "Sign in with
/// Google/Apple" on hyad's sign-in page navigates there; sent to the browser,
/// the sign-in would finish in the wrong cookie jar and never reach the app.
public func linkDecision(for url: URL) -> LinkDecision {
    let allowed: Set<String> = [
        "werkbank.hyad.app", "hyad.app", "platform.hyad.app", "claude.ai",
        "accounts.google.com", "appleid.apple.com",
    ]
    guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return .browser }
    return allowed.contains(host) ? .inside : .browser
}
