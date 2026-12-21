import AppKit
import Observation
import SwiftUI
import WerkbankProCore

struct ChatPick: Equatable {
    var project: String
    var thread: Int
}

/// The Chat tab's state, kept by RootView so it survives a switch to Apps and back.
@Observable
final class ChatState {
    var threads: [String: [FeedThread]] = [:]
    var selection: ChatPick?
    var collapsed: Set<String> = []
    /// werkbank answered 404: an older version without the thread feed.
    var needsUpdate = false
    var seen = ChatSeen()

    func thread(_ p: ChatPick) -> FeedThread? { threads[p.project]?.first { $0.id == p.thread } }

    func unread(_ project: String) -> Int {
        (threads[project] ?? []).filter { seen.isUnread(project: project, $0) }.count
    }

    var unreadTotal: Int { threads.keys.reduce(0) { $0 + unread($1) } }

    /// Opening a thread marks it seen; so does a new message in the thread that is open.
    func markSelectedSeen() {
        if let s = selection, let t = thread(s) { seen.markSeen(project: s.project, t) }
    }

    func select(_ p: ChatPick) {
        selection = p
        markSelectedSeen()
    }
}

/// Every project's threads in a sidebar, the selected thread as werkbank's page on the right.
struct ChatView: View {
    let state: ChatState
    /// Opens a proposal page of a project in the Apps tab.
    let openProposal: (String, Int) -> Void
    @Environment(WerkbankClient.self) private var client
    @Environment(SpaceCache.self) private var cache
    @State private var find = ""
    @FocusState private var finding: Bool

    private var query: String { find.trimmingCharacters(in: .whitespaces) }

    /// General first, then the proposal threads, newest activity first.
    private func listed(_ p: FeedProject) -> [FeedThread] {
        let all = state.threads[p.id] ?? []
        let rows = all.filter { $0.id == 0 } + all.filter { $0.id != 0 }.sorted { $0.updatedAt > $1.updatedAt }
        guard !query.isEmpty, !p.title.localizedCaseInsensitiveContains(query) else { return rows }
        return rows.filter { $0.title.localizedCaseInsensitiveContains(query) || "#\($0.proposalId ?? $0.id)".contains(query) }
    }

    private func chatURL(_ p: ChatPick, bare: Bool) -> URL {
        URL(string: "https://werkbank.hyad.app/p/\(p.project)/chat?t=\(p.thread)" + (bare ? "&bare=1" : ""))!
    }

