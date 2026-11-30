import ServiceManagement
import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case board = "Board", docs = "Docs", sessions = "Sessions"
    var id: Self { self }
    var icon: String {
        switch self {
        case .board: "rectangle.3.group"
        case .docs: "doc.text"
        case .sessions: "terminal"
        }
    }
}

/// Sidebar plus the selected section; the window and the popover both show this.
struct ContentView: View {
    @Environment(DocumentStore.self) private var store
    @State private var section: SidebarSection? = .board

    var body: some View {
        NavigationSplitView {
            List(SidebarSection.allCases, selection: $section) { section in
                Label(section.rawValue, systemImage: section.icon)
            }
            .safeAreaInset(edge: .bottom) { LaunchAtLoginToggle().padding() }
            .navigationSplitViewColumnWidth(160)
        } detail: {
            switch section ?? .board {
            case .board: BoardView()
            case .docs: DocsView()
            case .sessions: SessionsView()
            }
        }
        .alert("MenuBoard", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
        } message: {
            Text(store.error ?? "")
        }
    }
}

struct LaunchAtLoginToggle: View {
    @State private var enabled = SMAppService.mainApp.status == .enabled

    var body: some View {
        Toggle("Launch at login", isOn: $enabled)
            .toggleStyle(.checkbox)
            .font(.caption)
            .onChange(of: enabled) { _, on in
                try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                enabled = SMAppService.mainApp.status == .enabled
            }
    }
}
