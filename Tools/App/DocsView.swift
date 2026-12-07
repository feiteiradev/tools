import MarkdownUI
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                TextField("Untitled", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 24, weight: .bold))
                ModeSwitch(reading: $reading)
                IconButton(systemImage: "trash", help: "Delete Doc", danger: true, action: onDelete)
            }
            if reading {
                ScrollView {
                    Markdown(text)
                        .markdownTheme(.docs)
                        .textSelection(.enabled)
                        .frame(maxWidth: 680, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                TextEditor(text: $text)
                    .font(.system(size: 13, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .surface(Theme.surface, radius: 10)
            }
        }
        .padding(20)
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

/// Read / Edit pill switch.
struct ModeSwitch: View {
    @Binding var reading: Bool

    var body: some View {
        HStack(spacing: 2) {
            segment("Read", icon: "eye", value: true)
            segment("Edit", icon: "pencil", value: false)
        }
        .padding(2)
        .surface(Theme.surface, radius: 9)
    }

    private func segment(_ title: String, icon: String, value: Bool) -> some View {
        Button { reading = value } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(reading == value ? Theme.text : Theme.secondaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(reading == value ? Theme.surfaceRaised : .clear, in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
    }
}

extension MarkdownUI.Theme {
    /// MarkdownUI's GitHub theme on the app's colors, so code blocks get a visible surface in dark mode.
    @MainActor static var docs: MarkdownUI.Theme { MarkdownUI.Theme.gitHub
        .text {
            ForegroundColor(Theme.text)
            BackgroundColor(nil)
            FontSize(14)
        }
        .link { ForegroundColor(Theme.accent) }
        .code {
            FontFamilyVariant(.monospaced)
            FontSize(.em(0.88))
            BackgroundColor(Theme.surfaceRaised)
        }
        .codeBlock { configuration in
            ScrollView(.horizontal) {
                configuration.label
                    .markdownTextStyle {
                        FontFamilyVariant(.monospaced)
                        FontSize(.em(0.88))
                    }
                    .padding(14)
            }
            .surface(Theme.surface, radius: 8)
            .markdownMargin(top: 0, bottom: 16)
        }
    }
}
