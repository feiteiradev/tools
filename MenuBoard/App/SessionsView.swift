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
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("SAVE A SESSION").sectionLabel()
                HStack(spacing: 8) {
                    ThemedField(placeholder: "Paste claude --resume <id> or a session ID", text: $pasted, icon: "terminal", monospaced: true)
                    Button("Save Session", action: save)
                        .buttonStyle(AccentButtonStyle())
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
            .padding(14)
            .surface()
            ThemedField(placeholder: "Search Context", text: $query, icon: "magnifyingglass")
            let sessions = store.document.listSessions(query: query)
            if sessions.isEmpty {
                EmptyState(title: query.isEmpty ? "No Saved Sessions yet" : "No matches", systemImage: "terminal")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(sessions) { SessionRow(session: $0) }
                    }
                }
            }
        }
        .padding(16)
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
                Circle().fill(expired ? Theme.secondaryText : Column.done.color).frame(width: 7, height: 7)
                Text(session.title.isEmpty ? "Untitled" : session.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                if expired {
                    Text("EXPIRED")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.danger)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Theme.danger.opacity(0.12), in: Capsule())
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
                        .buttonStyle(AccentButtonStyle())
                    Button("Revert") { draft = session.context }
                        .buttonStyle(GhostButtonStyle())
                }
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(session.resumeCommand, forType: .string)
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy Resume Command", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(GhostButtonStyle())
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
        .padding(14)
        .surface()
        .onAppear { draft = session.context }
        // Take outside changes (e.g. from the MCP server) unless the user has an unsaved draft.
        .onChange(of: session.context) { old, new in if draft == old { draft = new } }
    }
}
