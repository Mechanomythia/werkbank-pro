import Foundation

/// Sessions the user closed. An entry stores the session's lastSeenAt at the time of Close;
/// the session stays hidden until it reports again with a newer lastSeenAt. Persisted in UserDefaults.
public struct HiddenSessions {
    private let defaults: UserDefaults
    private let key: String
    private var closed: [String: Int]

    public init(defaults: UserDefaults = .standard, key: String = "hiddenSessions") {
        self.defaults = defaults
        self.key = key
        closed = defaults.dictionary(forKey: key) as? [String: Int] ?? [:]
    }

    public func isHidden(_ s: FeedSession) -> Bool {
        guard let seen = closed[s.sessionUrl] else { return false }
        return Int(s.lastSeenAt) <= seen
    }

    public mutating func hide(_ s: FeedSession) {
        closed[s.sessionUrl] = Int(s.lastSeenAt)
        defaults.set(closed, forKey: key)
    }

    public func visible(_ sessions: [FeedSession]) -> [FeedSession] {
        sessions.filter { !isHidden($0) }
    }

    /// Forgets sessions that are no longer listed.
    public mutating func prune(keeping sessions: [FeedSession]) {
        let listed = Set(sessions.map(\.sessionUrl))
        let kept = closed.filter { listed.contains($0.key) }
        if kept.count != closed.count {
            closed = kept
            defaults.set(closed, forKey: key)
        }
    }
}
