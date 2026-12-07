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

/// The Window: the selected section, picked from tabs in a top bar (⌘1/2/3).
/// The tab is kept in user defaults so the Window reopens on it, and the Quick Panel can switch it.
struct ContentView: View {
    @Environment(DocumentStore.self) private var store
    @AppStorage("section") private var section: SidebarSection = .board

    var body: some View {
        VStack(spacing: 0) {
            // The bar sits in the hidden title bar row: the name right of the traffic lights, tabs centered, the toggle on the right.
            ZStack {
                HStack {
                    Text("tools").font(.system(size: 15, weight: .bold))
                    Spacer()
                    LaunchAtLoginToggle()
                }
                HStack(spacing: 2) {
                    ForEach(Array(SidebarSection.allCases.enumerated()), id: \.element) { index, item in
                        SectionTab(section: item, shortcut: index + 1, selected: section == item) { section = item }
                            .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                    }
                }
                .padding(4)
                .glassEffect(in: .capsule)
            }
            .padding(.leading, 86)
            .padding(.trailing, 18)
            .frame(height: 64)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(.container, edges: .top)
        // Translucent window: the desktop shows through behind the glass.
        .containerBackground(.thinMaterial, for: .window)
        .foregroundStyle(Theme.text)
        .buttonBorderShape(.capsule)
        .alert("tools", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
        } message: {
            Text(store.error ?? "")
        }
    }

    @ViewBuilder private var detail: some View {
        switch section {
        case .board: BoardView()
        case .docs: DocsView()
        case .sessions: SessionsView()
        }
    }
}

/// One tab of the Window's capsule switcher, with its ⌘ shortcut shown beside the name.
struct SectionTab: View {
    let section: SidebarSection
    let shortcut: Int
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Label(section.rawValue, systemImage: section.icon)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                Text("⌘\(shortcut)").font(.system(size: 11)).foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 16)
            .frame(height: 32)
            .background(selected ? Theme.highlight : hovering ? Theme.lane : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: selected)
    }
}

struct LaunchAtLoginToggle: View {
    @Environment(DocumentStore.self) private var store
    @State private var enabled = SMAppService.mainApp.status == .enabled

    var body: some View {
        // A Binding, not onChange: resetting `enabled` after a failure must not trigger the opposite call.
        Toggle("Launch at login", isOn: Binding(get: { enabled }, set: { on in
            do {
                try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
            } catch {
                store.error = "Could not turn \(on ? "on" : "off") launch at login: \(error.localizedDescription)"
            }
            enabled = SMAppService.mainApp.status == .enabled
        }))
        .toggleStyle(.switch).tint(Theme.accent)
        .controlSize(.mini)
        .font(.system(size: 11))
        .foregroundStyle(Theme.secondaryText)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .glassEffect(in: .capsule)
    }
}
