import Foundation
import Testing
import ToolsCore

private func styled(_ text: String) -> Set<MarkdownStyle> { Set(markdownStyles(text)) }
private func range(_ location: Int, _ length: Int) -> NSRange { NSRange(location: location, length: length) }

@Test func headingsOfEachLevelStyleTheLineAndDimTheMarker() {
    #expect(styled("# Title") == [
        MarkdownStyle(.heading(1), range(0, 7)),
        MarkdownStyle(.syntax, range(0, 2)),
    ])
    #expect(styled("intro\n### Three") == [
        MarkdownStyle(.heading(3), range(6, 9)),
        MarkdownStyle(.syntax, range(6, 4)),
    ])
    #expect(styled("###### Six").contains(MarkdownStyle(.heading(6), range(0, 10))))
    #expect(styled("####### Seven").isEmpty)
    #expect(styled("#hashtag").isEmpty)
}

@Test func boldAndItalicStyleTheSpanAndDimTheMarkers() {
    #expect(styled("a **b** c") == [
        MarkdownStyle(.bold, range(2, 5)),
        MarkdownStyle(.syntax, range(2, 2)),
        MarkdownStyle(.syntax, range(5, 2)),
    ])
    #expect(styled("__b__") == [
        MarkdownStyle(.bold, range(0, 5)),
        MarkdownStyle(.syntax, range(0, 2)),
        MarkdownStyle(.syntax, range(3, 2)),
    ])
    #expect(styled("an *it* and _too_") == [
        MarkdownStyle(.italic, range(3, 4)),
        MarkdownStyle(.syntax, range(3, 1)),
        MarkdownStyle(.syntax, range(6, 1)),
        MarkdownStyle(.italic, range(12, 5)),
        MarkdownStyle(.syntax, range(12, 1)),
        MarkdownStyle(.syntax, range(16, 1)),
    ])
    #expect(styled("snake_case_name and 2 * 3 * 4").isEmpty)
}

@Test func inlineCodeStylesTheSpanAndKeepsEmphasisInsideLiteral() {
    #expect(styled("run `**x**` now") == [
        MarkdownStyle(.inlineCode, range(4, 7)),
        MarkdownStyle(.syntax, range(4, 1)),
        MarkdownStyle(.syntax, range(10, 1)),
    ])
}

@Test func fencedCodeBlockStylesEveryLineAndDimsTheFences() {
    #expect(styled("```swift\n# not a heading\n```\nafter") == [
        MarkdownStyle(.codeBlock, range(0, 8)),
        MarkdownStyle(.syntax, range(0, 8)),
        MarkdownStyle(.codeBlock, range(9, 15)),
        MarkdownStyle(.codeBlock, range(25, 3)),
        MarkdownStyle(.syntax, range(25, 3)),
    ])
}

@Test func listMarkersAreStyledButAreNotSyntax() {
    // The editor dims them like syntax; they aren't `.syntax`, so copying a Doc keeps them.
    #expect(styled("- one\n  * two\n3. three") == [
        MarkdownStyle(.listMarker, range(0, 1)),
        MarkdownStyle(.listMarker, range(8, 1)),
        MarkdownStyle(.listMarker, range(14, 2)),
    ])
}

@Test func plainTextIsUnstyled() {
    #expect(styled("Just a sentence.\n\nAnother one, with 3 - 2 = 1.").isEmpty)
    #expect(styled("").isEmpty)
}

@Test func rangesAreUTF16OffsetsWithNonASCIIText() {
    // "café 🎉 " is 7 Characters but 8 UTF-16 code units: the emoji takes two.
    #expect(styled("café 🎉 **olá**") == [
        MarkdownStyle(.bold, range(8, 7)),
        MarkdownStyle(.syntax, range(8, 2)),
        MarkdownStyle(.syntax, range(13, 2)),
    ])
    #expect(styled("🎉\n## Ação") == [
        MarkdownStyle(.heading(2), range(3, 7)),
        MarkdownStyle(.syntax, range(3, 3)),
    ])
}
