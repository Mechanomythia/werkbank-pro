import AppKit
import SwiftUI
import WebKit
import WerkbankProCore

/// Inside an app: the werkbank page on top, each open Claude session below on an edge.
struct ProjectView: View {
    @Environment(WerkbankClient.self) private var client
    let projectID: String
    /// A session to bring forward on arrival (a click on its dot in the Space).
    var focus: String? = nil
    let back: () -> Void

    @State private var project: FeedProject?
    @State private var sessions: [FeedSession] = []
    @State private var hidden = HiddenSessions()
    @State private var focused: String?
    /// The page the werkbank view shows now; it follows the view's navigation.
    @State private var shownURL: URL?

    private var shown: [FeedSession] { hidden.visible(sessions) }
    private var pageURL: URL { URL(string: "https://werkbank.hyad.app/p/\(projectID)")! }
    private var webKey: String { "project/\(projectID)" }
    private var werkbankView: WKWebView { WebPool.shared.view(webKey, url: pageURL) }
    private var title: String { project?.title ?? projectID }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Neatline()
            GeometryReader { g in main(g.size) }
            Neatline()
            footer
        }
        .background(Hy.sky)
        // Esc puts a brought-forward session back; otherwise it returns to the Space.
        .background(
            Button("") { if focused != nil { focused = nil } else { back() } }
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .frame(width: 0, height: 0)
        )
        .onAppear { focused = focus }
        .task(id: projectID) {
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private func load() async {
        if let n = try? await client.needsYou() { project = n.projects.first { $0.id == projectID } }
        if let s = try? await client.sessions(project: projectID) {
            hidden.prune(keeping: s)
            sessions = s
        }
    }

    private var topBar: some View {
        HStack(spacing: Hy.s4) {
            Button("All apps", action: back).buttonStyle(HyButton(kind: .secondary, small: true))
            if let c = parseHexColor(project?.color) { ColorDot(hex: c) }
            Text(title).font(Hy.mono(15, 500)).foregroundStyle(Hy.starlight)
            Spacer()
            let working = sessions.filter { $0.panelState == .working }.count
            HStack(spacing: Hy.s2) {
                StateMark(state: .working)
                Text("\(working) agents working")
            }
            .font(Hy.ui(13)).foregroundStyle(Hy.dust)
            let need = (project?.openQuestions ?? 0) + (project?.openTasks ?? 0) + (project?.reviews ?? 0)
            HStack(spacing: Hy.s2) {
                StateMark(state: .needsYou)
                Text("\(need) need you").fontWeight(.semibold)
            }
            .font(Hy.ui(13)).foregroundStyle(Hy.starlight)
        }
        .padding(.horizontal, Hy.s4)
        .frame(height: 52)
        .background(Hy.skyRaised)
    }

    private var footer: some View {
        HStack(spacing: 20) {
            HStack(spacing: 4) { kbd("esc"); Text("all apps") }
            HStack(spacing: 4) { kbd("⌘K"); Text("find an app") }
            Spacer()
            Text("\(title) · \(shown.count) sessions").font(Hy.mono(11.5)).foregroundStyle(Hy.faint)
        }
        .font(Hy.ui(12))
        .foregroundStyle(Hy.dust)
        .padding(.horizontal, Hy.s4)
        .frame(height: 28)
        .background(Hy.skyRaised)
    }

    private func kbd(_ s: String) -> some View {
        Text(s).font(Hy.mono(10.5)).foregroundStyle(Hy.dust)
            .padding(.horizontal, 4).frame(minWidth: 14, minHeight: 16)
            .overlay(RoundedRectangle(cornerRadius: Hy.r1).strokeBorder(Hy.neatlineStrong, lineWidth: 1))
    }

    // The design's 1440 x 818 main area gives the proportions: top panel 72% x 50%,
    // edges 10% high, session panels 23.6% x 34%, 80 px between panels.
    private func main(_ size: CGSize) -> some View {
        let n = shown.count
        let topW = size.width * 0.722, topH = size.height * 0.5, edgeH = size.height * 0.1
        let panelW = max(size.width * 0.236, 260), panelH = size.height * 0.34
        let pitch = panelW + 80 * size.width / 1440
        let contentW = max(size.width, CGFloat(n) * pitch)
        let topLeft = (contentW - topW) / 2
        return ZStack {
            ScrollView(.horizontal) {
                VStack(spacing: 0) {
                    Spacer().frame(height: 20)
                    werkbankPanel.frame(width: topW, height: topH)
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(shown.enumerated()), id: \.element.sessionUrl) { i, s in
                            let x0 = topLeft + topW * CGFloat(i + 1) / CGFloat(n + 1)
                            let x1 = contentW / 2 + (CGFloat(i) - CGFloat(n - 1) / 2) * pitch
                            let state = s.panelState
                            Path { p in
                                p.move(to: CGPoint(x: x0, y: 0))
                                p.addCurve(to: CGPoint(x: x1, y: edgeH),
                                           control1: CGPoint(x: x0, y: edgeH / 2),
                                           control2: CGPoint(x: x1, y: edgeH / 2))
                            }
                            .stroke(state.edgeColor, style: StrokeStyle(lineWidth: state.edgeWidth,
                                                                        dash: state == .quiet ? [4, 4] : []))
                            EdgeLabel(session: s, open: { openProposal(s) }).position(x: (x0 + x1) / 2, y: edgeH / 2)
                        }
                    }
                    .frame(width: contentW, height: edgeH)
                    HStack(spacing: pitch - panelW) {
                        ForEach(shown, id: \.sessionUrl) { s in
                            SessionPanel(session: s, showsWeb: focused != s.sessionUrl,
                                         bringForward: { focused = s.sessionUrl },
                                         openProposal: { openProposal(s) }, close: { close(s) })
                                .frame(width: panelW, height: panelH)
                        }
                    }
                    .frame(width: contentW)
                    Spacer(minLength: 0)
                }
                .frame(width: contentW, height: size.height)
            }
            if let s = shown.first(where: { $0.sessionUrl == focused }) {
                Color.black.opacity(0.5).onTapGesture { focused = nil }
                SessionPanel(session: s, openProposal: { openProposal(s) }, close: { close(s) })
                    .frame(width: size.width * 0.8, height: size.height * 0.9)
            }
        }
    }

    /// Loads the session's proposal in the werkbank view and puts a brought-forward session back.
    private func openProposal(_ s: FeedSession) {
        focused = nil
        werkbankView.load(URLRequest(url: proposalURL(project: projectID, proposal: s.proposalId)))
    }

    private func close(_ s: FeedSession) {
        hidden.hide(s)
        if focused == s.sessionUrl { focused = nil }
    }

    private var werkbankPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: Hy.s3) {
                Text(address).font(Hy.mono(12)).foregroundStyle(Hy.dust).lineLimit(1)
                Spacer()
                HStack(spacing: 0) {
                    Button("Reload") { werkbankView.reload() }
                    Button("Open in browser") { NSWorkspace.shared.open(shownURL ?? pageURL) }
                }
                .buttonStyle(HyButton(kind: .quiet, small: true))
            }
            .padding(EdgeInsets(top: 0, leading: Hy.s4, bottom: 0, trailing: 4))
            .frame(height: 36)
            .background(Hy.skyRaised)
            Neatline()
            WebHost(key: webKey, url: pageURL)
        }
        .background(Hy.sky)
        .overlay(Rectangle().strokeBorder(Hy.neatlineStrong, lineWidth: 1))
        .clipped()
        .onReceive(werkbankView.publisher(for: \.url)) { shownURL = $0 }
    }

    /// The address line: the werkbank view's current URL without the scheme.
    private var address: String {
        let u = shownURL ?? pageURL
        return (u.host ?? "") + u.path + (u.query.map { "?\($0)" } ?? "")
    }
}
