import AppKit
import SwiftUI
import WebKit
import WerkbankProCore

enum Screen: Equatable {
    case space
    case project(String, focus: String?) // focus: a session to bring forward
}

struct RootView: View {
    @Environment(WerkbankClient.self) private var client
    @Environment(SpaceCache.self) private var cache
    @State private var screen = Screen.space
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
                switch screen {
                case .space: SpaceView(open: { screen = .project($0, focus: $1) })
                case .project(let id, let focus): ProjectView(projectID: id, focus: focus, back: { screen = .space })
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Hy.sky)
        .task { if client.state == .unknown && cache.projects.isEmpty { _ = try? await client.needsYou() } }
        .onChange(of: client.state) { _, state in
            if state == .signedOut { cache.clear(); screen = .space }
        }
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
