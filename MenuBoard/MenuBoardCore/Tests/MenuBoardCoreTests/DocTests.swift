import Foundation
import Testing
import MenuBoardCore

@Test func createdDocCanBeRead() {
    var document = MenuBoardDocument()
    let id = document.createDoc(title: "Setup", body: "# Install\nRun it.")
    #expect(document.doc(id)?.title == "Setup")
    #expect(document.doc(id)?.body == "# Install\nRun it.")
}

@Test func listSearchesTitleAndBodyNewestFirst() {
    var document = MenuBoardDocument()
    document.createDoc(title: "Deploy notes", body: "ssh in", now: Date(timeIntervalSince1970: 0))
    document.createDoc(title: "Groceries", body: "milk", now: Date(timeIntervalSince1970: 10))
    document.createDoc(title: "Server", body: "How to DEPLOY", now: Date(timeIntervalSince1970: 20))
    #expect(document.listDocs().map(\.title) == ["Server", "Groceries", "Deploy notes"])
    #expect(document.listDocs(query: "deploy").map(\.title) == ["Server", "Deploy notes"])
    #expect(document.listDocs(query: "").count == 3)
}

@Test func deletedDocIsGone() {
    var document = MenuBoardDocument()
    let id = document.createDoc(title: "Gone", body: "")
    let kept = document.createDoc(title: "Kept", body: "")
    document.deleteDoc(id)
    #expect(document.doc(id) == nil)
    #expect(document.doc(kept)?.title == "Kept")
}

@Test func updateChangesOnlyGivenFieldsAndRefreshesUpdatedAt() {
    var document = MenuBoardDocument()
    let id = document.createDoc(title: "Old", body: "Body", now: Date(timeIntervalSince1970: 0))
    document.updateDoc(id, title: "New", now: Date(timeIntervalSince1970: 10))
    #expect(document.doc(id) == Doc(id: id, title: "New", body: "Body", updatedAt: Date(timeIntervalSince1970: 10)))
    document.updateDoc(id, body: "Fresh", now: Date(timeIntervalSince1970: 20))
    #expect(document.doc(id) == Doc(id: id, title: "New", body: "Fresh", updatedAt: Date(timeIntervalSince1970: 20)))
}

@Test func updateWithUnchangedTextKeepsUpdatedAt() {
    var document = MenuBoardDocument()
    let id = document.createDoc(title: "Same", body: "Body", now: Date(timeIntervalSince1970: 0))
    document.updateDoc(id, title: "Same", body: "Body", now: Date(timeIntervalSince1970: 10))
    #expect(document.doc(id)?.updatedAt == Date(timeIntervalSince1970: 0))
}
