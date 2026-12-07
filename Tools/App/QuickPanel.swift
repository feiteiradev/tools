import AppKit
import ToolsCore
import SwiftUI

/// The Quick Panel: quick actions from the menu bar without opening the Window.
struct QuickPanel: View {
    @Environment(DocumentStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(Updater.self) private var updater
    @AppStorage("section") private var section: SidebarSection = .board
    @State private var newTitle = ""
    @State private var query = ""

    var body: some View {
        let doing = store.document.listCards().filter { $0.column == .doing }
        let sessions = store.document.recentSessions()
        VStack(alignment: .leading, spacing: 14) {
            ThemedField(placeholder: "New card…", text: $newTitle, icon: "plus", onSubmit: addCard)

            if !doing.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("DOING").sectionLabel()
                    ForEach(doing) { card in
                        PanelRow(title: card.title, systemImage: "circle", help: "Move to Done") {
                            store.update { $0.moveCard(card.id, to: .done) }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ThemedField(placeholder: "Search Docs", text: $query, icon: "magnifyingglass")
                if !query.isEmpty {
                    let docs = store.document.listDocs(query: query).prefix(5)
                    if docs.isEmpty {
                        Text("No matches").font(.system(size: 12)).foregroundStyle(Theme.secondaryText)
                    }
                    ForEach(docs) { doc in
                        PanelRow(title: doc.title.isEmpty ? "Untitled" : doc.title, systemImage: "doc.text", help: "Open in tools") {
                            store.selectedDoc = doc.id
                            section = .docs
                            query = ""
                            openMainWindow()
                        }
                    }
                }
            }

            if !sessions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("RECENT SESSIONS").sectionLabel()
                    ForEach(sessions) { RecentSessionRow(session: $0) }
                }
            }

            Theme.border.frame(height: 1)
            HStack {
                Button("Open tools", action: openMainWindow).buttonStyle(GhostButtonStyle())
                if updater.newerVersionExists {
                    // The Update itself runs from Settings, where its status and any error output show.
                    Button("Update available") {
                        NSApp.activate()
                        openSettings()
                    }
                    .buttonStyle(GhostButtonStyle())
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(GhostButtonStyle())
            }
        }
        .padding(14)
        .frame(width: 340)
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
    }

    private func addCard() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, store.update({ $0.addCard(title) }) else { return }
        newTitle = ""
    }

    private func openMainWindow() {
        openWindow(id: "main")
        NSApp.activate()
    }
}

/// A clickable one-line row with a leading icon.
private struct PanelRow: View {
    let title: String
    let systemImage: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 13))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(hovering ? Theme.surfaceRaised : .clear, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}

private struct RecentSessionRow: View {
    let session: SavedSession
    @State private var copied = false

    var body: some View {
        HStack(spacing: 6) {
            Text(session.title.isEmpty ? "Untitled" : session.title)
                .font(.system(size: 13))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            IconButton(systemImage: copied ? "checkmark" : "doc.on.doc", help: "Copy Resume Command") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(session.resumeCommand, forType: .string)
                copied = true
            }
            .task(id: copied) {
                guard copied else { return }
                try? await Task.sleep(for: .seconds(1.5))
                copied = false
            }
        }
        .padding(.leading, 8)
    }
}
