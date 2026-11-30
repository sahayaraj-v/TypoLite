import AppKit

extension NSAttributedString.Key {
    static let typoraBlockquote = NSAttributedString.Key("TypoLite.Blockquote")
    static let typoraCodeBlock = NSAttributedString.Key("TypoLite.CodeBlock")
    static let typoraInlineCode = NSAttributedString.Key("TypoLite.InlineCode")
    static let typoraHorizontalRule = NSAttributedString.Key("TypoLite.HorizontalRule")
    static let typoraCheckboxState = NSAttributedString.Key("TypoLite.CheckboxState")
    static let typoraCheckboxBoxRange = NSAttributedString.Key("TypoLite.CheckboxBoxRange")
    static let typoraBulletLevel = NSAttributedString.Key("TypoLite.BulletLevel")
    static let typoraLinkURL = NSAttributedString.Key("TypoLite.LinkURL")
    static let typoraHiddenSyntax = NSAttributedString.Key("TypoLite.HiddenSyntax")
    static let typoraTableRow = NSAttributedString.Key("TypoLite.TableRow")
}

struct HeadingItem: Equatable {
    let level: Int
    let title: String
    let range: NSRange
}

enum BlockKind {
    case paragraph
    case heading(level: Int, markerRange: NSRange)
    case blockquote(markerRange: NSRange)
    case bulletList(indentLevel: Int, markerRange: NSRange)
    case orderedList(indentLevel: Int, markerRange: NSRange)
    case taskList(indentLevel: Int, checked: Bool, markerRange: NSRange, boxRange: NSRange)
    case horizontalRule
    case codeFenceOpen(language: String, blockIndex: Int)
    case codeFenceClose(blockIndex: Int)
    case codeBlockContent(language: String, blockIndex: Int)
    case tableRow(isHeader: Bool, isSeparator: Bool)
}

struct ParsedLine {
    let lineRange: NSRange
    let fullRange: NSRange
    let kind: BlockKind
}

enum InlineKind {
    case boldItalic
    case bold
    case italic
    case strikethrough
    case inlineCode
    case link(url: String)
    case image(alt: String, url: String)
}

struct InlineSpan {
    let kind: InlineKind
    let fullRange: NSRange
    let contentRange: NSRange
    let hiddenRanges: [NSRange]
}

struct ParsedDocument {
    let lines: [ParsedLine]
    let inlineSpans: [InlineSpan]
    let headings: [HeadingItem]
    let codeBlockRanges: [Int: NSRange]
    let wordCount: Int
    let characterCount: Int
    let readingMinutes: Int

    static let empty = ParsedDocument(
        lines: [],
        inlineSpans: [],
        headings: [],
        codeBlockRanges: [:],
        wordCount: 0,
        characterCount: 0,
        readingMinutes: 0
    )
}
