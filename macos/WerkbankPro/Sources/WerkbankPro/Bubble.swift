import SwiftUI
import WerkbankProCore

/// The 2.4 s pulse of a working ring: opacity down to 0.35 at half time. Still under reduce motion.
private struct Pulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    func body(content: Content) -> some View {
        content
            .opacity(dim ? 0.35 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

/// The three states at 10 px: header and legend.
struct SpaceMark: View {
    let state: SpaceState

    var body: some View {
        switch state {
        case .you: Circle().fill(Hy.starlight).frame(width: 10, height: 10)
        case .now: Circle().strokeBorder(Hy.classG, lineWidth: 2).frame(width: 10, height: 10).modifier(Pulse())
        case .off: Circle().strokeBorder(Hy.faint, lineWidth: 1.5).frame(width: 10, height: 10)
        }
    }
}

/// The app's color: 12 px with a 1 px faint outline so a dark pick shows on the sky.
struct ColorDot: View {
    let hex: UInt32

    var body: some View {
        Circle().fill(Color(hex: hex)).overlay(Circle().strokeBorder(Hy.faint, lineWidth: 1)).frame(width: 12, height: 12)
    }
}

/// One app: a disc whose fill and ring say what it needs, dimmer the longer the app is quiet (full under the pointer).
struct Bubble: View {
    let app: SpaceApp
    let d: CGFloat
    let now: Int64
    let action: () -> Void
    @State private var hovering = false

    private var nameSize: CGFloat { d >= 240 ? 26 : d >= 180 ? 20 : d >= 140 ? 15 : 12 }
    private var needSize: CGFloat { d >= 240 ? 17 : d >= 180 ? 15 : 13 }
    private var needsText: String { "\(app.needs) need\(app.needs == 1 ? "s" : "") you" }
    private var statsText: String { "\(app.agents) agent\(app.agents == 1 ? "" : "s") · \(app.open) open" }
    private var fill: Color {
        switch app.state {
        case .you: hovering ? Hy.starlightPress : Hy.starlight
        case .now: hovering ? Hy.skyHigh : Hy.skyRaised
        case .off: hovering ? Hy.skyHigh : .clear
        }
    }

    private var fade: Double { app.fade(now: now) }
    private var quietText: String {
        guard fade < 1 else { return "" }
        let n = app.quietDays(now: now)
        return ", quiet for \(n) day\(n == 1 ? "" : "s")"
    }

    private var textColor: Color { app.state == .you ? Hy.onStarlight : app.state == .now ? Hy.starlight : Hy.dust }

    /// The app color for the name, when the bubble's fill is not the light one and the color reads on it.
    private var nameColor: Color? {
        let fill: UInt32
        switch app.state {
        case .you: return nil
        case .now: fill = 0x10161d // Hy.skyRaised
        case .off: fill = 0x0a0e13 // Hy.sky, under the clear fill
        }
        return app.nameColor(onFill: fill).map { Color(hex: $0) }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                if let c = app.color {
                    ColorDot(hex: c)
                }
                Text(app.name)
                    .font(Hy.mono(nameSize, 500))
                    .foregroundStyle(nameColor ?? textColor)
                    .multilineTextAlignment(.center)
                if d >= 140 {
                    Text(statsText).font(Hy.ui(12))
                }
                if app.needs > 0 {
                    Text(needsText).font(Hy.ui(needSize, 600))
                }
                if app.state == .off {
                    Text("quiet").font(Hy.ui(11)).foregroundStyle(Hy.faint)
                }
            }
            .padding(10)
            .foregroundStyle(textColor)
            .frame(width: d, height: d)
            .background(Circle().fill(fill))
            .overlay {
                switch app.state {
                case .you: EmptyView()
                case .now: Circle().strokeBorder(Hy.classG, lineWidth: 3).modifier(Pulse())
                case .off: Circle().strokeBorder(Hy.faint, lineWidth: 1.5)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .opacity(hovering ? 1 : spaceFadeOpacity(fade))
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .accessibilityLabel("\(app.name): \(app.agents) agents working, \(app.needs) waiting on you, \(app.open) open\(quietText)")
    }
}

/// The sessions of a hovered bubble: one dot each on a ring outside its edge, `+N` past the cap,
/// and a label beside the dot under the pointer. `open` gets the session's URL, or nil for `+N`.
struct SessionDots: View {
    let sessions: [FeedSession]
    let diameter: CGFloat
    let open: (String?) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    @State private var pointed: String?

    var body: some View {
        let dots = spaceDots(sessions)
        let pos = spaceSatellites(count: dots.shown.count + (dots.more > 0 ? 1 : 0), diameter: diameter)
        let box = diameter + 2 * (spaceDotRing + spaceDotSize)
        func at(_ i: Int) -> CGPoint { CGPoint(x: box / 2 + pos[i].x, y: box / 2 + pos[i].y) }
        return ZStack {
            ForEach(Array(dots.shown.enumerated()), id: \.element.sessionUrl) { i, s in
                SessionDot(session: s) { open(s.sessionUrl) }
                    .onHover { inside in
                        if inside { pointed = s.sessionUrl } else if pointed == s.sessionUrl { pointed = nil }
                    }
                    .position(at(i))
            }
            if dots.more > 0 {
                Button { open(nil) } label: {
                    Text("+\(dots.more)")
                        .font(Hy.mono(11, 500))
                        .foregroundStyle(Hy.dust)
                        .frame(width: spaceDotSize, height: spaceDotSize)
                        .background(Circle().fill(Hy.sky))
                        .overlay(Circle().strokeBorder(Hy.neatlineStrong, lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(dots.more) more sessions")
                .position(at(dots.shown.count))
            }
            if let i = dots.shown.firstIndex(where: { $0.sessionUrl == pointed }) {
                // Beside the dot, away from the bubble: to the right on the right half (and at the top), else to the left.
                let p = at(i), right = pos[i].x >= -0.5, w: CGFloat = 480
                EdgeLabel(session: dots.shown[i], text: sessionDotLabel(dots.shown[i]))
                    .fixedSize()
                    .frame(width: w, alignment: right ? .leading : .trailing)
                    .position(x: p.x + (right ? 1 : -1) * (spaceDotSize / 2 + Hy.s2 + w / 2), y: p.y)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: box, height: box)
        .opacity(visible ? 1 : 0)
        .onAppear {
            if reduceMotion { visible = true } else { withAnimation(.easeOut(duration: 0.12)) { visible = true } }
        }
    }
}

/// "#64 Show agents on hover · working", the title cut at 40 characters.
func sessionDotLabel(_ s: FeedSession) -> String {
    "#\(s.proposalId) \(ellipsized(s.proposalTitle, to: 40)) · \(s.panelState.word)"
}

/// One session: `#<proposal>` in a 30 px disc drawn like its state mark.
private struct SessionDot: View {
    let session: FeedSession
    let action: () -> Void

    var body: some View {
        let state = session.panelState
        Button(action: action) {
            Text("#\(session.proposalId)")
                .font(Hy.mono(11, 500))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 2)
                .foregroundStyle(state == .needsYou ? Hy.onStarlight : state == .working ? Hy.classG : Hy.dust)
                .frame(width: spaceDotSize, height: spaceDotSize)
                .background(Circle().fill(state == .needsYou ? Hy.starlight : Hy.sky))
                .overlay {
                    switch state {
                    case .needsYou: EmptyView()
                    case .working: Circle().strokeBorder(Hy.classG, lineWidth: 2).modifier(Pulse())
                    case .quiet: Circle().strokeBorder(Hy.faint, lineWidth: 1.5)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(sessionDotLabel(session))
    }
}
