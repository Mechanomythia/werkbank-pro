import Foundation
import Observation

/// What the All apps screen last read: kept while the app runs, and in a file across launches,
/// so the bubbles draw at once and catch up behind it.
@Observable
public final class SpaceCache {
    public private(set) var projects: [FeedProject] = []
    public private(set) var sessions: [String: [FeedSession]] = [:]
    /// The time bubbles fade against: set on every refresh.
    public private(set) var clock = Date()
    /// When the needs-you feed last answered; nil until the first refresh of this launch.
    public private(set) var refreshedAt: Date?
    /// When each app's sessions were last asked for (not saved: a launch reads everything again).
    @ObservationIgnored private var fetched: [String: Date] = [:]
    @ObservationIgnored private let file: URL?

    private struct Saved: Codable {
        var projects: [FeedProject]
        var sessions: [String: [FeedSession]]
    }

    /// ~/Library/Application Support/werkbank pro/space-cache.json
    public static var defaultFile: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("werkbank pro", isDirectory: true)
            .appendingPathComponent("space-cache.json")
    }

    /// Loads the file when there is one; a file that does not decode is deleted.
    public init(file: URL? = SpaceCache.defaultFile) {
        self.file = file
        guard let file, let data = try? Data(contentsOf: file) else { return }
        if let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            projects = saved.projects
            sessions = saved.sessions
        } else {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// True when the feed answered less than `seconds` ago, so a return to the screen need not fetch again.
    public func isFresh(now: Date = Date(), within seconds: TimeInterval = 10) -> Bool {
        guard let t = refreshedAt else { return false }
        return now.timeIntervalSince(t) < seconds
    }

    /// The needs-you feed answered: the bubbles redraw from it straight away.
    public func setProjects(_ projects: [FeedProject], now: Date = Date()) {
        self.projects = projects
        clock = now
        refreshedAt = now
    }

    /// Sessions are asked for at most once a minute per app; true marks this app as asked now.
    public func shouldFetchSessions(_ id: String, now: Date = Date()) -> Bool {
        if let t = fetched[id], now.timeIntervalSince(t) < 60 { return false }
        fetched[id] = now
        return true
    }

    /// An app's sessions; they stay until the next answer for that app replaces them.
    public func setSessions(_ list: [FeedSession], for id: String) {
        sessions[id] = list
    }

    /// Writes projects and sessions to the file, atomically. Failures are ignored: the cache is a convenience.
    public func save() {
        guard let file else { return }
        guard let data = try? JSONEncoder().encode(Saved(projects: projects, sessions: sessions)) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    /// Signed out: forget everything and delete the file, so another account never sees these apps.
    public func clear() {
        projects = []
        sessions = [:]
        fetched = [:]
        refreshedAt = nil
        if let file { try? FileManager.default.removeItem(at: file) }
    }
}
