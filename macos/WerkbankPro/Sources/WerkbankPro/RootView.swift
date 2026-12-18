import AppKit
import SwiftUI
import WebKit

enum Screen: Equatable {
    case space
    case project(String)
}

struct RootView: View {
    @Environment(WerkbankClient.self) private var client
    @State private var screen = Screen.space

    var body: some View {
        Group {
            switch client.state {
            case .unknown:
                ProgressView()
            case .signedOut:
                // Werkbank sends a signed-out visitor to its sign-in page.
                VStack(spacing: 0) {
                    HStack {
                        Spacer()
                        Button("Open in browser") { NSWorkspace.shared.open(WerkbankClient.home) }
                    }
                    .padding(Hy.s2)
                    WebHost(key: "signin", url: WerkbankClient.home)
                }
            case .signedIn:
                switch screen {
                case .space: SpaceView(open: { screen = .project($0) })
                case .project(let id): ProjectView(projectID: id, back: { screen = .space })
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Hy.sky)
        // Signed out: ask again only once the sign-in page is back on werkbank (sign-in done).
        // Asking earlier would load werkbank in the hidden view, start a second sign-in and
        // make hyad refuse the one in progress ("started in another tab").
        .task(id: client.state) {
            if client.state == .unknown { _ = try? await client.needsYou() }
            if client.state == .signedOut, let v = WebPool.shared.existing("signin"), v.url?.host == WerkbankClient.home.host {
                v.load(URLRequest(url: WerkbankClient.home)) // signed out again later: start a fresh sign-in
            }
            while client.state == .signedOut && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                if WebPool.shared.existing("signin")?.url?.host == WerkbankClient.home.host {
                    _ = try? await client.needsYou()
                }
            }
        }
    }
}
