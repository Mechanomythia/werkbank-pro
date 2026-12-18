import SwiftUI

/// Placeholder: the project's werkbank page. T4 replaces it.
struct ProjectView: View {
    let projectID: String
    let back: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                // Esc does the same.
                Button("All apps", action: back)
                    .keyboardShortcut(.cancelAction)
                Spacer()
            }
            .padding(Hy.s2)
            WebHost(key: "project/\(projectID)", url: URL(string: "https://werkbank.hyad.app/p/\(projectID)")!)
        }
    }
}
