import Foundation
import Testing
import MenuBoardCore

func makeDataFileURL() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/data.json")
}

@Test func missingFileLoadsAsEmptyDocument() throws {
    #expect(try Store(url: makeDataFileURL()).load() == MenuBoardDocument())
}

@Test func updateIsSavedToDisk() throws {
    let url = makeDataFileURL()
    try Store(url: url).update { $0.savedSessions.append(SavedSession(id: sessionID, folder: "/tmp/a", context: "Hi")) }
    #expect(try Store(url: url).load().savedSessions.map(\.context) == ["Hi"])
}

@Test func secondWriterDoesNotLoseFirstWritersChange() throws {
    let url = makeDataFileURL()
    let app = Store(url: url)
    let mcp = Store(url: url)
    _ = try app.load()
    _ = try mcp.load()
    try app.update { $0.savedSessions.append(SavedSession(id: sessionID, folder: "/tmp/a", context: "from app")) }
    try mcp.update { $0.savedSessions.append(SavedSession(id: otherID, folder: "/tmp/b", context: "from mcp")) }
    #expect(Set(try app.load().savedSessions.map(\.context)) == ["from app", "from mcp"])
}
