import Foundation

/// The werkbank request page of a proposal: https://werkbank.hyad.app/p/<project>/<proposal> (proposal #67).
public func proposalURL(project: String, proposal: Int) -> URL {
    var c = URLComponents()
    c.scheme = "https"
    c.host = "werkbank.hyad.app"
    c.path = "/p/\(project)/\(proposal)"
    return c.url!
}
