import ToolsCore
import SwiftUI

/// Flat list of Docs with search on the left, the selected Doc on the right.
struct DocsView: View {
    @Environment(DocumentStore.self) private var store
    @State private var query = ""

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 6) {
                    ThemedField(placeholder: "Search Docs", text: $query, icon: "magnifyingglass")
                    IconButton(systemImage: "plus", help: "New Doc", action: create)
                }
                let docs = store.document.listDocs(query: query)
                if docs.isEmpty {
                    EmptyState(title: query.isEmpty ? "No Docs yet" : "No matches", systemImage: "doc.text")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(docs) { doc in
                                DocListRow(doc: doc, selected: store.selectedDoc == doc.id) { store.selectedDoc = doc.id }
                                    .contextMenu {
                                        Button("Delete", role: .destructive) { delete(doc.id) }
                                    }
                            }
                        }
                    }
                }
            }
            .padding(12)
            .frame(width: 220)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Theme.surface.opacity(0.45))
            .overlay(alignment: .trailing) { Theme.border.frame(width: 1) }
            if let id = store.selectedDoc, let doc = store.document.doc(id) {
                DocEditor(doc: doc, onDelete: { delete(id) }).id(id)
            } else {
                EmptyState(title: "Select a Doc", systemImage: "doc.text")
            }
        }
    }

    private func create() {
        var id: UUID?
        store.update { id = $0.createDoc(title: "Untitled", body: "") }
        query = ""
        store.selectedDoc = id
    }

    private func delete(_ id: UUID) {
        if store.selectedDoc == id { store.selectedDoc = nil }
        store.update { $0.deleteDoc(id) }
    }
}

struct DocListRow: View {
    let doc: Doc
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(doc.title.isEmpty ? "Untitled" : doc.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                Text(doc.updatedAt, format: .relative(presentation: .named))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(selected ? Theme.accent.opacity(0.18) : hovering ? Theme.surfaceRaised : .clear, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Theme.accent.opacity(0.45) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Centered icon and title for an empty list or nothing selected.
struct EmptyState: View {
    let title: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 48, height: 48)
                .surface(radius: 12)
            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// One Doc: its title, and its body as Markdown styled while you type.
/// Edits live in local drafts and are saved after a short pause in typing, not on every keystroke.
struct DocEditor: View {
    @Environment(DocumentStore.self) private var store
    let doc: Doc
    let onDelete: () -> Void
    @State private var title = ""
    @State private var text = ""
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                TextField("Untitled", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 24, weight: .bold))
                IconButton(systemImage: copied ? "checkmark" : "doc.on.doc", help: copied ? "Copied" : "Copy body", action: copy)
                IconButton(systemImage: "trash", help: "Delete Doc", danger: true, action: onDelete)
            }
            // A new, empty Doc is ready to type into.
            MarkdownEditor(text: $text, focused: doc.body.isEmpty)
        }
        .padding(20)
        .onAppear {
            title = doc.title
            text = doc.body
        }
        // Take outside changes (e.g. from the MCP server) unless the user has unsaved edits there.
        .onChange(of: doc.title) { old, new in if title == old { title = new } }
        .onChange(of: doc.body) { old, new in if text == old { text = new } }
        .task(id: [title, text]) {
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { save() }
        }
        .onDisappear(perform: save)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }

    /// Puts the body (not the title) on the pasteboard as Markdown and as rich text, in one write.
    private func copy() {
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        if let rtf = MarkdownEditor.richText(text) { item.setData(rtf, forType: .rtf) }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([item])
        copied = true
    }

    private func save() {
        // `doc` holds the last known saved values (drafts adopt outside changes when untouched),
        // so write only the fields the user changed and leave concurrent MCP edits to the others alone.
        let newTitle = title != doc.title ? title : nil
        let newBody = text != doc.body ? text : nil
        guard newTitle != nil || newBody != nil else { return }
        let id = doc.id
        store.update { $0.updateDoc(id, title: newTitle, body: newBody) }
    }
}
