import Foundation
import Testing
import ToolsCore

func makeDataFileURL() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/data.json")
}

@Test func missingFileLoadsAsEmptyDocument() throws {
    #expect(try Store(url: makeDataFileURL()).load() == ToolsDocument())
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

// MARK: Adopting the old data file (MenuBoard's, from before the rename)

/// An old data file holding `oldCards`, and a new location in the same temporary folder that has no file yet.
func makeOldAndNewURLs(oldCards: [String]) throws -> (old: URL, new: URL) {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let old = folder.appending(path: "MenuBoard/data.json"), new = folder.appending(path: "tools/data.json")
    try Store(url: old).update { document in oldCards.forEach { document.addCard($0) } }
    return (old, new)
}

@Test func oldFileIsAdoptedWhenNewFileIsMissing() throws {
    let (old, new) = try makeOldAndNewURLs(oldCards: ["Old card"])
    #expect(try Store(url: new, adoptingFrom: old).load().cards.map(\.title) == ["Old card"])
    #expect(try Store(url: new).load().cards.map(\.title) == ["Old card"])
}

@Test func existingNewFileIsNeverOverwrittenByTheOldOne() throws {
    let (old, new) = try makeOldAndNewURLs(oldCards: ["Old card"])
    try Store(url: new).update { $0.addCard("New card") }
    let before = try Data(contentsOf: new)
    #expect(try Store(url: new, adoptingFrom: old).load().cards.map(\.title) == ["New card"])
    #expect(try Data(contentsOf: new) == before)
}

@Test func oldFileRemainsAfterAdoption() throws {
    let (old, new) = try makeOldAndNewURLs(oldCards: ["Old card"])
    let before = try Data(contentsOf: old)
    try Store(url: new, adoptingFrom: old).update { $0.addCard("New card") }
    #expect(try Data(contentsOf: old) == before)
    #expect(try Store(url: new).load().cards.map(\.title).sorted() == ["New card", "Old card"])
}

@Test func concurrentFirstOpensFromSeparateStoresAdoptOnceAndLoseNoChange() throws {
    let (old, new) = try makeOldAndNewURLs(oldCards: ["Old card"])
    let writes = 50
    DispatchQueue.concurrentPerform(iterations: writes) { i in
        // Each open uses its own Store instance, as the app and the MCP server each do.
        _ = try? Store(url: new, adoptingFrom: old).update { $0.addCard("Card \(i)") }
    }
    let titles = try Store(url: new).load().cards.map(\.title)
    #expect(titles.sorted() == (["Old card"] + (0..<writes).map { "Card \($0)" }).sorted())
}
