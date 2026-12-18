import SwiftUI

@main
struct WerkbankProApp: App {
    @State private var client = WerkbankClient()
    @StateObject private var updater = Updater()

    init() {
        Hy.registerFonts()
    }

    var body: some Scene {
        Window("werkbank pro", id: "main") {
            RootView()
                .environment(client)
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
