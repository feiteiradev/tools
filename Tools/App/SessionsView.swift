import AppKit
import ToolsCore
import SwiftUI

struct SessionsView: View {
    @Environment(DocumentStore.self) private var store
    @State private var pasted = ""
    @State private var context = ""
    @State private var pasteError: String?
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Save a session").sectionLabel()
                HStack(spacing: 8) {
                    ThemedField(placeholder: "Paste claude --resume <id> or a session ID", text: $pasted, icon: "terminal", monospaced: true)
                    Button("Save Session", action: save)
                        .buttonStyle(.glassProminent).tint(Theme.accent).foregroundStyle(Theme.onAccent)
                        .controlSize(.large)
                        .disabled(pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .keyboardShortcut(.defaultAction)
                }
                ThemedField(placeholder: "Context: what were you doing? First line is the title.", text: $context, axis: .vertical)
                    .lineLimit(1...5)
                if let pasteError {
                    Label(pasteError, systemImage: "exclamationmark.circle")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.danger)
                }
            }
            .padding(16)
            .glassTile(radius: 24)
            ThemedField(placeholder: "Search Context", text: $query, icon: "magnifyingglass")
            let sessions = store.document.listSessions(query: query)
            if sessions.isEmpty {
                EmptyState(title: query.isEmpty ? "No Saved Sessions yet" : "No matches", systemImage: "terminal")
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(sessions) { SessionRow(session: $0) }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
        .padding(.bottom, 22)
    }

    private func save() {
        do {
            let id = try parseSessionID(pasted)
            let context = context
            guard store.update({ try $0.saveSession(id, context: context) }) else {
                pasteError = store.error
                store.error = nil
                return
            }
            pasted = ""
            self.context = ""
            pasteError = nil
        } catch {
            pasteError = error.localizedDescription
        }
    }
}

struct SessionRow: View {
    @Environment(DocumentStore.self) private var store
    let session: SavedSession
    @State private var draft = ""
    @State private var copied = false

    var body: some View {
        // shortcut: checks the transcript on every render, fine for tens of sessions; cache if the list grows large.
        let expired = session.isExpired()
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(session.title.isEmpty ? "Untitled" : session.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(expired ? Theme.secondaryText : Theme.text)
                    .lineLimit(1)
                if expired {
                    Text("Expired")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.danger)
                        .padding(.horizontal, 10)
                        .frame(height: 22)
                        .overlay(Capsule().strokeBorder(Theme.danger))
                }
                Spacer()
                Text(session.savedAt, format: .relative(presentation: .named))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
            }
            HStack(spacing: 6) {
                Image(systemName: "folder").font(.system(size: 10))
                Text(session.folder).lineLimit(1).truncationMode(.head)
                Text("·")
                Text(session.id.prefix(8))
            }
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(Theme.secondaryText)
            ThemedField(placeholder: "Context", text: $draft, axis: .vertical)
                .lineLimit(1...6)
            HStack(spacing: 8) {
                if draft != session.context {
                    Button("Save Context") { store.update { $0.editContext(session.id, draft) } }
                        .buttonStyle(.glassProminent).tint(Theme.accent).foregroundStyle(Theme.onAccent)
                    Button("Revert") { draft = session.context }
                        .buttonStyle(.glass)
                }
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.resumeCommand, forType: .string)
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy Resume Command", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.glass)
                .disabled(expired)
                .help(expired ? "Claude Code no longer has this session's transcript." : session.resumeCommand)
                .task(id: copied) {
                    guard copied else { return }
                    try? await Task.sleep(for: .seconds(1.5))
                    copied = false
                }
                IconButton(systemImage: "trash", help: "Delete Saved Session", danger: true) {
                    store.update { $0.deleteSession(session.id) }
                }
            }
        }
        .padding(16)
        .background {
            // An Expired session can be read but not resumed: a quieter tile than glass.
            if expired { Color.clear.quietTile(radius: 20) } else { Color.clear.glassTile(radius: 20) }
        }
        .onAppear { draft = session.context }
        // Take outside changes (e.g. from the MCP server) unless the user has an unsaved draft.
        .onChange(of: session.context) { old, new in if draft == old { draft = new } }
    }
}
