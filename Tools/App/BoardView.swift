import ToolsCore
import SwiftUI

extension Column {
    var title: String {
        switch self {
        case .todo: "To do"
        case .doing: "Doing"
        case .done: "Done"
        }
    }
}

/// The Board: three columns of Cards. All rules live in ToolsCore; this only renders and forwards.
struct BoardView: View {
    @Environment(DocumentStore.self) private var store
    @State private var newTitle = ""
    @State private var query = ""
    @State private var editing: Card?

    var body: some View {
        let cards = store.document.listCards(query: query)
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                ThemedField(placeholder: "New card…", text: $newTitle, icon: "plus", onSubmit: add)
                Button("Add", action: add)
                    .buttonStyle(.glassProminent).tint(Theme.accent).foregroundStyle(Theme.onAccent)
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                ThemedField(placeholder: "Search", text: $query, icon: "magnifyingglass")
                    .frame(maxWidth: 220)
                Button("Clear Done") { store.update { $0.clearDone() } }
                    .buttonStyle(.glass)
                    .foregroundStyle(Theme.danger)
                    .disabled(!store.document.cards.contains { $0.column == .done })
            }
            .controlSize(.large)
            HStack(alignment: .top, spacing: 18) {
                ForEach(Column.allCases, id: \.self) { column in
                    ColumnView(column: column, cards: cards.filter { $0.column == column }, editing: $editing)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
        .padding(.bottom, 22)
        .sheet(item: $editing) { CardEditor(card: $0) }
    }

    private func add() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, store.update({ $0.addCard(title) }) else { return }
        newTitle = ""
    }
}

struct ColumnView: View {
    @Environment(DocumentStore.self) private var store
    let column: Column
    let cards: [Card]
    @Binding var editing: Card?
    @State private var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(column.title).font(.system(size: 16, weight: .bold))
                // Doing is the column that matters at a glance, so its count is the teal one.
                Text("\(cards.count)")
                    .font(.system(size: 12, weight: column == .doing ? .bold : .semibold))
                    .foregroundStyle(column == .doing ? Theme.onAccent : Theme.text)
                    .frame(minWidth: 22, minHeight: 22)
                    .padding(.horizontal, cards.count > 9 ? 4 : 0)
                    .background(column == .doing ? Theme.accent : Theme.highlight, in: Capsule())
            }
            .padding(.horizontal, 4)
            .padding(.top, 2)
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(cards) { CardRow(card: $0, editing: $editing) }
                }
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .lane(highlighted: targeted)
        .animation(.easeOut(duration: 0.12), value: targeted)
        // Drag payload is the Card's id as text.
        .dropDestination(for: String.self) { ids, _ in
            let ids = ids.compactMap(UUID.init(uuidString:))
            return !ids.isEmpty && store.update { doc in ids.forEach { doc.moveCard($0, to: column) } }
        } isTargeted: { targeted = $0 }
    }
}

struct CardRow: View {
    @Environment(DocumentStore.self) private var store
    let card: Card
    @Binding var editing: Card?
    @State private var renaming = false
    @State private var draft = ""
    @State private var hovering = false
    @FocusState private var focused: Bool

    var body: some View {
        let done = card.column == .done
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: card.column.symbol)
                .font(.system(size: 17))
                .foregroundStyle(card.column.color)
                .accessibilityHidden(true)
            if renaming {
                TextField("Title", text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, weight: .medium))
                    .focused($focused)
                    .onSubmit(commit)
                    .onExitCommand { renaming = false }
                    .onChange(of: focused) { _, now in if !now { commit() } }
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    Text(card.title)
                        .font(.system(size: 14, weight: done ? .regular : card.column == .doing ? .semibold : .medium))
                        .foregroundStyle(done ? Theme.secondaryText : Theme.text)
                    if let description = card.description {
                        Text(description)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.secondaryText)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    draft = card.title
                    renaming = true
                    focused = true
                }
                IconButton(systemImage: "arrow.up.right", help: "Open \(card.title)") { editing = card }
                    .opacity(hovering ? 1 : 0)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, done ? 13 : 14)
        .background {
            // Done tiles are quieter than glass; Doing glass is tinted teal.
            if done {
                Color.clear.quietTile()
            } else {
                Color.clear.glassTile(tint: card.column == .doing ? Theme.tint : nil, interactive: true)
            }
        }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .draggable(card.id.uuidString) { Text(card.title).padding(6) }
        .contextMenu {
            Button("Open") { editing = card }
            Button("Rename") { draft = card.title; renaming = true; focused = true }
            Menu("Move to") {
                ForEach(Column.allCases.filter { $0 != card.column }, id: \.self) { column in
                    Button(column.title) { store.update { $0.moveCard(card.id, to: column) } }
                }
            }
            Divider()
            Button("Delete", role: .destructive) { store.update { $0.deleteCard(card.id) } }
        }
    }

    private func commit() {
        guard renaming else { return }
        renaming = false
        store.update { $0.renameCard(card.id, draft) }
    }
}

/// Opened Card: edit its title and raw Markdown description.
struct CardEditor: View {
    @Environment(DocumentStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let card: Card
    @State private var title = ""
    @State private var description = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: card.column.symbol).foregroundStyle(card.column.color)
                Text(card.column.title).sectionLabel()
            }
            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .semibold))
            Text("Description · Markdown").sectionLabel()
            TextEditor(text: $description)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(10)
                .frame(minHeight: 200)
                .background(Theme.field, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.fieldEdge))
            HStack(spacing: 8) {
                Button("Delete") {
                    store.update { $0.deleteCard(card.id) }
                    dismiss()
                }
                .buttonStyle(.glass)
                .foregroundStyle(Theme.danger)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    // `card` is the value when editing began; write only what the user changed so concurrent MCP edits to other fields survive.
                    let (title, description) = (title, description)
                    let (titleChanged, descriptionChanged) = (title != card.title, description != (card.description ?? ""))
                    if store.update({
                        if titleChanged { $0.renameCard(card.id, title) }
                        if descriptionChanged { $0.setCardDescription(card.id, description) }
                    }) { dismiss() }
                }
                .buttonStyle(.glassProminent).tint(Theme.accent).foregroundStyle(Theme.onAccent)
                .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
        }
        .padding(20)
        .frame(width: 480, height: 400)
        .foregroundStyle(Theme.text)
        .buttonBorderShape(.capsule)
        .onAppear {
            title = card.title
            description = card.description ?? ""
        }
    }
}
