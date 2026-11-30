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
