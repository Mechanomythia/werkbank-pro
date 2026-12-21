import Foundation

/// The werkbank request page of a proposal: https://werkbank.hyad.app/p/<project>/<proposal> (proposal #67).
public func proposalURL(project: String, proposal: Int) -> URL {
    var c = URLComponents()
    c.scheme = "https"
    c.host = "werkbank.hyad.app"
    c.path = "/p/\(project)/\(proposal)"
    return c.url!
}

/// n of https://werkbank.hyad.app/p/<project>/<n>: only that host and project, n only digits,
/// nothing after it but a trailing slash, a query or a fragment. Anything else is nil.
public func proposalNumber(in url: URL, project: String) -> Int? {
    guard url.scheme?.lowercased() == "https", url.host?.lowercased() == "werkbank.hyad.app", url.port == nil else { return nil }
    let parts = url.path.split(separator: "/", omittingEmptySubsequences: false)
    guard parts.count == 4, parts[0].isEmpty, parts[1] == "p", parts[2] == project,
          !parts[3].isEmpty, parts[3].allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
    return Int(parts[3])
}
