import SwiftUI
import WerkbankProCore

/// Placeholder: the project titles. T3 replaces it.
struct SpaceView: View {
    let open: (String) -> Void
    @Environment(WerkbankClient.self) private var client
    @State private var projects: [FeedProject] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Hy.s3) {
                ForEach(projects) { p in
                    Button(p.title) { open(p.id) }
                        .buttonStyle(.plain)
                        .font(Hy.ui(15, 500))
                        .foregroundStyle(Hy.starlight)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Hy.s5)
        }
        .task { projects = (try? await client.needsYou().projects) ?? [] }
    }
}
