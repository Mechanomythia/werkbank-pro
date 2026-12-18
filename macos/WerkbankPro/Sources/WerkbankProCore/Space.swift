import Foundation

/// What a bubble shows: `you` wins over `now`, `now` over `off`.
public enum SpaceState: Equatable { case you, now, off }

public enum SpaceOrder: String, CaseIterable, Identifiable {
    case needsYou = "Needs you", activity = "Activity", name = "Name"
    public var id: String { rawValue }
}

public struct SpaceApp: Equatable, Identifiable {
    public var id: String
    public var name: String
    public var questions: Int
    public var tasks: Int
    public var reviews: Int
    public var agents: Int // sessions working
    public var open: Int   // active proposals
    public var updatedAt: Int64

    public init(id: String, name: String, questions: Int = 0, tasks: Int = 0, reviews: Int = 0,
                agents: Int = 0, open: Int = 0, updatedAt: Int64 = 0) {
        self.id = id; self.name = name; self.questions = questions; self.tasks = tasks
        self.reviews = reviews; self.agents = agents; self.open = open; self.updatedAt = updatedAt
    }

    public init(_ p: FeedProject, agents: Int) {
        self.init(id: p.id, name: p.title, questions: p.openQuestions, tasks: p.openTasks, reviews: p.reviews,
                  agents: agents, open: p.proposals.active, updatedAt: p.updatedAt)
    }

    /// What waits on the owner.
    public var needs: Int { questions + tasks + reviews }
    public var state: SpaceState { needs > 0 ? .you : agents > 0 ? .now : .off }
    public var score: Int { 3 * needs + agents + open }
}

/// Rank 0 first. Needs you: score, then newest. Activity: newest. Name: alphabetical.
public func spaceRank(_ apps: [SpaceApp], by order: SpaceOrder) -> [SpaceApp] {
    apps.sorted { a, b in
        switch order {
        case .needsYou:
            if a.score != b.score { return a.score > b.score }
            return a.updatedAt > b.updatedAt
        case .activity:
            return a.updatedAt > b.updatedAt
        case .name:
            let c = a.name.localizedCaseInsensitiveCompare(b.name)
            return c == .orderedSame ? a.id < b.id : c == .orderedAscending
        }
    }
}

/// 260 px for rank 0, linearly down to 96 px for the last rank.
public func spaceDiameters(count: Int) -> [Double] {
    (0..<count).map { count < 2 ? 260 : 260 - 164 * Double($0) / Double(count - 1) }
}

/// Centers relative to the middle (0, 0), in rank order: rank 0 in the middle, the rest on an
/// Archimedean spiral (flattened to suit a wide window), each at the first spot that keeps `gap`
/// to every placed bubble. The result may be larger than the field: the caller scales it.
public func spaceLayout(diameters: [Double], gap: Double = 16) -> [(x: Double, y: Double)] {
    var out: [(x: Double, y: Double)] = []
    for d in diameters {
        var theta = 0.0
        while true {
            let r = 3 * theta
            let p = (x: r * cos(theta), y: 0.7 * r * sin(theta))
            let free = out.indices.allSatisfy { i in
                hypot(out[i].x - p.x, out[i].y - p.y) >= (diameters[i] + d) / 2 + gap
            }
            if free { out.append(p); break }
            theta += 0.02
        }
    }
    return out
}

/// Factor (at most 1) that makes the layout fit a field with rank 0 kept in the middle.
public func spaceScale(diameters: [Double], centers: [(x: Double, y: Double)], fieldWidth: Double, fieldHeight: Double) -> Double {
    var halfW = 1.0, halfH = 1.0
    for (d, c) in zip(diameters, centers) {
        halfW = max(halfW, abs(c.x) + d / 2)
        halfH = max(halfH, abs(c.y) + d / 2)
    }
    return min(1, fieldWidth / 2 / halfW, fieldHeight / 2 / halfH)
}
