import Foundation

/// GET /api/needs-you. Timestamps are ms since the epoch. Unknown keys are ignored.
public struct NeedsYou: Codable, Equatable {
    public var projects: [FeedProject]
    public var questions: [FeedQuestion]
    public var truncated: Bool
}

public struct FeedProject: Codable, Equatable, Identifiable {
    public struct Proposals: Codable, Equatable {
        public var total: Int
        public var active: Int
    }
    public var id: String
    public var title: String
    public var url: String
    public var proposals: Proposals
    public var openQuestions: Int
    public var openTasks: Int
    public var reviews: Int
    public var activeAgents: Int
    public var updatedAt: Int64
    public var color: String? // "#rrggbb"; older werkbank versions omit it
}

public struct FeedQuestion: Codable, Equatable, Identifiable {
    public var id: String
    public var projectId: String
    public var proposalTitle: String
    public var header: String
    public var question: String
    public var mode: String
    public var createdAt: Int64
    public var url: String
}

/// GET /api/sessions?project=<pid>.
public struct SessionsFeed: Codable, Equatable {
    public var sessions: [FeedSession]
}

public struct FeedSession: Codable, Equatable {
    public var proposalId: Int
    public var proposalTitle: String
    public var agent: String
    public var role: String
    public var status: String // working | waiting | idle | done | failed
    public var activity: String
    public var sessionUrl: String
    public var lastSeenAt: Int64
    public var state: String? // needs-you | working | quiet; older werkbank versions omit it

    /// The panel state: werkbank's `state` when known, else derived from `status`.
    public var panelState: SessionState {
        state.flatMap(SessionState.init(state:)) ?? SessionState(status: status)
    }
}

/// How a session panel looks: it needs you, works, or is quiet.
public enum SessionState: Equatable {
    case working, needsYou, quiet

    init?(state: String) {
        switch state {
        case "needs-you": self = .needsYou
        case "working": self = .working
        case "quiet": self = .quiet
        default: return nil
        }
    }

    /// "waiting" needs you, "working" works, anything else is quiet.
    init(status: String) {
        switch status {
        case "waiting": self = .needsYou
        case "working": self = .working
        default: self = .quiet
        }
    }
}

/// GET /api/chat-threads?project=<pid>: newest first, archived left out. 404 on an older werkbank.
public struct ChatThreadsFeed: Codable, Equatable {
    public var threads: [FeedThread]
}

public struct FeedThread: Codable, Equatable, Identifiable {
    public var id: Int // 0 is General
    public var title: String
    public var proposalId: Int?
    public var lastSeq: Int
    public var updatedAt: Int64
}
