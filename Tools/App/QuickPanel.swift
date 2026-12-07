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
        VStack(alignment: .leading, spacing: 12) {
            ThemedField(placeholder: "New card…", text: $newTitle, icon: "plus", onSubmit: addCard)

            if !doing.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Doing").sectionLabel().padding(.horizontal, 10).padding(.bottom, 4)
                    ForEach(doing) { card in
                        PanelRow(title: card.title, systemImage: "circle", help: "Move to Done") {
                            store.update { $0.moveCard(card.id, to: .done) }
                        }
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 8)
                .glassTile(radius: 20)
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
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recent sessions").sectionLabel().padding(.horizontal, 10).padding(.bottom, 4)
                    ForEach(sessions) { RecentSessionRow(session: $0) }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 8)
                .glassTile(radius: 20)
            }

            HStack(spacing: 6) {
                Button("Open tools", action: openMainWindow)
                if updater.newerVersionExists {
                    // The Update itself runs from Settings, where its status and any error output show.
                    Button("Update available") {
                        NSApp.activate()
                        openSettings()
                    }
                    .foregroundStyle(Theme.accentText)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.glass)
        }
        .padding(12)
        .frame(width: 360)
        .foregroundStyle(Theme.text)
        .buttonBorderShape(.capsule)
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
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.accent)
                Text(title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .padding(.horizontal, 10)
            .background(hovering ? Theme.tint : .clear, in: .rect(cornerRadius: 14))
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
        HStack(spacing: 10) {
            Text(session.title.isEmpty ? "Untitled" : session.title)
                .font(.system(size: 13, weight: .medium))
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
        .padding(.leading, 10)
        .padding(.trailing, 2)
        .frame(minHeight: 32)
    }
}
