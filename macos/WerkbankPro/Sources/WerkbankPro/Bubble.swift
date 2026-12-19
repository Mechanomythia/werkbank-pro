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

/// One app: a disc whose fill and ring say what it needs.
struct Bubble: View {
    let app: SpaceApp
    let d: CGFloat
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
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .accessibilityLabel("\(app.name): \(app.agents) agents working, \(app.needs) waiting on you, \(app.open) open")
    }
}
