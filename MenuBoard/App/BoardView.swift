import MenuBoardCore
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

/// The Board: three columns of Cards. All rules live in MenuBoardCore; this only renders and forwards.
struct BoardView: View {
    @Environment(DocumentStore.self) private var store
    @State private var newTitle = ""
    @State private var query = ""
    @State private var editing: Card?

    var body: some View {
        let cards = store.document.listCards(query: query)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("New Card", text: $newTitle)
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                TextField("Search", text: $query)
                    .frame(maxWidth: 180)
                Button("Clear Done", role: .destructive) { store.update { $0.clearDone() } }
                    .disabled(!store.document.cards.contains { $0.column == .done })
            }
            .textFieldStyle(.roundedBorder)
            HStack(alignment: .top, spacing: 12) {
                ForEach(Column.allCases, id: \.self) { column in
                    ColumnView(column: column, cards: cards.filter { $0.column == column }, editing: $editing)
                }
            }
        }
        .padding()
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
        VStack(alignment: .leading, spacing: 8) {
            Text("\(column.title)  \(cards.count)").font(.headline)
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(cards) { CardRow(card: $0, editing: $editing) }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.secondary.opacity(targeted ? 0.2 : 0.08), in: RoundedRectangle(cornerRadius: 8))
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
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .top) {
            if renaming {
                TextField("Title", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .onSubmit(commit)
                    .onExitCommand { renaming = false }
                    .onChange(of: focused) { _, now in if !now { commit() } }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.title)
                    if let description = card.description {
                        Text(description).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    draft = card.title
                    renaming = true
                    focused = true
                }
                Button { editing = card } label: { Image(systemName: "square.and.pencil") }
                    .buttonStyle(.borderless)
                    .help("Open Card")
                    .accessibilityLabel("Open \(card.title)")
            }
        }
        .padding(8)
        .background(.background, in: RoundedRectangle(cornerRadius: 6))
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
        VStack(alignment: .leading, spacing: 10) {
            TextField("Title", text: $title).textFieldStyle(.roundedBorder).font(.title3)
            Text("Description (Markdown)").font(.caption).foregroundStyle(.secondary)
            TextEditor(text: $description)
                .font(.body.monospaced())
                .frame(minHeight: 200)
                .border(.separator)
            HStack {
                Button("Delete", role: .destructive) {
                    store.update { $0.deleteCard(card.id) }
                    dismiss()
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    // `card` is the value when editing began; write only what the user changed so concurrent MCP edits to other fields survive.
                    let (title, description) = (title, description)
                    let (titleChanged, descriptionChanged) = (title != card.title, description != (card.description ?? ""))
                    if store.update({
                        if titleChanged { $0.renameCard(card.id, title) }
                        if descriptionChanged { $0.setCardDescription(card.id, description) }
                    }) { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 460, height: 360)
        .onAppear {
            title = card.title
            description = card.description ?? ""
        }
    }
}
