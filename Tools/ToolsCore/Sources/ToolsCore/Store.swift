import Foundation

/// Reads and writes the tools JSON file with file coordination, so the app and the MCP server
/// never overwrite each other's changes.
/// shortcut: safe for one user with occasional concurrent writes, not heavy concurrent writing.
public struct Store: Sendable {
    public static let defaultURL = URL.applicationSupportDirectory.appending(path: "tools/data.json")
    /// Where the app kept its data when it was called MenuBoard.
    public static let oldDefaultURL = URL.applicationSupportDirectory.appending(path: "MenuBoard/data.json")

    public let url: URL
    /// A data file to copy to `url` the first time it is opened, if `url` has no file yet.
    public let oldURL: URL?

    /// The default data file, adopting the one from before the rename.
    public init() {
        self.init(url: Store.defaultURL, adoptingFrom: Store.oldDefaultURL)
    }

    public init(url: URL, adoptingFrom oldURL: URL? = nil) {
        self.url = url
        self.oldURL = oldURL
    }

    /// The document on disk; empty if the file does not exist yet.
    public func load() throws -> ToolsDocument {
        try adoptOldFileIfNeeded()
        var result: Result<ToolsDocument, Error> = .success(ToolsDocument())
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
    public func update(_ change: (inout ToolsDocument) throws -> Void) throws -> ToolsDocument {
        try adoptOldFileIfNeeded()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var result: Result<ToolsDocument, Error> = .success(ToolsDocument())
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

    /// Copies the old file to `url` when `url` has no file yet. Never overwrites `url`, never deletes the old file.
    /// Runs as one coordinated write, so two processes opening at once copy at most once.
    private func adoptOldFileIfNeeded() throws {
        let fileManager = FileManager.default
        guard let oldURL, !fileManager.fileExists(atPath: url.path), fileManager.fileExists(atPath: oldURL.path) else { return }
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var result: Result<Void, Error> = .success(())
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: oldURL, options: [], writingItemAt: url, options: .forReplacing,
                                       error: &coordinationError) { oldURL, url in
            guard !fileManager.fileExists(atPath: url.path) else { return } // another process got here first
            result = Result { try Data(contentsOf: oldURL).write(to: url, options: .atomic) }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
    }

    private static func read(_ url: URL) throws -> ToolsDocument {
        guard FileManager.default.fileExists(atPath: url.path) else { return ToolsDocument() }
        return try JSONDecoder().decode(ToolsDocument.self, from: Data(contentsOf: url))
    }
}
