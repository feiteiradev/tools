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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                ThemedField(placeholder: "New card…", text: $newTitle, icon: "plus", onSubmit: add)
                Button("Add", action: add)
                    .buttonStyle(AccentButtonStyle())
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                ThemedField(placeholder: "Search", text: $query, icon: "magnifyingglass")
                    .frame(maxWidth: 200)
                Button("Clear Done") { store.update { $0.clearDone() } }
                    .buttonStyle(GhostButtonStyle(danger: true))
                    .disabled(!store.document.cards.contains { $0.column == .done })
            }
            HStack(alignment: .top, spacing: 12) {
                ForEach(Column.allCases, id: \.self) { column in
                    ColumnView(column: column, cards: cards.filter { $0.column == column }, editing: $editing)
                }
            }
        }
        .padding(16)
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
            HStack(spacing: 7) {
                Circle().fill(column.color).frame(width: 7, height: 7)
                Text(column.title.uppercased()).sectionLabel()
                Text("\(cards.count)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.surfaceRaised, in: Capsule())
            }
            .padding(.horizontal, 4)
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(cards) { CardRow(card: $0, editing: $editing) }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.surface.opacity(targeted ? 1 : 0.45), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(targeted ? Theme.accent.opacity(0.6) : Theme.border))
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
        HStack(alignment: .top, spacing: 8) {
            if renaming {
                TextField("Title", text: $draft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .focused($focused)
                    .onSubmit(commit)
                    .onExitCommand { renaming = false }
                    .onChange(of: focused) { _, now in if !now { commit() } }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.title)
                        .font(.system(size: 13, weight: .medium))
                        .strikethrough(card.column == .done, color: Theme.secondaryText)
                        .foregroundStyle(card.column == .done ? Theme.secondaryText : Theme.text)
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
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .overlay(alignment: .leading) {
            if card.column == .doing {
                RoundedRectangle(cornerRadius: 2).fill(Column.doing.color).frame(width: 3).padding(.vertical, 10)
            }
        }
        .surface(hovering ? Theme.surfaceRaised : Theme.surface)
        .shadow(color: .black.opacity(0.25), radius: hovering ? 8 : 2, y: hovering ? 4 : 1)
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
                Circle().fill(card.column.color).frame(width: 7, height: 7)
                Text(card.column.title.uppercased()).sectionLabel()
            }
            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .semibold))
            Text("DESCRIPTION · MARKDOWN").sectionLabel()
            TextEditor(text: $description)
                .font(.system(size: 13, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 200)
                .surface(Theme.surfaceRaised, radius: 8)
            HStack(spacing: 8) {
                Button("Delete") {
                    store.update { $0.deleteCard(card.id) }
                    dismiss()
                }
                .buttonStyle(GhostButtonStyle(danger: true))
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .buttonStyle(GhostButtonStyle())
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
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 400)
        .background(Theme.surface)
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
        .onAppear {
            title = card.title
            description = card.description ?? ""
        }
    }
}
