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

@Test func concurrentWritersFromSeparateStoresLoseNoChange() throws {
    let url = makeDataFileURL()
    try Store(url: url).update { _ in } // create the file first so every writer reads real JSON
    let writes = 50
    DispatchQueue.concurrentPerform(iterations: writes) { i in
        // Each write uses its own Store instance, as the app and the MCP server each do.
        _ = try? Store(url: url).update { $0.addCard("Card \(i)") }
    }
    #expect(Set(try Store(url: url).load().cards.map(\.title)) == Set((0..<writes).map { "Card \($0)" }))
}
