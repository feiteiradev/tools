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
            QuickPanel()
                .environment(store)
                .environment(updater)
        }
        .menuBarExtraStyle(.window)
        Settings {
            SettingsView().environment(updater)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Closing the window keeps the app running in the menu bar.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// A login launch keeps the Window closed. The launch Apple event carries `keyAELaunchedAsLogInItem`
    /// when the system starts the app as a login item; it is only current here, while that event is handled.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        guard event?.eventID == kAEOpenApplication,
              event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        else { return }
        // Async: SwiftUI creates the Window after this returns. Only the Window can become main, not the Quick Panel.
        DispatchQueue.main.async {
            NSApp.windows.filter(\.canBecomeMain).forEach { $0.close() }
        }
    }
}
