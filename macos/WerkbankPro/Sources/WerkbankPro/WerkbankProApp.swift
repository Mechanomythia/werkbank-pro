import SwiftUI

@main
struct WerkbankProApp: App {
    @StateObject private var updater = Updater()

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    var body: some Scene {
        Window("werkbank pro", id: "main") {
            Text("werkbank pro \(version)")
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
