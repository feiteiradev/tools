import Foundation

/// One styled stretch of a Doc body. `range` is in UTF-16 code units (NSString / NSTextView offsets),
/// not Characters, so it can be applied to the editor's text storage as is.
public struct MarkdownStyle: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case heading(Int)
        case bold
        case italic
        case inlineCode
        case codeBlock
        /// Dimmed like `syntax`, but kept apart from it so a copied Doc keeps its list markers.
        case listMarker
        /// Markdown syntax characters (`#`, `**`, backticks, fences) that stay visible but dimmed.
        case syntax
    }

    public let kind: Kind
    public let range: NSRange

    public init(_ kind: Kind, _ range: NSRange) {
        self.kind = kind
        self.range = range
    }
}

private func regex(_ pattern: String) -> NSRegularExpression {
    try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
}

nonisolated(unsafe) private let headingPattern = regex(#"^(#{1,6})[ \t]+.*$"#)
nonisolated(unsafe) private let listPattern = regex(#"^[ \t]*([-*+]|\d+[.)])[ \t]"#)
nonisolated(unsafe) private let inlineCodePattern = regex(#"`[^`\n]+`"#)
nonisolated(unsafe) private let boldPattern = regex(#"(\*\*|__)(?=\S)[^\n]+?(?<=\S)\1"#)
nonisolated(unsafe) private let italicPattern = regex(#"(?<![*\w])([*_])(?![\s*_])[^\n]+?(?<![\s*_])\1(?![*\w])"#)

/// Maps Markdown text to the ranges the Doc editor styles. The text itself is never changed.
public func markdownStyles(_ text: String) -> [MarkdownStyle] {
    let string = text as NSString
    var styles: [MarkdownStyle] = []
    var inFence = false
    string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: [.byLines, .substringNotRequired]) { _, line, _, _ in
        let content = string.substring(with: line)
        if content.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
            inFence.toggle()
            styles += [MarkdownStyle(.codeBlock, line), MarkdownStyle(.syntax, line)]
            return
        }
        if inFence {
            styles.append(MarkdownStyle(.codeBlock, line))
            return
        }
        styles += lineStyles(string, line)
    }
    return styles
}

private func lineStyles(_ string: NSString, _ line: NSRange) -> [MarkdownStyle] {
    var styles: [MarkdownStyle] = []
    if let match = headingPattern.firstMatch(in: string as String, range: line) {
        let marker = match.range(at: 1)
        styles += [
            MarkdownStyle(.heading(marker.length), match.range),
            MarkdownStyle(.syntax, NSRange(location: marker.location, length: marker.length + 1)),
        ]
    } else if let match = listPattern.firstMatch(in: string as String, range: line) {
        styles.append(MarkdownStyle(.listMarker, match.range(at: 1)))
    }

    let codeSpans = inlineCodePattern.matches(in: string as String, range: line).map(\.range)
    for span in codeSpans {
        styles += [
            MarkdownStyle(.inlineCode, span),
            MarkdownStyle(.syntax, NSRange(location: span.location, length: 1)),
            MarkdownStyle(.syntax, NSRange(location: NSMaxRange(span) - 1, length: 1)),
        ]
    }
    // Emphasis inside an inline code span is literal text.
    func outsideCode(_ range: NSRange) -> Bool { !codeSpans.contains { NSIntersectionRange($0, range).length > 0 } }
    for (pattern, kind, width) in [(boldPattern, MarkdownStyle.Kind.bold, 2), (italicPattern, .italic, 1)] {
        for match in pattern.matches(in: string as String, range: line) where outsideCode(match.range) {
            styles += [
                MarkdownStyle(kind, match.range),
                MarkdownStyle(.syntax, NSRange(location: match.range.location, length: width)),
                MarkdownStyle(.syntax, NSRange(location: NSMaxRange(match.range) - width, length: width)),
            ]
        }
    }
    return styles
}
