import AppKit
import SwiftUI
import ToolsCore

/// An editable Doc body that styles its Markdown as you type. The text stays plain Markdown:
/// styling is re-applied as attributes on the text storage after each change, never by replacing the string,
/// so the cursor, undo and input methods are left alone. (SwiftUI's TextEditor would have to rewrite its
/// AttributedString binding on every keystroke to restyle it.)
struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    var focused = false

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        scrollView.drawsBackground = false
        let textView = scrollView.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.insertionPointColor = NSColor(Theme.accent)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.textContainerInset = NSSize(width: 0, height: 4)
        textView.string = text
        Self.style(textView)
        if focused { DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) } }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        let textView = scrollView.documentView as! NSTextView
        // Only outside changes differ here; the user's own typing already matches.
        if textView.string != text {
            textView.string = text
            Self.style(textView)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
            // Restyling mid-composition would strip the input method's marked-text underline.
            if !textView.hasMarkedText() { MarkdownEditor.style(textView) }
        }
    }

    private static let bodyFont = NSFont.systemFont(ofSize: 14)
    private static let codeFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
    private static let headingSizes: [CGFloat] = [24, 20, 17, 15, 14, 14]

    static func style(_ textView: NSTextView) {
        guard let storage = textView.textStorage else { return }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 3
        let base: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: NSColor(Theme.text), .paragraphStyle: paragraph]
        textView.typingAttributes = base
        storage.beginEditing()
        apply(base, to: storage)
        storage.endEditing()
    }

    /// Rich text for the pasteboard: the same styling, without the app's colors or the Markdown syntax characters.
    static func richText(_ markdown: String) -> Data? {
        let text = NSMutableAttributedString(string: markdown)
        apply([.font: bodyFont], to: text)
        let syntax = Set(markdownStyles(markdown).filter { $0.kind == .syntax }.map(\.range)).sorted { $0.location > $1.location }
        var end = Int.max
        for range in syntax where NSMaxRange(range) <= end {
            text.deleteCharacters(in: range)
            end = range.location
        }
        let whole = NSRange(location: 0, length: text.length)
        text.removeAttribute(.backgroundColor, range: whole)
        text.removeAttribute(.foregroundColor, range: whole)
        return text.rtf(from: whole, documentAttributes: [:])
    }

    private static func apply(_ base: [NSAttributedString.Key: Any], to storage: NSMutableAttributedString) {
        storage.setAttributes(base, range: NSRange(location: 0, length: storage.length))
        // Ranges are UTF-16 offsets, the same units as NSTextStorage.
        for style in markdownStyles(storage.string) {
            let range = style.range
            switch style.kind {
            case .heading(let level):
                storage.addAttribute(.font, value: NSFont.systemFont(ofSize: headingSizes[level - 1], weight: .bold), range: range)
            case .bold, .italic:
                let trait: NSFontTraitMask = style.kind == .bold ? .boldFontMask : .italicFontMask
                storage.enumerateAttribute(.font, in: range) { font, subrange, _ in
                    guard let font = font as? NSFont else { return }
                    storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: subrange)
                }
            case .inlineCode, .codeBlock:
                storage.addAttributes([.font: codeFont, .backgroundColor: NSColor(Theme.surfaceRaised)], range: range)
            case .listMarker:
                storage.addAttribute(.foregroundColor, value: NSColor(Theme.accent), range: range)
            case .syntax:
                storage.addAttribute(.foregroundColor, value: NSColor(Theme.secondaryText), range: range)
            }
        }
    }
}