    var body: some View {
        Group {
            if state.needsUpdate && state.threads.isEmpty {
                Text("Update werkbank").font(Hy.ui(15)).foregroundStyle(Hy.dust)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 0) {
                    sidebar.frame(width: 260)
                    Rectangle().fill(Hy.neatline).frame(width: 1)
                    detail
                }
            }
        }
        .background(Hy.sky)
        .foregroundStyle(Hy.starlight)
        .font(Hy.ui(13))
        .background { Button("") { finding = true }.keyboardShortcut("k", modifiers: .command).hidden() }
        // Every 30 s while this tab is shown; it restarts when the list of projects changes.
        .task(id: cache.projects.map(\.id)) {
            while !Task.isCancelled {
                for p in cache.projects { await poll(p.id) }
                try? await Task.sleep(for: .seconds(30))
            }
        }
        .onChange(of: state.selection) { _, pick in
            // Another thread of the same project loads its ?t=; a project's own view keeps its page.
            guard let pick, let v = WebPool.shared.existing("chat/\(pick.project)") else { return }
            let url = chatURL(pick, bare: true)
            if v.url != url { v.load(URLRequest(url: url)) }
        }
    }

    private func poll(_ id: String) async {
        do {
            state.threads[id] = try await client.chatThreads(project: id)
            state.needsUpdate = false
            state.markSelectedSeen()
        } catch ClientError.http(404) {
            state.needsUpdate = true
        } catch {}
    }

    // MARK: sidebar

    private var sidebar: some View {
        let sections = cache.projects.filter { !listed($0).isEmpty }
        return VStack(spacing: 0) {
            HStack(spacing: Hy.s2) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Hy.faint)
                TextField("", text: $find, prompt: Text("Jump to a thread").foregroundStyle(Hy.faint))
                    .textFieldStyle(.plain)
                    .focused($finding)
                    .onSubmit {
                        if let p = sections.first, let t = listed(p).first { state.select(ChatPick(project: p.id, thread: t.id)) }
                    }
                    .onExitCommand { find = ""; finding = false }
                Text("⌘K").font(Hy.mono(10.5)).foregroundStyle(Hy.faint)
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .overlay(RoundedRectangle(cornerRadius: Hy.r1).strokeBorder(Hy.neatline, lineWidth: 1))
            .padding(EdgeInsets(top: Hy.s3, leading: Hy.s3, bottom: Hy.s2, trailing: Hy.s3))
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(sections) { p in section(p) }
                }
                .padding(.vertical, Hy.s1)
            }
            HStack(spacing: Hy.s4) {
                Text("⌘1 apps")
                Text("⌘2 chat")
                Spacer()
            }
            .font(Hy.ui(12)).foregroundStyle(Hy.dust)
            .padding(.horizontal, Hy.s3)
            .frame(height: 28)
            .overlay(alignment: .top) { Neatline() }
        }
        .background(Hy.skyRaised)
    }

    @ViewBuilder
    private func section(_ p: FeedProject) -> some View {
        let open = !state.collapsed.contains(p.id) || !query.isEmpty
        let unread = state.unread(p.id)
        Button {
            if state.collapsed.contains(p.id) { state.collapsed.remove(p.id) } else { state.collapsed.insert(p.id) }
        } label: {
            HStack(spacing: Hy.s2) {
                Image(systemName: open ? "chevron.down" : "chevron.right")
                    .font(.system(size: 9, weight: .semibold)).foregroundStyle(Hy.dust).frame(width: 10)
                if let c = parseHexColor(p.color) { ColorDot(hex: c) }
                Text(p.title).font(Hy.ui(13, 600)).lineLimit(1)
                Spacer()
                if unread > 0 {
                    if open {
                        Circle().fill(Hy.starlight).frame(width: 6, height: 6)
                    } else {
                        Text("\(unread)").font(Hy.mono(11)).foregroundStyle(Hy.starlight)
                    }
                }
            }
            .padding(.horizontal, Hy.s3)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, Hy.s2)
        if open {
            ForEach(listed(p)) { t in row(p, t) }
        }
    }

    private func row(_ p: FeedProject, _ t: FeedThread) -> some View {
        let pick = ChatPick(project: p.id, thread: t.id)
        let selected = state.selection == pick
        let unread = state.seen.isUnread(project: p.id, t)
        return Button { state.select(pick) } label: {
            HStack(spacing: Hy.s2) {
                if let n = t.proposalId {
                    Text("#\(n)").font(Hy.mono(12))
                    Text(t.title).lineLimit(1)
                } else {
                    Text("# \(t.title)").lineLimit(1)
                }
                Spacer()
                if unread { Circle().fill(Hy.starlight).frame(width: 6, height: 6) }
            }
            .font(Hy.ui(13, unread ? 600 : 400))
            .foregroundStyle(selected || unread ? Hy.starlight : Hy.dust)
            .padding(EdgeInsets(top: 0, leading: 40, bottom: 0, trailing: Hy.s3))
            .frame(height: 30)
            .background(selected ? Hy.skyHigh : .clear)
            .overlay(alignment: .leading) { if selected { Rectangle().fill(Hy.starlight).frame(width: 2) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: thread

    @ViewBuilder
    private var detail: some View {
        if let pick = state.selection, let p = cache.projects.first(where: { $0.id == pick.project }),
           let t = state.thread(pick) {
            VStack(spacing: 0) {
                header(p, t, pick)
                Neatline()
                WebHost(key: "chat/\(p.id)", url: chatURL(pick, bare: true), makeDelegate: {
                    ChatLinkDelegate(project: p.id, openProposal: { openProposal(p.id, $0) })
                })
                .id(p.id) // one pooled view per project
            }
        } else {
            Text("Choose a thread").foregroundStyle(Hy.dust).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func header(_ p: FeedProject, _ t: FeedThread, _ pick: ChatPick) -> some View {
        HStack(spacing: Hy.s3) {
            if let c = parseHexColor(p.color) { ColorDot(hex: c) }
            Text(t.proposalId.map { "#\($0) \(t.title)" } ?? "\(p.title) / # \(t.title)")
                .font(Hy.mono(14, 500)).lineLimit(1)
            Spacer()
            HStack(spacing: 0) {
                if let n = t.proposalId {
                    Button("Open proposal #\(n)") { openProposal(p.id, n) }
                }
                Button("Reload") { WebPool.shared.existing("chat/\(p.id)")?.reload() }
                Button("Open in browser") { NSWorkspace.shared.open(chatURL(pick, bare: false)) }
            }
            .buttonStyle(HyButton(kind: .quiet, small: true))
        }
        .padding(EdgeInsets(top: 0, leading: Hy.s4, bottom: 0, trailing: 4))
        .frame(height: 48)
        .background(Hy.skyRaised)
    }
}
