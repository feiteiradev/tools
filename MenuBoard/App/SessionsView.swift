import AppKit
import MenuBoardCore
import SwiftUI

struct SessionsView: View {
    @Environment(DocumentStore.self) private var store
    @State private var pasted = ""
    @State private var context = ""
    @State private var pasteError: String?
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Paste `claude --resume <id>` or a session ID", text: $pasted)
                    TextField("Context (first line is the title)", text: $context, axis: .vertical)
                        .lineLimit(2...5)
                    HStack {
                        if let pasteError { Text(pasteError).foregroundStyle(.red).font(.caption) }
                        Spacer()
                        Button("Save Session", action: save)
                            .disabled(pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .keyboardShortcut(.defaultAction)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .padding(4)
            }
            TextField("Search Context", text: $query)
                .textFieldStyle(.roundedBorder)
            let sessions = store.document.listSessions(query: query)
            if sessions.isEmpty {
                ContentUnavailableView(query.isEmpty ? "No Saved Sessions" : "No matches", systemImage: "terminal")
            } else {
                List(sessions) { SessionRow(session: $0) }
            }
        }
        .padding()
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

    var body: some View {
        // shortcut: checks the transcript on every render, fine for tens of sessions; cache if the list grows large.
        let expired = session.isExpired()
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(session.title.isEmpty ? "Untitled" : session.title).font(.headline)
                if expired {
                    Text("Expired").font(.caption).padding(.horizontal, 6)
                        .background(.secondary.opacity(0.2), in: Capsule())
                }
                Spacer()
                Text(session.savedAt, style: .date).font(.caption).foregroundStyle(.secondary)
            }
            Text(session.folder).font(.caption.monospaced()).foregroundStyle(.secondary)
            TextField("Context", text: $draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...6)
            HStack {
                if draft != session.context {
                    Button("Save Context") { store.update { $0.editContext(session.id, draft) } }
                    Button("Revert") { draft = session.context }
                }
                Spacer()
                Button("Copy Resume Command") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.resumeCommand, forType: .string)
                }
                .disabled(expired)
                .help(expired ? "Claude Code no longer has this session's transcript." : session.resumeCommand)
                Button("Delete", role: .destructive) { store.update { $0.deleteSession(session.id) } }
            }
        }
        .padding(.vertical, 4)
        .onAppear { draft = session.context }
        // Take outside changes (e.g. from the MCP server) unless the user has an unsaved draft.
        .onChange(of: session.context) { old, new in if draft == old { draft = new } }
    }
}
