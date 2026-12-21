import AppKit
import SwiftUI
import WerkbankProCore

/// All apps: one bubble each, sized and placed by what waits on the owner.
struct SpaceView: View {
    /// Opens an app; the second value is a session to bring forward there.
    let open: (String, String?) -> Void
    @Environment(WerkbankClient.self) private var client
    /// Projects, sessions and the fade clock live here, so a return to this screen draws at once.
    @Environment(SpaceCache.self) private var cache
    @State private var hidden = HiddenSessions()
    @State private var hovered: String?
    @State private var order = SpaceOrder.needsYou
    @State private var find = ""
    @FocusState private var finding: Bool

    private var projects: [FeedProject] { cache.projects }
    private var sessions: [String: [FeedSession]] { cache.sessions }
    private var clock: Date { cache.clock }
    private var apps: [SpaceApp] { projects.map { SpaceApp($0, agents: working($0)) } }

    private func working(_ p: FeedProject) -> Int {
        guard p.activeAgents > 0 else { return 0 }
        return (sessions[p.id] ?? []).filter { $0.panelState == .working }.count
    }
    private var now: Int64 { Int64(clock.timeIntervalSince1970 * 1000) }
    private var ranked: [SpaceApp] { spaceRank(apps, by: order, now: now) }
    private var matches: [SpaceApp] {
        let q = find.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? ranked : ranked.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            field
            footer
        }
        .background(Hy.sky)
        .foregroundStyle(Hy.starlight)
        .font(Hy.ui(13))
        .background {
            // ⌘K to the finder, Return to the first match (rank 0 when nothing is typed).
            Button("") { finding = true }.keyboardShortcut("k", modifiers: .command).hidden()
            Button("") { openFirst() }.keyboardShortcut(.return, modifiers: []).hidden()
        }
        .task {
            // Back within 10 s of the last refresh: the cached bubbles stand, the loop takes over.
            if !cache.isFresh() { await refresh() }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if Task.isCancelled { break }
                await refresh()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refresh() }
        }
    }

    private func openFirst() {
        if let a = matches.first { open(a.id, nil) }
    }

    /// Bubbles first, as soon as the feed answers; then the sessions of apps with agents, then the file.
    private func refresh() async {
        guard let feed = try? await client.needsYou() else { return }
        cache.setProjects(feed.projects)
        for p in feed.projects where p.activeAgents > 0 { await loadSessions(p.id) }
        cache.save()
    }

    /// Sessions are read at most once a minute per project: on refresh for apps with agents, on hover for the rest.
    private func loadSessions(_ id: String) async {
        guard cache.shouldFetchSessions(id) else { return }
        if let s = try? await client.sessions(project: id) { cache.setSessions(s, for: id) }
    }

    private var header: some View {
        let all = apps
        return HStack(spacing: Hy.s4) {
            HStack(spacing: Hy.s2) {
                Logo().frame(width: 28, height: 28)
                Text("werkbank pro").font(Hy.ui(14, 600))
            }
            Rectangle().fill(Hy.neatline).frame(width: 1, height: 20)
            Text("\(all.count) apps").font(Hy.mono(12)).foregroundStyle(Hy.faint)
            Spacer()
            HStack(spacing: Hy.s2) {
                SpaceMark(state: .now)
                Text("\(all.reduce(0) { $0 + $1.agents }) agents working")
            }.foregroundStyle(Hy.dust)
            HStack(spacing: Hy.s2) {
                SpaceMark(state: .you)
                Text("\(all.reduce(0) { $0 + $1.needs }) need you").font(Hy.ui(13, 600))
            }
            TextField("", text: $find, prompt: Text("find an app  ⌘K").foregroundStyle(Hy.faint))
                .textFieldStyle(.plain)
                .font(Hy.mono(13))
                .focused($finding)
                .onSubmit { openFirst() }
                .onExitCommand { find = ""; finding = false }
                .padding(.horizontal, Hy.s3)
                .frame(width: 220, height: 28)
                .background(Hy.sky)
                .overlay(RoundedRectangle(cornerRadius: Hy.r1).strokeBorder(Hy.neatlineStrong, lineWidth: 1))
        }
        .padding(.horizontal, Hy.s4)
        .frame(height: 52)
        .background(Hy.skyRaised)
        .overlay(alignment: .bottom) { Neatline() }
    }

    private var field: some View {
        GeometryReader { geo in
            let ranks = ranked
            let d = zip(spaceDiameters(count: ranks.count), ranks).map { $0 * spaceFadeScale($1.fade(now: now)) }
            let c = spaceLayout(diameters: d)
            let s = spaceScale(diameters: d, centers: c, fieldWidth: geo.size.width, fieldHeight: geo.size.height)
            let shown = Set(matches.map(\.id))
            let centers: [(x: Double, y: Double)] = c.map { (x: Double(geo.size.width) / 2 + $0.x * s, y: Double(geo.size.height) / 2 + $0.y * s) }
            let sizes: [Double] = d.map { $0 * s }
            let over = ranks.firstIndex { $0.id == hovered }
            ZStack {
                ForEach(Array(ranks.enumerated()), id: \.element.id) { i, a in
                    Bubble(app: a, d: sizes[i], now: now) { open(a.id, nil) }
                        .opacity(shown.contains(a.id) ? 1 : 0.2)
                        .position(x: centers[i].x, y: centers[i].y)
                        .zIndex(i == over ? 1 : 0)
                }
                if let i = over {
                    let id = ranks[i].id
                    SessionDots(sessions: hidden.visible(sessions[id] ?? []), diameter: sizes[i]) { open(id, $0) }
                        .id(id)
                        .position(x: centers[i].x, y: centers[i].y)
                        .zIndex(2)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let p):
                    let id = spaceHover(at: (x: Double(p.x), y: Double(p.y)), centers: centers, diameters: sizes, current: over).map { ranks[$0].id }
                    if id != hovered { hovered = id }
                case .ended:
                    hovered = nil
                }
            }
            .onChange(of: hovered) { _, id in
                if let id { Task { await loadSessions(id) } }
            }
            .animation(.easeInOut(duration: 0.3), value: order)
            .animation(.easeInOut(duration: 0.3), value: clock)
            .overlay(alignment: .bottomTrailing) { orderControl.padding(Hy.s4) }
        }
    }

    private var orderControl: some View {
        HStack(spacing: Hy.s3) {
            HyLabel("Order by")
            HStack(spacing: 0) {
                ForEach(SpaceOrder.allCases) { o in
                    Button { order = o } label: {
                        Text(o.rawValue)
                            .font(Hy.ui(13, 600))
                            .foregroundStyle(order == o ? Hy.starlight : Hy.dust)
                            .padding(.horizontal, Hy.s3)
                            .frame(height: 28)
                            .background(order == o ? Hy.skyHigh : .clear)
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Hy.skyRaised)
            .overlay(RoundedRectangle(cornerRadius: Hy.r1).strokeBorder(Hy.neatlineStrong, lineWidth: 1))
        }
    }

    private var footer: some View {
        HStack(spacing: 20) {
            HStack(spacing: Hy.s2) { SpaceMark(state: .you); Text("needs you") }
            HStack(spacing: Hy.s2) { SpaceMark(state: .now); Text("agents working") }
            HStack(spacing: Hy.s2) { SpaceMark(state: .off); Text("quiet") }
            Spacer()
            Text("Bigger and closer to the middle: more waits on you. Fainter and further out: quiet for days")
        }
        .font(Hy.ui(12))
        .foregroundStyle(Hy.dust)
        .padding(.horizontal, Hy.s4)
        .frame(height: 28)
        .background(Hy.skyRaised)
        .overlay(alignment: .top) { Neatline() }
    }
}

/// The five-dot logo of the design (64 x 64 view box).
private struct Logo: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 64
            func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            var line = Path()
            line.addLines([pt(30.4, 16), pt(42.6, 30.7), pt(49.4, 47.9), pt(30.3, 45.8)])
            ctx.stroke(line, with: .color(Hy.neatlineStrong), lineWidth: 1 * k)
            for (x, y, r) in [(49.4, 47.9, 3.6), (42.6, 30.7, 3.3), (30.4, 16.0, 3.9), (30.3, 45.8, 4.2), (14.7, 40.0, 5.4)] {
                let c = pt(x, y), rr = r * k
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: 2 * rr, height: 2 * rr)), with: .color(Hy.starlight))
            }
        }
    }
}
