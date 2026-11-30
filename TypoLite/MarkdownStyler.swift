import AppKit

final class MarkdownStyler {
    var isSourceMode: Bool = false
    var isFocusMode: Bool = false

    private static let codeCommentRegex = try! NSRegularExpression(pattern: #"(//.*$|#.*$|--.*$)"#, options: [.anchorsMatchLines])
    private static let codeStringRegex = try! NSRegularExpression(pattern: #"("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')"#)
    private static let codeKeywordRegex = try! NSRegularExpression(pattern: #"\b(func|let|var|const|class|struct|enum|protocol|extension|import|return|if|else|guard|switch|case|default|for|while|in|try|catch|throw|async|await|def|from|as|with|yield|true|false|nil|null|None|public|private|internal|static|final|override|self|super|function|export|interface|type|new)\b"#)
    private static let codeNumberRegex = try! NSRegularExpression(pattern: #"\b\d+(?:\.\d+)?\b"#)

    func style(
        textStorage: NSTextStorage,
        parsed: ParsedDocument,
        selectedRange: NSRange,
        theme: EditorTheme,
        fontSizeOffset: CGFloat
    ) {
        let fullLength = textStorage.length
        guard fullLength > 0 else { return }

        let baseSize = max(11, theme.baseFontSize + fontSizeOffset)
        let fullRange = NSRange(location: 0, length: fullLength)

        textStorage.beginEditing()
        defer { textStorage.endEditing() }

        if isSourceMode {
            applySourceMode(textStorage: textStorage, parsed: parsed, theme: theme, baseSize: baseSize, fullRange: fullRange)
            return
        }

        // 1. Reset base body attributes across the document
        let bodyFont = theme.bodyFont(size: baseSize)
        let baseParagraph = makeParagraphStyle(lineHeightMultiple: 1.55, paragraphSpacing: 8)
        textStorage.setAttributes([
            .font: bodyFont,
            .foregroundColor: theme.textColor,
            .paragraphStyle: baseParagraph
        ], range: fullRange)

        let hiddenAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 0.01),
            .foregroundColor: NSColor.clear,
            .typoraHiddenSyntax: true
        ]

        let revealedSyntaxAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: theme.syntaxColor
        ]

        // 2. Style block elements line-by-line
        let activeLineIndex = findActiveLineIndex(in: parsed.lines, cursor: selectedRange.location)

        for (index, line) in parsed.lines.enumerated() {
            let lineRange = clamped(line.lineRange, maxLength: fullLength)
            let fullLineRange = clamped(line.fullRange, maxLength: fullLength)
            let cursorOnLine = intersectsCursor(lineRange, selection: selectedRange)

            switch line.kind {
            case .paragraph:
                break

            case .heading(let level, let markerRange):
                let headingFont = theme.headingFont(level: level, sizeOffset: fontSizeOffset)
                let spacingBefore: CGFloat = (index == 0) ? 4 : (level == 1 ? 22 : level == 2 ? 18 : 14)
                let spacingAfter: CGFloat = level <= 2 ? 10 : 6
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.25,
                    paragraphSpacing: spacingAfter,
                    paragraphSpacingBefore: spacingBefore
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .font: headingFont,
                        .foregroundColor: theme.headingColor,
                        .paragraphStyle: pStyle
                    ], range: fullLineRange)
                }
                let safeMarker = clamped(markerRange, maxLength: fullLength)
                if safeMarker.length > 0 {
                    if cursorOnLine {
                        textStorage.addAttributes([
                            .font: theme.monoFont(size: max(12, headingFont.pointSize * 0.65)),
                            .foregroundColor: theme.syntaxColor
                        ], range: safeMarker)
                    } else {
                        textStorage.addAttributes(hiddenAttrs, range: safeMarker)
                    }
                }

            case .blockquote(let markerRange):
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.55,
                    paragraphSpacing: 6,
                    firstLineHeadIndent: 20,
                    headIndent: 20
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .font: theme.bodyFont(size: baseSize, italic: true),
                        .foregroundColor: theme.blockquoteTextColor,
                        .paragraphStyle: pStyle,
                        .typoraBlockquote: true
                    ], range: fullLineRange)
                }
                let safeMarker = clamped(markerRange, maxLength: fullLength)
                if safeMarker.length > 0 {
                    if cursorOnLine {
                        textStorage.addAttributes([
                            .font: theme.monoFont(size: max(11, baseSize - 1)),
                            .foregroundColor: theme.syntaxColor
                        ], range: safeMarker)
                    } else {
                        textStorage.addAttributes(hiddenAttrs, range: safeMarker)
                    }
                }

            case .bulletList(let indentLevel, let markerRange):
                let indent = CGFloat(indentLevel) * 22 + 22
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.5,
                    paragraphSpacing: 4,
                    firstLineHeadIndent: indent,
                    headIndent: indent
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .paragraphStyle: pStyle,
                        .typoraBulletLevel: indentLevel
                    ], range: fullLineRange)
                }
                let safeMarker = clamped(markerRange, maxLength: fullLength)
                if safeMarker.length > 0 {
                    if cursorOnLine {
                        textStorage.addAttributes([
                            .font: theme.monoFont(size: max(11, baseSize - 1)),
                            .foregroundColor: theme.accentColor
                        ], range: safeMarker)
                    } else {
                        textStorage.addAttributes(hiddenAttrs, range: safeMarker)
                    }
                }

            case .orderedList(let indentLevel, let markerRange):
                let indent = CGFloat(indentLevel) * 22 + 24
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.5,
                    paragraphSpacing: 4,
                    firstLineHeadIndent: CGFloat(indentLevel) * 22 + 6,
                    headIndent: indent
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttribute(.paragraphStyle, value: pStyle, range: fullLineRange)
                }
                let safeMarker = clamped(markerRange, maxLength: fullLength)
                if safeMarker.length > 0 {
                    textStorage.addAttributes([
                        .font: theme.bodyFont(size: baseSize, weight: .medium),
                        .foregroundColor: theme.mutedTextColor
                    ], range: safeMarker)
                }

            case .taskList(let indentLevel, let checked, let markerRange, let boxRange):
                let indent = CGFloat(indentLevel) * 22 + 26
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.5,
                    paragraphSpacing: 5,
                    firstLineHeadIndent: indent,
                    headIndent: indent
                )
                if fullLineRange.length > 0 {
                    var attrs: [NSAttributedString.Key: Any] = [
                        .paragraphStyle: pStyle,
                        .typoraCheckboxState: checked ? 1 : 0,
                        .typoraCheckboxBoxRange: NSValue(range: boxRange),
                        .typoraBulletLevel: indentLevel
                    ]
                    if checked {
                        attrs[.foregroundColor] = theme.mutedTextColor
                        attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                        attrs[.strikethroughColor] = theme.mutedTextColor
                    }
                    textStorage.addAttributes(attrs, range: fullLineRange)
                }
                let safeMarker = clamped(markerRange, maxLength: fullLength)
                if safeMarker.length > 0 {
                    if cursorOnLine {
                        textStorage.addAttributes([
                            .font: theme.monoFont(size: max(11, baseSize - 1)),
                            .foregroundColor: checked ? theme.accentColor : theme.syntaxColor,
                            .strikethroughStyle: 0
                        ], range: safeMarker)
                    } else {
                        textStorage.addAttributes(hiddenAttrs, range: safeMarker)
                        textStorage.addAttribute(.strikethroughStyle, value: 0, range: safeMarker)
                    }
                }

            case .horizontalRule:
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.4,
                    paragraphSpacing: 12,
                    paragraphSpacingBefore: 12
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .paragraphStyle: pStyle,
                        .typoraHorizontalRule: true
                    ], range: fullLineRange)
                }
                if lineRange.length > 0 {
                    if cursorOnLine {
                        textStorage.addAttributes([
                            .font: theme.monoFont(size: max(11, baseSize - 1)),
                            .foregroundColor: theme.syntaxColor
                        ], range: lineRange)
                    } else {
                        textStorage.addAttributes(hiddenAttrs, range: lineRange)
                    }
                }

            case .codeFenceOpen(let language, let blockIndex):
                let blockRange = parsed.codeBlockRanges[blockIndex] ?? lineRange
                let cursorInBlock = intersectsCursor(blockRange, selection: selectedRange)
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.35,
                    paragraphSpacing: 2,
                    paragraphSpacingBefore: 10,
                    firstLineHeadIndent: 14,
                    headIndent: 14
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .font: theme.monoFont(size: max(11, baseSize - 3.5)),
                        .foregroundColor: cursorInBlock ? theme.syntaxColor : theme.mutedTextColor.withAlphaComponent(language.isEmpty ? 0.35 : 0.75),
                        .paragraphStyle: pStyle,
                        .typoraCodeBlock: true
                    ], range: fullLineRange)
                }

            case .codeFenceClose(let blockIndex):
                let blockRange = parsed.codeBlockRanges[blockIndex] ?? lineRange
                let cursorInBlock = intersectsCursor(blockRange, selection: selectedRange)
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.25,
                    paragraphSpacing: 12,
                    firstLineHeadIndent: 14,
                    headIndent: 14
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .font: theme.monoFont(size: max(11, baseSize - 3.5)),
                        .foregroundColor: cursorInBlock ? theme.syntaxColor : theme.mutedTextColor.withAlphaComponent(0.25),
                        .paragraphStyle: pStyle,
                        .typoraCodeBlock: true
                    ], range: fullLineRange)
                }

            case .codeBlockContent(_, _):
                let codeFont = theme.monoFont(size: max(11.5, baseSize - 2))
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.42,
                    paragraphSpacing: 0,
                    firstLineHeadIndent: 14,
                    headIndent: 14
                )
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .font: codeFont,
                        .foregroundColor: theme.codeTextColor,
                        .paragraphStyle: pStyle,
                        .typoraCodeBlock: true
                    ], range: fullLineRange)
                }
                if lineRange.length > 0 {
                    highlightCodeSyntax(in: textStorage, range: lineRange, theme: theme)
                }

            case .tableRow(let isHeader, let isSeparator):
                let pStyle = makeParagraphStyle(
                    lineHeightMultiple: 1.45,
                    paragraphSpacing: 2,
                    firstLineHeadIndent: 8,
                    headIndent: 8
                )
                let font = isHeader
                    ? NSFontManager.shared.convert(theme.monoFont(size: max(12, baseSize - 2)), toHaveTrait: .boldFontMask)
                    : theme.monoFont(size: max(12, baseSize - 2))
                if fullLineRange.length > 0 {
                    textStorage.addAttributes([
                        .font: font,
                        .foregroundColor: isSeparator ? theme.syntaxColor : theme.textColor,
                        .paragraphStyle: pStyle,
                        .typoraTableRow: isHeader ? 2 : (isSeparator ? 1 : 0)
                    ], range: fullLineRange)
                }
            }
        }

        // 3. Style inline spans
        for span in parsed.inlineSpans {
            let fullSpan = clamped(span.fullRange, maxLength: fullLength)
            let content = clamped(span.contentRange, maxLength: fullLength)
            guard fullSpan.length > 0 else { continue }

            let cursorInSpan = intersectsCursor(fullSpan, selection: selectedRange)

            switch span.kind {
            case .boldItalic:
                applyFontTrait(textStorage: textStorage, range: content, bold: true, italic: true, theme: theme)
            case .bold:
                applyFontTrait(textStorage: textStorage, range: content, bold: true, italic: false, theme: theme)
            case .italic:
                applyFontTrait(textStorage: textStorage, range: content, bold: false, italic: true, theme: theme)
            case .strikethrough:
                textStorage.addAttributes([
                    .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                    .strikethroughColor: theme.mutedTextColor,
                    .foregroundColor: theme.mutedTextColor
                ], range: content)
            case .inlineCode:
                let currentFont = (textStorage.attribute(.font, at: content.location, effectiveRange: nil) as? NSFont) ?? bodyFont
                let codeSize = max(11, currentFont.pointSize * 0.88)
                textStorage.addAttributes([
                    .font: theme.monoFont(size: codeSize),
                    .foregroundColor: theme.codeTextColor,
                    .typoraInlineCode: true
                ], range: content)
            case .link(let url):
                textStorage.addAttributes([
                    .foregroundColor: theme.linkColor,
                    .underlineStyle: NSUnderlineStyle.single.rawValue,
                    .underlineColor: theme.linkColor.withAlphaComponent(0.45),
                    .typoraLinkURL: url
                ], range: content)
            case .image(_, let url):
                textStorage.addAttributes([
                    .foregroundColor: theme.accentColor,
                    .typoraLinkURL: url
                ], range: content)
            }

            for hidden in span.hiddenRanges {
                let safeHidden = clamped(hidden, maxLength: fullLength)
                guard safeHidden.length > 0 else { continue }
                if cursorInSpan {
                    textStorage.addAttributes(revealedSyntaxAttrs, range: safeHidden)
                } else {
                    textStorage.addAttributes(hiddenAttrs, range: safeHidden)
                }
            }
        }

        // 4. Focus Mode: dim all non-active lines
        if isFocusMode, let activeIdx = activeLineIndex {
            let activeRange = focusBlockRange(around: activeIdx, in: parsed.lines)
            for (idx, line) in parsed.lines.enumerated() {
                if activeRange.contains(idx) { continue }
                let safeRange = clamped(line.lineRange, maxLength: fullLength)
                guard safeRange.length > 0 else { continue }
                textStorage.enumerateAttribute(.foregroundColor, in: safeRange, options: []) { value, subrange, _ in
                    if let color = value as? NSColor, color != .clear {
                        textStorage.addAttribute(.foregroundColor, value: color.withAlphaComponent(0.24), range: subrange)
                    }
                }
            }
        }
    }

    func typingAttributes(
        for parsed: ParsedDocument,
        at cursorLocation: Int,
        theme: EditorTheme,
        fontSizeOffset: CGFloat
    ) -> [NSAttributedString.Key: Any] {
        let baseSize = max(11, theme.baseFontSize + fontSizeOffset)
        if isSourceMode {
            return [
                .font: theme.monoFont(size: max(11.5, baseSize - 1.5)),
                .foregroundColor: theme.textColor,
                .paragraphStyle: makeParagraphStyle(lineHeightMultiple: 1.5, paragraphSpacing: 0)
            ]
        }

        if let idx = findActiveLineIndex(in: parsed.lines, cursor: cursorLocation) {
            let line = parsed.lines[idx]
            switch line.kind {
            case .heading(let level, _):
                return [
                    .font: theme.headingFont(level: level, sizeOffset: fontSizeOffset),
                    .foregroundColor: theme.headingColor,
                    .paragraphStyle: makeParagraphStyle(lineHeightMultiple: 1.25, paragraphSpacing: level <= 2 ? 10 : 6)
                ]
            case .codeBlockContent, .codeFenceOpen, .codeFenceClose:
                return [
                    .font: theme.monoFont(size: max(11.5, baseSize - 2)),
                    .foregroundColor: theme.codeTextColor,
                    .paragraphStyle: makeParagraphStyle(lineHeightMultiple: 1.42, paragraphSpacing: 0, firstLineHeadIndent: 14, headIndent: 14)
                ]
            case .blockquote:
                return [
                    .font: theme.bodyFont(size: baseSize, italic: true),
                    .foregroundColor: theme.blockquoteTextColor,
                    .paragraphStyle: makeParagraphStyle(lineHeightMultiple: 1.55, paragraphSpacing: 6, firstLineHeadIndent: 20, headIndent: 20)
                ]
            default:
                break
            }
        }

        return [
            .font: theme.bodyFont(size: baseSize),
            .foregroundColor: theme.textColor,
            .paragraphStyle: makeParagraphStyle(lineHeightMultiple: 1.55, paragraphSpacing: 8)
        ]
    }

    // MARK: - Helpers

    private func applySourceMode(
        textStorage: NSTextStorage,
        parsed: ParsedDocument,
        theme: EditorTheme,
        baseSize: CGFloat,
        fullRange: NSRange
    ) {
        let mono = theme.monoFont(size: max(11.5, baseSize - 1.5))
        let boldMono = NSFontManager.shared.convert(mono, toHaveTrait: .boldFontMask)
        let pStyle = makeParagraphStyle(lineHeightMultiple: 1.52, paragraphSpacing: 0)
        textStorage.setAttributes([
            .font: mono,
            .foregroundColor: theme.textColor,
            .paragraphStyle: pStyle
        ], range: fullRange)

        let maxLen = textStorage.length
        for line in parsed.lines {
            let r = clamped(line.lineRange, maxLength: maxLen)
            guard r.length > 0 else { continue }
            switch line.kind {
            case .heading(_, let marker):
                textStorage.addAttributes([.font: boldMono, .foregroundColor: theme.headingColor], range: r)
                textStorage.addAttribute(.foregroundColor, value: theme.accentColor, range: clamped(marker, maxLength: maxLen))
            case .blockquote(let marker):
                textStorage.addAttribute(.foregroundColor, value: theme.blockquoteTextColor, range: r)
                textStorage.addAttribute(.foregroundColor, value: theme.accentColor, range: clamped(marker, maxLength: maxLen))
            case .bulletList(_, let marker), .orderedList(_, let marker):
                textStorage.addAttribute(.foregroundColor, value: theme.accentColor, range: clamped(marker, maxLength: maxLen))
            case .taskList(_, _, let marker, _):
                textStorage.addAttribute(.foregroundColor, value: theme.accentColor, range: clamped(marker, maxLength: maxLen))
            case .codeFenceOpen, .codeFenceClose:
                textStorage.addAttribute(.foregroundColor, value: theme.accentColor, range: r)
            case .codeBlockContent:
                textStorage.addAttribute(.foregroundColor, value: theme.codeTextColor, range: r)
                highlightCodeSyntax(in: textStorage, range: r, theme: theme)
            case .horizontalRule:
                textStorage.addAttribute(.foregroundColor, value: theme.syntaxColor, range: r)
            case .tableRow, .paragraph:
                break
            }
        }

        for span in parsed.inlineSpans {
            let content = clamped(span.contentRange, maxLength: maxLen)
            switch span.kind {
            case .bold, .boldItalic:
                textStorage.addAttribute(.font, value: boldMono, range: content)
            case .link:
                textStorage.addAttribute(.foregroundColor, value: theme.linkColor, range: content)
            case .inlineCode:
                textStorage.addAttribute(.foregroundColor, value: theme.codeKeywordColor, range: content)
            default:
                break
            }
            for hidden in span.hiddenRanges {
                textStorage.addAttribute(.foregroundColor, value: theme.syntaxColor, range: clamped(hidden, maxLength: maxLen))
            }
        }
    }

    private func highlightCodeSyntax(in textStorage: NSTextStorage, range: NSRange, theme: EditorTheme) {
        let string = textStorage.string
        for match in Self.codeKeywordRegex.matches(in: string, range: range) {
            textStorage.addAttribute(.foregroundColor, value: theme.codeKeywordColor, range: match.range)
        }
        for match in Self.codeNumberRegex.matches(in: string, range: range) {
            textStorage.addAttribute(.foregroundColor, value: theme.codeNumberColor, range: match.range)
        }
        for match in Self.codeStringRegex.matches(in: string, range: range) {
            textStorage.addAttribute(.foregroundColor, value: theme.codeStringColor, range: match.range)
        }
        for match in Self.codeCommentRegex.matches(in: string, range: range) {
            textStorage.addAttribute(.foregroundColor, value: theme.codeCommentColor, range: match.range)
        }
    }

    private func applyFontTrait(
        textStorage: NSTextStorage,
        range: NSRange,
        bold: Bool,
        italic: Bool,
        theme: EditorTheme
    ) {
        guard range.length > 0 else { return }
        textStorage.enumerateAttribute(.font, in: range, options: []) { value, subrange, _ in
            guard let existing = value as? NSFont, existing.pointSize > 1 else { return }
            var converted = existing
            if bold {
                converted = NSFontManager.shared.convert(converted, toHaveTrait: .boldFontMask)
            }
            if italic {
                converted = NSFontManager.shared.convert(converted, toHaveTrait: .italicFontMask)
            }
            textStorage.addAttribute(.font, value: converted, range: subrange)
        }
    }

    private func intersectsCursor(_ range: NSRange, selection: NSRange) -> Bool {
        let selStart = selection.location
        let selEnd = NSMaxRange(selection)
        let rangeStart = range.location
        let rangeEnd = NSMaxRange(range)
        return selStart <= rangeEnd && selEnd >= rangeStart
    }

    private func findActiveLineIndex(in lines: [ParsedLine], cursor: Int) -> Int? {
        for (i, line) in lines.enumerated() {
            if cursor >= line.lineRange.location && cursor <= NSMaxRange(line.lineRange) {
                return i
            }
        }
        return lines.isEmpty ? nil : lines.count - 1
    }

    private func focusBlockRange(around index: Int, in lines: [ParsedLine]) -> ClosedRange<Int> {
        guard index >= 0 && index < lines.count else { return 0...0 }
        // Keep an entire fenced code block lit if cursor is inside it
        switch lines[index].kind {
        case .codeFenceOpen(_, let blockId), .codeFenceClose(let blockId), .codeBlockContent(_, let blockId):
            var low = index
            var high = index
            while low > 0 {
                if codeBlockId(of: lines[low - 1].kind) == blockId { low -= 1 } else { break }
            }
            while high + 1 < lines.count {
                if codeBlockId(of: lines[high + 1].kind) == blockId { high += 1 } else { break }
            }
            return low...high
        default:
            return index...index
        }
    }

    private func codeBlockId(of kind: BlockKind) -> Int? {
        switch kind {
        case .codeFenceOpen(_, let id), .codeFenceClose(let id), .codeBlockContent(_, let id):
            return id
        default:
            return nil
        }
    }

    private func makeParagraphStyle(
        lineHeightMultiple: CGFloat,
        paragraphSpacing: CGFloat,
        paragraphSpacingBefore: CGFloat = 0,
        firstLineHeadIndent: CGFloat = 0,
        headIndent: CGFloat = 0
    ) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = lineHeightMultiple
        style.paragraphSpacing = paragraphSpacing
        style.paragraphSpacingBefore = paragraphSpacingBefore
        style.firstLineHeadIndent = firstLineHeadIndent
        style.headIndent = headIndent
        return style
    }

    private func clamped(_ range: NSRange, maxLength: Int) -> NSRange {
        let loc = max(0, min(range.location, maxLength))
        let len = max(0, min(range.length, maxLength - loc))
        return NSRange(location: loc, length: len)
    }
}
