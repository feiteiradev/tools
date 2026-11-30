import AppKit
import MenuBoardCore
import ServiceManagement
import SwiftUI

@main
struct MenuBoardApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var store: DocumentStore

    /// `-dataFile <path>` on launch points the app at another data file (for trying it out).
    static let dataOverride = UserDefaults.standard.string(forKey: "dataFile")
    static let dataURL = dataOverride.map { URL(filePath: $0) } ?? Store.defaultURL

    init() {
        let store = DocumentStore(store: Store(url: Self.dataURL))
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
    }

    var body: some Scene {
        Window("MenuBoard", id: "main") {
            ContentView()
                .environment(store)
                .frame(minWidth: 760, minHeight: 480)
        }
        .windowStyle(.hiddenTitleBar)
        MenuBarExtra("MenuBoard", systemImage: "rectangle.3.group") {
            ContentView(popover: true)
                .environment(store)
                .frame(width: 700, height: 500)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Closing the window keeps the app running in the menu bar.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
