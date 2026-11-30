import Foundation

extension MenuBoardDocument {
    /// Adds a Doc and returns its ID.
    @discardableResult
    public mutating func createDoc(title: String, body: String, now: Date = Date()) -> UUID {
        let doc = Doc(title: title, body: body, updatedAt: now)
        docs.append(doc)
        return doc.id
    }

    /// Changes the title and/or body; a nil argument leaves that field as it was.
    /// `updatedAt` moves only when the text actually changes, so a save of unchanged text does not reorder the list.
    public mutating func updateDoc(_ id: UUID, title: String? = nil, body: String? = nil, now: Date = Date()) {
        guard let index = docs.firstIndex(where: { $0.id == id }) else { return }
        let before = docs[index]
        if let title { docs[index].title = title }
        if let body { docs[index].body = body }
        if docs[index] != before { docs[index].updatedAt = now }
    }

    public mutating func deleteDoc(_ id: UUID) {
        docs.removeAll { $0.id == id }
    }

    public func doc(_ id: UUID) -> Doc? {
        docs.first { $0.id == id }
    }

    /// Docs most recently updated first, optionally only those whose title or body contains `query`.
    public func listDocs(query: String? = nil) -> [Doc] {
        docs
            .filter { query?.isEmpty ?? true || $0.title.localizedCaseInsensitiveContains(query!) || $0.body.localizedCaseInsensitiveContains(query!) }
            .sorted { $0.updatedAt > $1.updatedAt }
    }
}
