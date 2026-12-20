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
    public var color: UInt32? // 0xrrggbb

    public init(id: String, name: String, questions: Int = 0, tasks: Int = 0, reviews: Int = 0,
                agents: Int = 0, open: Int = 0, updatedAt: Int64 = 0, color: UInt32? = nil) {
        self.id = id; self.name = name; self.questions = questions; self.tasks = tasks
        self.reviews = reviews; self.agents = agents; self.open = open; self.updatedAt = updatedAt
        self.color = color
    }

    public init(_ p: FeedProject, agents: Int) {
        self.init(id: p.id, name: p.title, questions: p.openQuestions, tasks: p.openTasks, reviews: p.reviews,
                  agents: agents, open: p.proposals.active, updatedAt: p.updatedAt, color: parseHexColor(p.color))
    }

    /// What waits on the owner.
    public var needs: Int { questions + tasks + reviews }
    public var state: SpaceState { needs > 0 ? .you : agents > 0 ? .now : .off }
    public var score: Int { 3 * needs + agents + open }

    /// How fresh the app is at `now` (ms): `spaceFade` of its age; an app with agents working is always 1.
    public func fade(now: Int64) -> Double {
        state == .now || updatedAt <= 0 ? 1 : spaceFade(ageMs: now - updatedAt)
    }

    /// Whole days since the last activity at `now` (ms).
    public func quietDays(now: Int64) -> Int { Int(max(0, now - updatedAt) / spaceDayMs) }

    /// The app color for the name on a bubble with this fill, when it has at least 3:1 contrast.
    public func nameColor(onFill fill: UInt32) -> UInt32? {
        color.flatMap { contrastRatio($0, fill) >= 3 ? $0 : nil }
    }
}

/// `#rrggbb` (any case) as 0xrrggbb; anything else is nil.
public func parseHexColor(_ s: String?) -> UInt32? {
    guard let s, s.utf8.count == 7, s.hasPrefix("#"), s.dropFirst().allSatisfy(\.isHexDigit) else { return nil }
    return UInt32(s.dropFirst(), radix: 16)
}

/// WCAG contrast ratio of two 0xrrggbb colors, 1 to 21.
public func contrastRatio(_ a: UInt32, _ b: UInt32) -> Double {
    func luminance(_ c: UInt32) -> Double {
        let l = [16, 8, 0].map { shift -> Double in
            let v = Double((c >> UInt32(shift)) & 0xff) / 255
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
    }
    let (x, y) = (luminance(a), luminance(b))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}

// MARK: Fading with age

public let spaceDayMs: Int64 = 86_400_000
/// A bubble is fresh up to `spaceFadeStart`, fully faded from `spaceFadeEnd` (ms of quiet).
public let spaceFadeStart = spaceDayMs, spaceFadeEnd = 14 * spaceDayMs
/// A fully faded bubble's share of its rank size, and its opacity.
public let spaceFadeMinScale = 0.6, spaceFadeMinOpacity = 0.4

/// 1 up to `spaceFadeStart`, linearly down to 0 at `spaceFadeEnd`, 0 after. A negative age (the future) is 1.
public func spaceFade(ageMs: Int64) -> Double {
    if ageMs <= spaceFadeStart { return 1 }
    if ageMs >= spaceFadeEnd { return 0 }
    return 1 - Double(ageMs - spaceFadeStart) / Double(spaceFadeEnd - spaceFadeStart)
}

/// Diameter factor and opacity for a fade `f`.
public func spaceFadeScale(_ f: Double) -> Double { spaceFadeMinScale + (1 - spaceFadeMinScale) * f }
public func spaceFadeOpacity(_ f: Double) -> Double { spaceFadeMinOpacity + (1 - spaceFadeMinOpacity) * f }

/// Rank 0 first. Needs you: score weighted by freshness at `now` (ms), then newest. Activity: newest. Name: alphabetical.
public func spaceRank(_ apps: [SpaceApp], by order: SpaceOrder, now: Int64) -> [SpaceApp] {
    apps.sorted { a, b in
        switch order {
        case .needsYou:
            let (x, y) = (Double(a.score) * a.fade(now: now), Double(b.score) * b.fade(now: now))
            if x != y { return x > y }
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

// MARK: Session dots around a hovered bubble

/// Gap from a bubble's edge to the center ring of its dots, a dot's diameter, and the most dots shown.
public let spaceDotRing = 18.0, spaceDotSize = 30.0, spaceDotsMax = 8

/// Dot centers relative to the bubble's center, on a ring `spaceDotRing` outside its edge:
/// the first at the top, then clockwise (y grows downward, as on screen).
public func spaceSatellites(count: Int, diameter: Double) -> [(x: Double, y: Double)] {
    let r = diameter / 2 + spaceDotRing
    return (0..<count).map { i in
        let a = 2 * Double.pi * Double(i) / Double(count) - Double.pi / 2
        return (x: r * cos(a), y: r * sin(a))
    }
}

/// The sessions that get a dot, in proposal-number order. Above `max`: the first `max - 1`
/// and a count for the `+N` dot.
public func spaceDots(_ sessions: [FeedSession], max: Int = spaceDotsMax) -> (shown: [FeedSession], more: Int) {
    let sorted = sessions.sorted { $0.proposalId < $1.proposalId }
    guard sorted.count > max else { return (sorted, 0) }
    return (Array(sorted.prefix(max - 1)), sorted.count - (max - 1))
}

/// Which bubble the pointer is over. The bubble already hovered keeps it out to its dots' outer
/// edge (plus a little slack), so moving from the bubble onto a dot does not drop the dots.
public func spaceHover(at p: (x: Double, y: Double), centers: [(x: Double, y: Double)], diameters: [Double], current: Int?) -> Int? {
    func dist(_ i: Int) -> Double { hypot(p.x - centers[i].x, p.y - centers[i].y) }
    if let i = current, centers.indices.contains(i), dist(i) <= diameters[i] / 2 + spaceDotRing + spaceDotSize / 2 + 4 {
        return i
    }
    return centers.indices.first { dist($0) <= diameters[$0] / 2 }
}

/// `s` cut to at most `n` characters, the last one an ellipsis when cut.
public func ellipsized(_ s: String, to n: Int) -> String {
    s.count <= n ? s : String(s.prefix(n - 1)) + "…"
}
