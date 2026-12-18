import AppKit
import SwiftUI
import WerkbankProCore

/// All apps: one bubble each, sized and placed by what waits on the owner.
struct SpaceView: View {
    let open: (String) -> Void
    @Environment(WerkbankClient.self) private var client
    @State private var projects: [FeedProject] = []
    @State private var agents: [String: Int] = [:]
    @State private var fetched: [String: Date] = [:]
    @State private var order = SpaceOrder.needsYou
    @State private var find = ""
    @FocusState private var finding: Bool

    private var apps: [SpaceApp] { projects.map { SpaceApp($0, agents: agents[$0.id] ?? 0) } }
    private var ranked: [SpaceApp] { spaceRank(apps, by: order) }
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
            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(60))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refresh() }
        }
    }

    private func openFirst() {
        if let a = matches.first { open(a.id) }
    }

    private func refresh() async {
        guard let feed = try? await client.needsYou() else { return }
        var counts = agents
        for p in feed.projects {
            guard p.activeAgents > 0 else { counts[p.id] = 0; continue }
            // Sessions are read at most once a minute per project.
            if let t = fetched[p.id], Date().timeIntervalSince(t) < 60 { continue }
            fetched[p.id] = Date()
            if let s = try? await client.sessions(project: p.id) {
                counts[p.id] = s.filter { $0.panelState == .working }.count
            }
        }
        agents = counts
        projects = feed.projects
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
            let d = spaceDiameters(count: ranks.count)
            let c = spaceLayout(diameters: d)
            let s = spaceScale(diameters: d, centers: c, fieldWidth: geo.size.width, fieldHeight: geo.size.height)
            let shown = Set(matches.map(\.id))
            ZStack {
                ForEach(Array(ranks.enumerated()), id: \.element.id) { i, a in
                    Bubble(app: a, d: d[i] * s) { open(a.id) }
                        .opacity(shown.contains(a.id) ? 1 : 0.2)
                        .position(x: geo.size.width / 2 + c[i].x * s, y: geo.size.height / 2 + c[i].y * s)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: order)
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
            Text("Bigger and closer to the middle: more waits on you")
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
