import Foundation

/// The last lastSeq shown per "<project>/<thread>"; a thread with a higher lastSeq is unread.
/// A thread never shown counts as seen at 0. Persisted in UserDefaults.
public struct ChatSeen {
    private let defaults: UserDefaults
    private let key: String
    private var seen: [String: Int]

    public init(defaults: UserDefaults = .standard, key: String = "chatSeen") {
        self.defaults = defaults
        self.key = key
        seen = defaults.dictionary(forKey: key) as? [String: Int] ?? [:]
    }

    public func isUnread(project: String, _ t: FeedThread) -> Bool {
        t.lastSeq > (seen["\(project)/\(t.id)"] ?? 0)
    }

    public mutating func markSeen(project: String, _ t: FeedThread) {
        let k = "\(project)/\(t.id)"
        guard t.lastSeq != seen[k] else { return }
        seen[k] = t.lastSeq
        defaults.set(seen, forKey: key)
    }
}
