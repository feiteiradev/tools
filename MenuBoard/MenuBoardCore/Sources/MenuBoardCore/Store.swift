import Foundation

/// Reads and writes the MenuBoard JSON file with file coordination, so the app and the MCP server
/// never overwrite each other's changes.
/// shortcut: safe for one user with occasional concurrent writes, not heavy concurrent writing.
public struct Store: Sendable {
    public static let defaultURL = URL.applicationSupportDirectory.appending(path: "MenuBoard/data.json")

    public let url: URL

    public init(url: URL = Store.defaultURL) {
        self.url = url
    }

    /// The document on disk; empty if the file does not exist yet.
    public func load() throws -> MenuBoardDocument {
        var result: Result<MenuBoardDocument, Error> = .success(MenuBoardDocument())
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
            result = Result { try Self.read(url) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    /// Reads the latest document, applies `change` and writes it back, all inside one coordinated write.
    /// Returns the changed document.
    @discardableResult
    public func update(_ change: (inout MenuBoardDocument) throws -> Void) throws -> MenuBoardDocument {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var result: Result<MenuBoardDocument, Error> = .success(MenuBoardDocument())
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &coordinationError) { url in
            result = Result {
                var document = try Self.read(url)
                try change(&document)
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                try encoder.encode(document).write(to: url, options: .atomic)
                return document
            }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    private static func read(_ url: URL) throws -> MenuBoardDocument {
        guard FileManager.default.fileExists(atPath: url.path) else { return MenuBoardDocument() }
        return try JSONDecoder().decode(MenuBoardDocument.self, from: Data(contentsOf: url))
    }
}
