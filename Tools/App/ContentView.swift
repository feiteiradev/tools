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
            HStack(spacing: 4) {
                ForEach(Array(SidebarSection.allCases.enumerated()), id: \.element) { index, item in
                    SectionTab(section: item, selected: section == item) { section = item }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
                Spacer()
                LaunchAtLoginToggle()
            }
            // The bar sits in the hidden title bar row, right of and centered on the traffic lights.
            .padding(.leading, 80)
            .padding(.trailing, 12)
            .frame(height: 32)
            .padding(.vertical, 6)
            .background(Theme.background)
            .overlay(alignment: .bottom) { Theme.border.frame(height: 1) }
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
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

struct SectionTab: View {
    let section: SidebarSection
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Label(section.rawValue, systemImage: section.icon)
                .font(.system(size: 13, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? Theme.text : Theme.secondaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? Theme.surfaceRaised : hovering ? Theme.surface : .clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Theme.border : .clear))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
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
        .toggleStyle(.switch)
        .controlSize(.mini)
        .font(.system(size: 11))
        .foregroundStyle(Theme.secondaryText)
    }
}
