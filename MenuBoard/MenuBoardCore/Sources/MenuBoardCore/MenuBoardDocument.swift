import Foundation

/// Everything MenuBoard stores: the one JSON document both the app and the MCP server read and write.
public struct MenuBoardDocument: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion = MenuBoardDocument.currentSchemaVersion
    public var cards: [Card] = []
    public var docs: [Doc] = []
    public var savedSessions: [SavedSession] = []

    public init() {}
}

/// The search rule shared by Cards, Docs and Saved Sessions: no query matches everything,
/// otherwise any field containing it, ignoring case.
func matches(_ query: String?, _ fields: String?...) -> Bool {
    guard let query, !query.isEmpty else { return true }
    return fields.contains { $0?.localizedCaseInsensitiveContains(query) == true }
}

public enum Column: String, Codable, CaseIterable, Sendable {
    case todo, doing, done
}

public struct Card: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var column: Column
    /// Order within the column; higher is lower down.
    public var position: Int
    /// Optional Markdown.
    public var description: String?

    public init(id: UUID = UUID(), title: String, column: Column, position: Int, description: String? = nil) {
        self.id = id
        self.title = title
        self.column = column
        self.position = position
        self.description = description
    }
}

public struct Doc: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    /// Markdown.
    public var body: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), title: String, body: String, updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }
}

public struct SavedSession: Codable, Equatable, Identifiable, Sendable {
    /// The Claude Code session ID.
    public var id: String
    public var folder: String
    public var context: String
    public var savedAt: Date

    public init(id: String, folder: String, context: String, savedAt: Date = Date()) {
        self.id = id
        self.folder = folder
        self.context = context
        self.savedAt = savedAt
    }
}
