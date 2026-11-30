import Foundation
import Testing
import MenuBoardCore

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

@Test func locatingUnknownIDFails() throws {
    let projects = try makeProjectsDir()
    #expect(throws: SavedSessionError.sessionNotFound(sessionID)) {
        try locateSession(sessionID, projectsDir: projects)
    }
}
