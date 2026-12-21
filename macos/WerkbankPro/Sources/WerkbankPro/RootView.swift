import AppKit
import SwiftUI
import WebKit
import WerkbankProCore

enum Screen: Equatable {
    case space
    case project(String, focus: String?) // focus: a session to bring forward
}

enum AppTab { case apps, chat }

struct RootView: View {
    @Environment(WerkbankClient.self) private var client
    @Environment(SpaceCache.self) private var cache
    @State private var screen = Screen.space
    @State private var tab = AppTab.apps
    @State private var chat = ChatState()
    @State private var signingIn = false
    @State private var signInError: String?
    @State private var signIn = HyadSignIn()

    var body: some View {
        Group {
            switch client.state {
            case .unknown where cache.projects.isEmpty:
                ProgressView()
            case .signedOut:
                // One button: hyad's sign-in runs in the system browser sheet, never in a page here.
                VStack(spacing: Hy.s5) {
                    Text("werkbank pro").font(Hy.display(36, 300)).foregroundStyle(Hy.starlight)
                    Button(action: runSignIn) {
                        Text(signingIn ? "Signing in…" : "Sign in")
                            .font(Hy.ui(17, 600))
                            .frame(minWidth: 240, minHeight: 48)
                    }
                    .buttonStyle(HyButton(kind: .primary))
                    .keyboardShortcut(.defaultAction)
                    .disabled(signingIn)
                    if let e = signInError {
                        Text(e).font(Hy.ui(13)).foregroundStyle(Hy.classM)
                    }
                }
            case .unknown, .signedIn:
                // Unknown with a saved cache: the last bubbles show while the first refresh confirms the sign-in.
                VStack(spacing: 0) {
                    tabBar
                    Neatline()
                    switch tab {
                    case .apps:
                        switch screen {
                        case .space: SpaceView(open: { screen = .project($0, focus: $1) })
                        case .project(let id, let focus): ProjectView(projectID: id, focus: focus, back: { screen = .space })
                        }
                    case .chat:
                        ChatView(state: chat, openProposal: openProposal)
                    }
                }
                .background {
                    Button("") { tab = .apps }.keyboardShortcut("1", modifiers: .command).hidden()
                    Button("") { tab = .chat }.keyboardShortcut("2", modifiers: .command).hidden()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Hy.sky)
        .task { if client.state == .unknown && cache.projects.isEmpty { _ = try? await client.needsYou() } }
        .onChange(of: client.state) { _, state in
            if state == .signedOut { cache.clear(); screen = .space; tab = .apps; chat = ChatState() }
        }
    }

    /// Apps | Chat, with the unread count while chatting.
    private var tabBar: some View {
        HStack(spacing: Hy.s4) {
            HStack(spacing: 0) {
                ForEach([(AppTab.apps, "Apps"), (AppTab.chat, "Chat")], id: \.1) { t, name in
                    Button { tab = t } label: {
                        Text(name)
                            .font(Hy.ui(13, tab == t ? 600 : 500))
                            .foregroundStyle(tab == t ? Hy.onStarlight : Hy.dust)
                            .padding(.horizontal, 14)
                            .frame(height: 24)
                            .background(tab == t ? Hy.starlight : .clear)
                    }
                    .buttonStyle(.plain)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: Hy.r1).strokeBorder(Hy.neatlineStrong, lineWidth: 1))
            Spacer()
            if tab == .chat, chat.unreadTotal > 0 {
                Text("\(chat.unreadTotal) threads unread").font(Hy.ui(13)).foregroundStyle(Hy.dust)
            }
        }
        .padding(.horizontal, Hy.s4)
        .frame(height: 36)
        .background(Hy.skyRaised)
    }

    /// A proposal page of a project, in the Apps tab: that project's werkbank view loads it.
    private func openProposal(_ project: String, _ n: Int) {
        let url = proposalURL(project: project, proposal: n)
        let key = "project/\(project)"
        if let v = WebPool.shared.existing(key) {
            v.load(URLRequest(url: url))
        } else {
            _ = WebPool.shared.view(key, url: url)
        }
        screen = .project(project, focus: nil)
        tab = .apps
    }

    /// System sheet, then hyad's handoff link in the client's hidden webview; its cookie is the session.
    private func runSignIn() {
        signingIn = true
        signInError = nil
        Task {
            defer { signingIn = false }
            do {
                try await client.signIn(handoff: try await signIn.handoffURL())
            } catch {
                signInError = HyadSignIn.message(error)
            }
        }
    }
}
