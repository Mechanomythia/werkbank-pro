import AppKit
import SwiftUI
import WerkbankProCore

/// A session's state: "waiting" needs you, "working" works, anything else is quiet.
enum SessionState {
    case working, needsYou, quiet

    init(_ status: String) {
        switch status {
        case "waiting": self = .needsYou
        case "working": self = .working
        default: self = .quiet
        }
    }

    var word: String {
        switch self {
        case .working: return "working"
        case .needsYou: return "needs you"
        case .quiet: return "quiet"
        }
    }
    var edgeColor: Color {
        switch self {
        case .working: return Hy.classG
        case .needsYou: return Hy.starlight
        case .quiet: return Hy.neatlineStrong
        }
    }
    var edgeWidth: CGFloat {
        switch self {
        case .working: return 1.5
        case .needsYou: return 2.5
        case .quiet: return 1
        }
    }
    var panelBorder: Color { self == .quiet ? Hy.neatline : edgeColor }
    var panelBorderWidth: CGFloat { self == .needsYou ? 2 : 1 }
}

extension FeedSession {
    var tag: String { "#\(proposalId) \(agent)" }
}

/// The 10 px state mark: ring while working, filled when it needs you, thin ring when quiet.
struct StateMark: View {
    let state: SessionState
    var body: some View {
        Group {
            switch state {
            case .working: Circle().strokeBorder(Hy.classG, lineWidth: 2)
            case .needsYou: Circle().fill(Hy.starlight)
            case .quiet: Circle().strokeBorder(Hy.faint, lineWidth: 1.5)
            }
        }
        .frame(width: 10, height: 10)
    }
}

/// The label on an edge.
struct EdgeLabel: View {
    let session: FeedSession
    var body: some View {
        let state = SessionState(session.status)
        Text(session.tag)
            .font(Hy.mono(12, 500))
            .foregroundStyle(state == .needsYou ? Hy.onStarlight : state == .working ? Hy.classG : Hy.dust)
            .padding(.horizontal, Hy.s2)
            .frame(height: 22)
            .background(RoundedRectangle(cornerRadius: Hy.r1).fill(state == .needsYou ? Hy.starlight : Hy.sky))
            .overlay(RoundedRectangle(cornerRadius: Hy.r1).strokeBorder(state == .needsYou ? Hy.starlight : state.edgeColor, lineWidth: 1))
    }
}

/// One Claude session: header, then the claude.ai page as a pooled web view.
/// Clicking the web view of a small panel brings it forward (`bringForward`).
struct SessionPanel: View {
    let session: FeedSession
    var showsWeb = true
    var bringForward: (() -> Void)? = nil
    let close: () -> Void

    var body: some View {
        let state = SessionState(session.status)
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Hy.s2) {
                    StateMark(state: state)
                    Text(session.tag).font(Hy.mono(12.5, 500)).foregroundStyle(Hy.starlight).lineLimit(1)
                    Spacer(minLength: 0)
                    Button("Open") {
                        if let u = URL(string: session.sessionUrl) { NSWorkspace.shared.open(u) }
                    }
                    Button("Close", action: close)
                }
                .buttonStyle(HyButton(kind: .quiet, small: true))
                HStack(spacing: Hy.s2) {
                    Text(state.word).foregroundStyle(Hy.dust)
                    Text(session.proposalTitle).foregroundStyle(Hy.starlight).lineLimit(1)
                }
                .font(Hy.ui(13))
                .frame(height: 20)
            }
            .padding(EdgeInsets(top: 4, leading: 12, bottom: 10, trailing: 4))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Hy.skyRaised)
            Neatline()
            ZStack {
                Color(hex: 0x1c1c1c)
                if showsWeb, let url = URL(string: session.sessionUrl) {
                    WebHost(key: "session/\(session.sessionUrl)", url: url)
                    if let bringForward {
                        Color.clear.contentShape(Rectangle()).onTapGesture(perform: bringForward)
                    }
                }
            }
        }
        .overlay(Rectangle().strokeBorder(state.panelBorder, lineWidth: state.panelBorderWidth))
        .clipped()
    }
}
