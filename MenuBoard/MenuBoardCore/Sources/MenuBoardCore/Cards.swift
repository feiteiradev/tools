import Foundation

extension MenuBoardDocument {
    /// Adds a Card at the bottom of `column`.
    @discardableResult
    public mutating func addCard(_ title: String, column: Column = .todo) -> Card {
        let card = Card(title: title, column: column, position: bottomPosition(of: column))
        cards.append(card)
        return card
    }

    /// Moves a Card to the bottom of another column; moving within a column does nothing (no reordering).
    public mutating func moveCard(_ id: UUID, to column: Column) {
        guard let index = cards.firstIndex(where: { $0.id == id }), cards[index].column != column else { return }
        cards[index].position = bottomPosition(of: column)
        cards[index].column = column
    }

    /// Trims the title; a blank title keeps the old one.
    public mutating func renameCard(_ id: UUID, _ title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty, let index = cards.firstIndex(where: { $0.id == id }) { cards[index].title = title }
    }

    /// Sets the Markdown description; empty text removes it.
    public mutating func setCardDescription(_ id: UUID, _ text: String) {
        if let index = cards.firstIndex(where: { $0.id == id }) { cards[index].description = text.isEmpty ? nil : text }
    }

    public mutating func deleteCard(_ id: UUID) {
        cards.removeAll { $0.id == id }
    }

    /// Deletes every Card in Done.
    public mutating func clearDone() {
        cards.removeAll { $0.column == .done }
    }

    /// Cards in Board order: by column (To do, Doing, Done), then top to bottom;
    /// optionally only those whose title or description contains `query`.
    public func listCards(query: String? = nil) -> [Card] {
        cards
            .filter { card in
                guard let query, !query.isEmpty else { return true }
                return card.title.localizedCaseInsensitiveContains(query)
                    || card.description?.localizedCaseInsensitiveContains(query) == true
            }
            .sorted {
            let columns = Column.allCases
            return ($0.column == $1.column)
                ? $0.position < $1.position
                : columns.firstIndex(of: $0.column)! < columns.firstIndex(of: $1.column)!
        }
    }

    private func bottomPosition(of column: Column) -> Int {
        (cards.filter { $0.column == column }.map(\.position).max() ?? -1) + 1
    }
}
