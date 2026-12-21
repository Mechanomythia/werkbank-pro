import SwiftUI
import WerkbankProCore

@main
struct WerkbankProApp: App {
    @State private var client = WerkbankClient()
    @State private var cache = SpaceCache()
    @StateObject private var updater = Updater()

    init() {
        Hy.registerFonts()
    }

    var body: some Scene {
        Window("werkbank pro", id: "main") {
            RootView()
                .environment(client)
                .environment(cache)
                .frame(minWidth: 960, minHeight: 600)
        }
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for updates…") { updater.checkNow() }
                    .disabled(!updater.canCheck)
            }
        }
    }
}
