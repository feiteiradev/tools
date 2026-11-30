import Testing
import MenuBoardCore

@Test func newCardsLandAtTheBottomOfTheirColumn() {
    var board = MenuBoardDocument()
    board.addCard("First")
    board.addCard("Elsewhere", column: .doing)
    board.addCard("Second")
    #expect(board.listCards().filter { $0.column == .todo }.map(\.title) == ["First", "Second"])
}

@Test func movedCardGoesToTheBottomOfItsNewColumn() {
    var board = MenuBoardDocument()
    board.addCard("Already doing", column: .doing)
    let card = board.addCard("Start me")
    board.moveCard(card.id, to: .doing)
    #expect(board.listCards().map(\.title) == ["Already doing", "Start me"])
    #expect(board.listCards().map(\.column) == [.doing, .doing])
}

@Test func renamesDescribesAndDeletesACard() {
    var board = MenuBoardDocument()
    let keep = board.addCard("Typo")
    let drop = board.addCard("Mistake")
    board.renameCard(keep.id, "Fixed")
    board.setCardDescription(keep.id, "**Notes**")
    board.deleteCard(drop.id)
    #expect(board.listCards().map(\.title) == ["Fixed"])
    #expect(board.listCards().first?.description == "**Notes**")
    board.setCardDescription(keep.id, "")
    #expect(board.listCards().first?.description == nil)
}

@Test func renamingToABlankTitleKeepsTheOldTitle() {
    var board = MenuBoardDocument()
    let card = board.addCard("Keep me")
    board.renameCard(card.id, "   ")
    board.renameCard(card.id, "")
    #expect(board.listCards().map(\.title) == ["Keep me"])
    board.renameCard(card.id, "  Trimmed  ")
    #expect(board.listCards().map(\.title) == ["Trimmed"])
}

@Test func clearDoneEmptiesOnlyTheDoneColumn() {
    var board = MenuBoardDocument()
    board.addCard("Todo")
    board.addCard("Doing", column: .doing)
    board.addCard("Done 1", column: .done)
    board.addCard("Done 2", column: .done)
    board.clearDone()
    #expect(board.listCards().map(\.title) == ["Todo", "Doing"])
}

@Test func searchMatchesTitleOrDescriptionIgnoringCase() {
    var board = MenuBoardDocument()
    board.addCard("Fix LOGIN bug")
    let described = board.addCard("Refactor")
    board.setCardDescription(described.id, "touches the login flow")
    board.addCard("Unrelated")
    #expect(board.listCards(query: "login").map(\.title) == ["Fix LOGIN bug", "Refactor"])
    #expect(board.listCards(query: "").count == 3)
}
