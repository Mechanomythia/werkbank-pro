import AppKit
import SwiftUI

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
        // Until signed in, ask again every 3 s: the sign-in page shares the cookies.
        .task(id: client.state) {
            while client.state != .signedIn && !Task.isCancelled {
                _ = try? await client.needsYou()
                if client.state != .signedIn { try? await Task.sleep(for: .seconds(3)) }
            }
        }
    }
}
