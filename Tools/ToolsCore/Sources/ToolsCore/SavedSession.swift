import Foundation

public enum SavedSessionError: Error, Equatable {
    case noSessionID
    case sessionNotFound(String)
}

extension SavedSessionError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .noSessionID: "No session ID found. Paste a session ID or the `claude --resume <id>` line."
        case .sessionNotFound(let id): "No Claude Code session with ID \(id) was found."
        }
    }
}

/// Finds the session ID in a bare ID or the `claude --resume <id>` line that `exit` prints.
public func parseSessionID(_ pastedText: String) throws -> String {
    guard let match = pastedText.firstMatch(of: /[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}/) else {
        throw SavedSessionError.noSessionID
    }
    return String(match.output.0).lowercased()
}

/// The user's Claude Code projects folder, where session transcripts live.
public let defaultClaudeProjectsDir = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude/projects")

/// The transcript file `<projectsDir>/<any>/<id>.jsonl`, if Claude Code still has it.
func transcriptURL(_ id: String, projectsDir: URL) -> URL? {
    let folders = (try? FileManager.default.contentsOfDirectory(at: projectsDir, includingPropertiesForKeys: nil)) ?? []
    return folders
        .map { $0.appending(path: "\(id).jsonl") }
        .first { FileManager.default.fileExists(atPath: $0.path) }
}

/// The folder a session ran in, read from the transcript's recorded `cwd`
/// (the encoded folder name is lossy, so it is never decoded).
public func locateSession(_ id: String, projectsDir: URL = defaultClaudeProjectsDir) throws -> String {
    guard let url = transcriptURL(id, projectsDir: projectsDir),
          let text = try? String(contentsOf: url, encoding: .utf8)
    else { throw SavedSessionError.sessionNotFound(id) }
    for line in text.split(separator: "\n") {
        let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
        if let cwd = object?["cwd"] as? String { return cwd }
    }
    throw SavedSessionError.sessionNotFound(id)
}

extension ToolsDocument {
    /// Saves a session, or updates the entry already saved under that ID.
    /// A blank Context keeps the one already saved, or else becomes the folder's name.
    public mutating func saveSession(_ id: String, context: String = "", projectsDir: URL = defaultClaudeProjectsDir, now: Date = Date()) throws {
        let folder = try locateSession(id, projectsDir: projectsDir)
        let context = context.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? savedSessions.first { $0.id == id }?.context ?? URL(filePath: folder).lastPathComponent
            : context
        let session = SavedSession(id: id, folder: folder, context: context, savedAt: now)
        savedSessions.removeAll { $0.id == id }
        savedSessions.append(session)
    }

    public mutating func editContext(_ id: String, _ context: String) {
        if let index = savedSessions.firstIndex(where: { $0.id == id }) { savedSessions[index].context = context }
    }

    public mutating func deleteSession(_ id: String) {
        savedSessions.removeAll { $0.id == id }
    }

    /// Saved Sessions newest first, optionally only those whose Context contains `query`.
    public func listSessions(query: String? = nil) -> [SavedSession] {
        savedSessions
            .filter { matches(query, $0.context) }
            .sorted { $0.savedAt > $1.savedAt }
    }

    /// The 5 most recently saved Saved Sessions, newest first (for the Quick Panel).
    public func recentSessions() -> [SavedSession] {
        Array(listSessions().prefix(5))
    }
}

extension SavedSession {
    /// The first line of the Context.
    public var title: String {
        String(context.prefix { !$0.isNewline })
    }

    /// True once Claude Code has cleaned up the transcript, so the session can no longer be resumed.
    public func isExpired(projectsDir: URL = defaultClaudeProjectsDir) -> Bool {
        transcriptURL(id, projectsDir: projectsDir) == nil
    }

    /// `cd <folder> && claude --resume <id>`, with the folder single-quoted for the shell.
    public var resumeCommand: String {
        "cd '\(folder.replacing("'", with: #"'\''"#))' && claude --resume \(id)"
    }
}
