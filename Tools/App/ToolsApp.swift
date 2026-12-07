import AppKit
import ToolsCore
import ServiceManagement
import SwiftUI

@main
struct ToolsApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var store: DocumentStore
    @State private var updater: Updater

    /// `-dataFile <path>` on launch points the app at another data file (for trying it out).
    static let dataOverride = UserDefaults.standard.string(forKey: "dataFile")

    init() {
        // Only the default data file adopts MenuBoard's old one; an override is used as is.
        let store = DocumentStore(store: Self.dataOverride.map { Store(url: URL(filePath: $0)) } ?? Store())
        // Launch at login is on by default; skipped for trial runs on another data file.
        if Self.dataOverride == nil, !UserDefaults.standard.bool(forKey: "didSetUpLoginItem") {
            do {
                try SMAppService.mainApp.register()
            } catch {
                store.error = "Could not turn on launch at login: \(error.localizedDescription)"
            }
            UserDefaults.standard.set(true, forKey: "didSetUpLoginItem")
        }
        _store = State(initialValue: store)
        let updater = Updater()
        updater.startChecking()
        _updater = State(initialValue: updater)
    }

    var body: some Scene {
        Window("tools", id: "main") {
            ContentView()
                .environment(store)
                .frame(minWidth: 760, minHeight: 480)
        }
        .windowStyle(.hiddenTitleBar)
        MenuBarExtra("tools", systemImage: "rectangle.3.group") {
            ContentView(popover: true)
                .environment(store)
                .frame(width: 700, height: 500)
        }
        .menuBarExtraStyle(.window)
        Settings {
            AboutView().environment(updater)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Closing the window keeps the app running in the menu bar.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
