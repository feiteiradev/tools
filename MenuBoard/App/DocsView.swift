import MarkdownUI
import MenuBoardCore
import SwiftUI

/// Flat list of Docs with search on the left, the selected Doc on the right.
struct DocsView: View {
    @Environment(DocumentStore.self) private var store
    @State private var query = ""
    @State private var selection: UUID?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    TextField("Search Docs", text: $query)
                        .textFieldStyle(.roundedBorder)
                    Button("New Doc", systemImage: "plus", action: create)
                        .labelStyle(.iconOnly)
                }
                let docs = store.document.listDocs(query: query)
                if docs.isEmpty {
                    ContentUnavailableView(query.isEmpty ? "No Docs" : "No matches", systemImage: "doc.text")
                } else {
                    List(docs, selection: $selection) { doc in
                        VStack(alignment: .leading) {
                            Text(doc.title.isEmpty ? "Untitled" : doc.title).lineLimit(1)
                            Text(doc.updatedAt, style: .date).font(.caption).foregroundStyle(.secondary)
                        }
                        .contextMenu {
                            Button("Delete", role: .destructive) { delete(doc.id) }
                        }
                    }
                }
            }
            .padding([.leading, .top, .bottom])
            .frame(width: 200)
            Divider().padding(.leading)
            if let id = selection, let doc = store.document.doc(id) {
                DocEditor(doc: doc, onDelete: { delete(id) }).id(id)
            } else {
                ContentUnavailableView("Select a Doc", systemImage: "doc.text")
            }
        }
    }

    private func create() {
        var id: UUID?
        store.update { id = $0.createDoc(title: "Untitled", body: "") }
        query = ""
        selection = id
    }

    private func delete(_ id: UUID) {
        if selection == id { selection = nil }
        store.update { $0.deleteDoc(id) }
    }
}

/// One Doc: its title, and its body either as raw Markdown to edit or formatted to read.
/// Edits live in local drafts and are saved after a short pause in typing, not on every keystroke.
struct DocEditor: View {
    @Environment(DocumentStore.self) private var store
    let doc: Doc
    let onDelete: () -> Void
    @State private var title = ""
    @State private var text = ""
    @State private var reading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Title", text: $title)
                    .textFieldStyle(.plain)
                    .font(.title2.bold())
                Picker("Mode", selection: $reading) {
                    Text("Read").tag(true)
                    Text("Edit").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
                    .labelStyle(.iconOnly)
            }
            if reading {
                ScrollView {
                    Markdown(text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                TextEditor(text: $text)
                    .font(.body.monospaced())
            }
        }
        .padding()
        .onAppear {
            title = doc.title
            text = doc.body
            if doc.body.isEmpty { reading = false }
        }
        // Take outside changes (e.g. from the MCP server) unless the user has unsaved edits there.
        .onChange(of: doc.title) { old, new in if title == old { title = new } }
        .onChange(of: doc.body) { old, new in if text == old { text = new } }
        .task(id: [title, text]) {
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { save() }
        }
        .onDisappear(perform: save)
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
