import Foundation
import Testing
import ToolsCore

let sessionID = "0f8c2a3e-5b1d-4c7a-9e2f-1a2b3c4d5e6f"

@Test func parsesFullResumeLine() throws {
    #expect(try parseSessionID("  claude --resume \(sessionID)\n") == sessionID)
}

@Test func parsesBareID() throws {
    #expect(try parseSessionID(sessionID) == sessionID)
}

@Test func rejectsJunk() {
    #expect(throws: SavedSessionError.noSessionID) { try parseSessionID("claude --resume later") }
}

@Test func errorsExplainThemselvesForThePasteBox() {
    #expect(SavedSessionError.noSessionID.localizedDescription == "No session ID found. Paste a session ID or the `claude --resume <id>` line.")
    #expect(SavedSessionError.sessionNotFound(sessionID).localizedDescription == "No Claude Code session with ID \(sessionID) was found.")
}

/// A temporary Claude projects folder holding hand-written transcripts.
func makeProjectsDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

/// Writes a transcript the way Claude Code does: lossy encoded folder name, real folder in `cwd`.
@discardableResult
func writeTranscript(_ id: String, cwd: String, in projectsDir: URL) throws -> URL {
    let encoded = cwd.replacing(/[\/.]/, with: "-")
    let dir = projectsDir.appending(path: encoded)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appending(path: "\(id).jsonl")
    let lines = [
        #"{"type":"summary","summary":"no cwd here"}"#,
        #"{"type":"user","cwd":"\#(cwd)","sessionId":"\#(id)"}"#,
    ]
    try lines.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    return file
}

@Test func locatesFolderFromTranscriptCwd() throws {
    let projects = try makeProjectsDir()
    try writeTranscript(sessionID, cwd: "/Users/me/my-app.v2/sub-dir", in: projects)
    #expect(try locateSession(sessionID, projectsDir: projects) == "/Users/me/my-app.v2/sub-dir")
}

@Test func savingTheSameIDTwiceUpdatesTheEntry() throws {
    let projects = try makeProjectsDir()
    try writeTranscript(sessionID, cwd: "/tmp/app", in: projects)
    var document = ToolsDocument()
    try document.saveSession(sessionID, context: "First\nmore", projectsDir: projects)
    try document.saveSession(sessionID, context: "Second", projectsDir: projects)
    #expect(document.savedSessions.count == 1)
    #expect(document.savedSessions[0].context == "Second")
    #expect(document.savedSessions[0].folder == "/tmp/app")
}

@Test func savingWithoutContextUsesFolderName() throws {
    let projects = try makeProjectsDir()
    try writeTranscript(sessionID, cwd: "/Users/me/my-app", in: projects)
    var document = ToolsDocument()
    try document.saveSession(sessionID, projectsDir: projects)
    #expect(document.savedSessions[0].context == "my-app")
}

@Test func resavingWithoutContextKeepsTheWrittenContext() throws {
    let projects = try makeProjectsDir()
    try writeTranscript(sessionID, cwd: "/tmp/app", in: projects)
    var document = ToolsDocument()
    try document.saveSession(sessionID, context: "Billing work", projectsDir: projects)
    try document.saveSession(sessionID, context: "  ", projectsDir: projects)
    #expect(document.savedSessions[0].context == "Billing work")
}

@Test func savingUnknownIDFails() throws {
    var document = ToolsDocument()
    #expect(throws: SavedSessionError.sessionNotFound(sessionID)) {
        try document.saveSession(sessionID, context: "x", projectsDir: try makeProjectsDir())
    }
    #expect(document.savedSessions.isEmpty)
}

let otherID = "11111111-2222-3333-4444-555555555555"

@Test func listsNewestFirstAndFiltersByContext() throws {
    let projects = try makeProjectsDir()
    try writeTranscript(sessionID, cwd: "/tmp/a", in: projects)
    try writeTranscript(otherID, cwd: "/tmp/b", in: projects)
    var document = ToolsDocument()
    try document.saveSession(sessionID, context: "Older: fix login", projectsDir: projects, now: Date(timeIntervalSince1970: 1))
    try document.saveSession(otherID, context: "Newer: billing\nstripe webhooks", projectsDir: projects, now: Date(timeIntervalSince1970: 2))
    #expect(document.listSessions().map(\.id) == [otherID, sessionID])
    #expect(document.listSessions(query: "STRIPE").map(\.id) == [otherID])
    #expect(document.listSessions()[0].title == "Newer: billing")
}

@Test func editsContextAndDeletes() throws {
    let projects = try makeProjectsDir()
    try writeTranscript(sessionID, cwd: "/tmp/a", in: projects)
    var document = ToolsDocument()
    try document.saveSession(sessionID, context: "Old", projectsDir: projects)
    document.editContext(sessionID, "New")
    #expect(document.listSessions().map(\.context) == ["New"])
    document.deleteSession(sessionID)
    #expect(document.listSessions().isEmpty)
}

@Test func isExpiredOnceTranscriptIsRemoved() throws {
    let projects = try makeProjectsDir()
    let transcript = try writeTranscript(sessionID, cwd: "/tmp/a", in: projects)
    var document = ToolsDocument()
    try document.saveSession(sessionID, context: "Keep me", projectsDir: projects)
    let session = document.listSessions()[0]
    #expect(!session.isExpired(projectsDir: projects))
    try FileManager.default.removeItem(at: transcript)
    #expect(session.isExpired(projectsDir: projects))
    #expect(document.listSessions().map(\.context) == ["Keep me"])
}

@Test func resumeCommandQuotesFolder() {
    let session = SavedSession(id: sessionID, folder: "/Users/me/My Project/it's here", context: "")
    #expect(session.resumeCommand == #"cd '/Users/me/My Project/it'\''s here' && claude --resume \#(sessionID)"#)
}

@Test func locatingUnknownIDFails() throws {
    let projects = try makeProjectsDir()
    #expect(throws: SavedSessionError.sessionNotFound(sessionID)) {
        try locateSession(sessionID, projectsDir: projects)
    }
}

@Test func recentSessionsAreAtMostFiveNewestFirst() {
    var document = ToolsDocument()
    for minute in [3, 0, 6, 1, 5, 2, 4] {
        document.savedSessions.append(SavedSession(id: "s\(minute)", folder: "/tmp", context: "", savedAt: Date(timeIntervalSince1970: Double(minute) * 60)))
    }
    #expect(document.recentSessions().map(\.id) == ["s6", "s5", "s4", "s3", "s2"])
}

@Test func recentSessionsHandlesFewerThanFive() {
    var document = ToolsDocument()
    #expect(document.recentSessions().isEmpty)
    document.savedSessions = [
        SavedSession(id: "old", folder: "/tmp", context: "", savedAt: Date(timeIntervalSince1970: 0)),
        SavedSession(id: "new", folder: "/tmp", context: "", savedAt: Date(timeIntervalSince1970: 60)),
    ]
    #expect(document.recentSessions().map(\.id) == ["new", "old"])
}
