import AppKit
import MenuBoardCore
import ServiceManagement
import SwiftUI

@main
struct MenuBoardApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var store = DocumentStore(store: Store(url: dataURL))

    /// `-dataFile <path>` on launch points the app at another data file (for trying it out).
    static let dataOverride = UserDefaults.standard.string(forKey: "dataFile")
    static let dataURL = dataOverride.map { URL(filePath: $0) } ?? Store.defaultURL

    init() {
        // Launch at login is on by default; skipped for trial runs on another data file.
        if Self.dataOverride == nil, !UserDefaults.standard.bool(forKey: "didSetUpLoginItem") {
            try? SMAppService.mainApp.register()
            UserDefaults.standard.set(true, forKey: "didSetUpLoginItem")
        }
    }

    var body: some Scene {
        Window("MenuBoard", id: "main") {
            ContentView()
                .environment(store)
                .frame(minWidth: 700, minHeight: 450)
        }
        MenuBarExtra("MenuBoard", systemImage: "rectangle.3.group") {
            ContentView()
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
