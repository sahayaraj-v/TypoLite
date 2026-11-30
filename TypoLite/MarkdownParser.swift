import Foundation

final class MarkdownParser {
    private static let fenceRegex = try! NSRegularExpression(pattern: #"^[ \t]*(`{3,}|~{3,})[ \t]*([^\s`~]*).*$"#)
    private static let headingRegex = try! NSRegularExpression(pattern: #"^(#{1,6}[ \t]+)(.*)$"#)
    private static let hrRegex = try! NSRegularExpression(pattern: #"^[ \t]*(?:(-[ \t]*){3,}|(\*[ \t]*){3,}|(_[ \t]*){3,})$"#)
    private static let taskListRegex = try! NSRegularExpression(pattern: #"^([ \t]*)([-*+][ \t]+(\[([ xX])\])[ \t]+)"#)
    private static let bulletListRegex = try! NSRegularExpression(pattern: #"^([ \t]*)([-*+][ \t]+)"#)
    private static let orderedListRegex = try! NSRegularExpression(pattern: #"^([ \t]*)(\d+\.[ \t]+)"#)
    private static let blockquoteRegex = try! NSRegularExpression(pattern: #"^([ \t]*(?:>[ \t]?)+)"#)
    private static let tableSeparatorRegex = try! NSRegularExpression(pattern: #"^[ \t]*\|?[ \t]*:?-{2,}:?[ \t]*(?:\|[ \t]*:?-{2,}:?[ \t]*)+\|?[ \t]*$"#)

    private static let inlineCodeRegex = try! NSRegularExpression(pattern: #"(`+)([^`\n]+?)\1"#)
    private static let imageRegex = try! NSRegularExpression(pattern: #"!\[([^\]]*)\]\(([^)\n]+)\)"#)
    private static let linkRegex = try! NSRegularExpression(pattern: #"(?<!!)\[([^\]]+)\]\(([^)\n]+)\)"#)
    private static let boldItalicRegex = try! NSRegularExpression(pattern: #"(\*\*\*|___)(?=\S)(.+?)(?<=\S)\1"#)
    private static let boldRegex = try! NSRegularExpression(pattern: #"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let strikeRegex = try! NSRegularExpression(pattern: #"(~~)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italicStarRegex = try! NSRegularExpression(pattern: #"(?<!\*)(\*)(?!\s|\*)([^*]+?)(?<!\s|\*)\1(?!\*)"#)
    private static let italicUnderscoreRegex = try! NSRegularExpression(pattern: #"(?<![\w_])(_)(?!\s|_)([^_]+?)(?<!\s|_)\1(?![\w_])"#)

    static func parse(_ text: String) -> ParsedDocument {
        let nsText = text as NSString
        let totalLength = nsText.length
        if totalLength == 0 {
            return .empty
        }

        var rawLines: [(lineRange: NSRange, fullRange: NSRange, text: String)] = []
        var position = 0
        while position < totalLength {
            var lineStart = 0
            var lineEnd = 0
            var contentsEnd = 0
            nsText.getLineStart(&lineStart, end: &lineEnd, contentsEnd: &contentsEnd, for: NSRange(location: position, length: 0))
            let lineRange = NSRange(location: lineStart, length: contentsEnd - lineStart)
            let fullRange = NSRange(location: lineStart, length: lineEnd - lineStart)
            let lineString = nsText.substring(with: lineRange)
            rawLines.append((lineRange, fullRange, lineString))
            if lineEnd <= position {
                break
            }
            position = lineEnd
        }

        // Handle trailing empty line after final newline
        if totalLength > 0 {
            let lastChar = nsText.character(at: totalLength - 1)
            if lastChar == 0x0A || lastChar == 0x0D {
                let trailingRange = NSRange(location: totalLength, length: 0)
                rawLines.append((trailingRange, trailingRange, ""))
            }
        }

        var parsedLines: [ParsedLine] = []
        parsedLines.reserveCapacity(rawLines.count)
        var headings: [HeadingItem] = []
        var codeBlockRanges: [Int: NSRange] = [:]

        var inCodeBlock = false
        var activeFenceChar: Character = "`"
        var activeFenceLength = 3
        var activeCodeLanguage = ""
        var activeCodeBlockIndex = -1
        var activeCodeBlockStart = 0

        for i in 0..<rawLines.count {
            let entry = rawLines[i]
            let lineNS = entry.text as NSString
            let localFull = NSRange(location: 0, length: lineNS.length)
            let baseOffset = entry.lineRange.location

            if let match = fenceRegex.firstMatch(in: entry.text, range: localFull) {
                let markerStr = lineNS.substring(with: match.range(at: 1))
                let fenceChar = markerStr.first ?? "`"
                let fenceLen = markerStr.count
                let langStr = lineNS.substring(with: match.range(at: 2))

                if !inCodeBlock {
                    inCodeBlock = true
                    activeFenceChar = fenceChar
                    activeFenceLength = fenceLen
                    activeCodeLanguage = langStr
                    activeCodeBlockIndex += 1
                    activeCodeBlockStart = entry.lineRange.location
                    codeBlockRanges[activeCodeBlockIndex] = entry.fullRange
                    parsedLines.append(ParsedLine(
                        lineRange: entry.lineRange,
                        fullRange: entry.fullRange,
                        kind: .codeFenceOpen(language: langStr, blockIndex: activeCodeBlockIndex)
                    ))
                    continue
                } else if fenceChar == activeFenceChar && fenceLen >= activeFenceLength && langStr.isEmpty {
                    let blockEnd = NSMaxRange(entry.fullRange)
                    codeBlockRanges[activeCodeBlockIndex] = NSRange(
                        location: activeCodeBlockStart,
                        length: max(0, blockEnd - activeCodeBlockStart)
                    )
                    parsedLines.append(ParsedLine(
                        lineRange: entry.lineRange,
                        fullRange: entry.fullRange,
                        kind: .codeFenceClose(blockIndex: activeCodeBlockIndex)
                    ))
                    inCodeBlock = false
                    continue
                }
            }

            if inCodeBlock {
                let blockEnd = NSMaxRange(entry.fullRange)
                codeBlockRanges[activeCodeBlockIndex] = NSRange(
                    location: activeCodeBlockStart,
                    length: max(0, blockEnd - activeCodeBlockStart)
                )
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .codeBlockContent(language: activeCodeLanguage, blockIndex: activeCodeBlockIndex)
                ))
                continue
            }

            // Heading
            if let match = headingRegex.firstMatch(in: entry.text, range: localFull) {
                let markerLocal = match.range(at: 1)
                let titleLocal = match.range(at: 2)
                let markerText = lineNS.substring(with: markerLocal)
                let level = markerText.prefix(while: { $0 == "#" }).count
                let title = lineNS.substring(with: titleLocal)
                    .trimmingCharacters(in: CharacterSet(charactersIn: " #\t"))
                let markerRange = NSRange(location: baseOffset + markerLocal.location, length: markerLocal.length)
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .heading(level: level, markerRange: markerRange)
                ))
                headings.append(HeadingItem(
                    level: level,
                    title: title.isEmpty ? "Untitled Heading" : title,
                    range: entry.lineRange
                ))
                continue
            }

            // Horizontal rule
            if hrRegex.firstMatch(in: entry.text, range: localFull) != nil {
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .horizontalRule
                ))
                continue
            }

            // Task list
            if let match = taskListRegex.firstMatch(in: entry.text, range: localFull) {
                let indentStr = lineNS.substring(with: match.range(at: 1))
                let indentLevel = computeIndentLevel(indentStr)
                let markerLocal = match.range(at: 2)
                let boxLocal = match.range(at: 3)
                let stateChar = lineNS.substring(with: match.range(at: 4))
                let checked = (stateChar == "x" || stateChar == "X")
                let markerRange = NSRange(location: baseOffset, length: NSMaxRange(markerLocal))
                let boxRange = NSRange(location: baseOffset + boxLocal.location, length: boxLocal.length)
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .taskList(indentLevel: indentLevel, checked: checked, markerRange: markerRange, boxRange: boxRange)
                ))
                continue
            }

            // Bullet list
            if let match = bulletListRegex.firstMatch(in: entry.text, range: localFull) {
                let indentStr = lineNS.substring(with: match.range(at: 1))
                let indentLevel = computeIndentLevel(indentStr)
                let markerLocal = match.range(at: 2)
                let markerRange = NSRange(location: baseOffset, length: NSMaxRange(markerLocal))
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .bulletList(indentLevel: indentLevel, markerRange: markerRange)
                ))
                continue
            }

            // Ordered list
            if let match = orderedListRegex.firstMatch(in: entry.text, range: localFull) {
                let indentStr = lineNS.substring(with: match.range(at: 1))
                let indentLevel = computeIndentLevel(indentStr)
                let markerLocal = match.range(at: 2)
                let markerRange = NSRange(location: baseOffset, length: NSMaxRange(markerLocal))
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .orderedList(indentLevel: indentLevel, markerRange: markerRange)
                ))
                continue
            }

            // Blockquote
            if let match = blockquoteRegex.firstMatch(in: entry.text, range: localFull) {
                let markerLocal = match.range(at: 1)
                let markerRange = NSRange(location: baseOffset + markerLocal.location, length: markerLocal.length)
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .blockquote(markerRange: markerRange)
                ))
                continue
            }

            // Table separator & rows
            if tableSeparatorRegex.firstMatch(in: entry.text, range: localFull) != nil {
                if !parsedLines.isEmpty {
                    let prev = parsedLines[parsedLines.count - 1]
                    if case .tableRow = prev.kind {
                        parsedLines[parsedLines.count - 1] = ParsedLine(
                            lineRange: prev.lineRange,
                            fullRange: prev.fullRange,
                            kind: .tableRow(isHeader: true, isSeparator: false)
                        )
                    }
                }
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .tableRow(isHeader: false, isSeparator: true)
                ))
                continue
            }

            if looksLikeTableRow(entry.text) {
                parsedLines.append(ParsedLine(
                    lineRange: entry.lineRange,
                    fullRange: entry.fullRange,
                    kind: .tableRow(isHeader: false, isSeparator: false)
                ))
                continue
            }

            parsedLines.append(ParsedLine(
                lineRange: entry.lineRange,
                fullRange: entry.fullRange,
                kind: .paragraph
            ))
        }

        // Parse inline spans line-by-line for non-code, non-HR lines
        var allSpans: [InlineSpan] = []
        for parsedLine in parsedLines {
            switch parsedLine.kind {
            case .codeFenceOpen, .codeFenceClose, .codeBlockContent, .horizontalRule:
                continue
            case .tableRow(_, let isSeparator) where isSeparator:
                continue
            default:
                if parsedLine.lineRange.length > 0 {
                    let lineSpans = parseInlineSpans(in: text, nsText: nsText, range: parsedLine.lineRange)
                    allSpans.append(contentsOf: lineSpans)
                }
            }
        }

        let (words, chars, minutes) = computeStats(for: text)

        return ParsedDocument(
            lines: parsedLines,
            inlineSpans: allSpans,
            headings: headings,
            codeBlockRanges: codeBlockRanges,
            wordCount: words,
            characterCount: chars,
            readingMinutes: minutes
        )
    }

    private static func computeIndentLevel(_ indent: String) -> Int {
        var spaces = 0
        for ch in indent {
            spaces += (ch == "\t") ? 4 : 1
        }
        return min(5, spaces / 2)
    }

    private static func looksLikeTableRow(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.contains("|") else { return false }
        let pipeCount = trimmed.filter { $0 == "|" }.count
        return pipeCount >= 2 || (trimmed.hasPrefix("|") && trimmed.count > 2)
    }

    private static func parseInlineSpans(in text: String, nsText: NSString, range: NSRange) -> [InlineSpan] {
        var spans: [InlineSpan] = []
        var protectedRanges: [NSRange] = []
        var usedDelimiterRanges: [NSRange] = []

        func overlaps(_ candidate: NSRange, with ranges: [NSRange]) -> Bool {
            for r in ranges {
                if NSIntersectionRange(candidate, r).length > 0 {
                    return true
                }
            }
            return false
        }

        // 1. Inline code (highest priority — nothing inside backticks is parsed)
        for match in inlineCodeRegex.matches(in: text, range: range) {
            let full = match.range
            let ticks = match.range(at: 1)
            let content = match.range(at: 2)
            let openRange = NSRange(location: full.location, length: ticks.length)
            let closeRange = NSRange(location: NSMaxRange(full) - ticks.length, length: ticks.length)
            spans.append(InlineSpan(
                kind: .inlineCode,
                fullRange: full,
                contentRange: content,
                hiddenRanges: [openRange, closeRange]
            ))
            protectedRanges.append(full)
        }

        // 2. Images ![alt](url)
        for match in imageRegex.matches(in: text, range: range) {
            let full = match.range
            if overlaps(full, with: protectedRanges) { continue }
            let altRange = match.range(at: 1)
            let urlRange = match.range(at: 2)
            let alt = nsText.substring(with: altRange)
            let url = nsText.substring(with: urlRange)
            let openPrefix = NSRange(location: full.location, length: 2) // ![
            let closeStart = NSMaxRange(altRange)
            let closeSuffix = NSRange(location: closeStart, length: NSMaxRange(full) - closeStart) // ](url)
            spans.append(InlineSpan(
                kind: .image(alt: alt, url: url),
                fullRange: full,
                contentRange: altRange.length > 0 ? altRange : full,
                hiddenRanges: altRange.length > 0 ? [openPrefix, closeSuffix] : []
            ))
            protectedRanges.append(full)
        }

        // 3. Links [label](url)
        for match in linkRegex.matches(in: text, range: range) {
            let full = match.range
            if overlaps(full, with: protectedRanges) { continue }
            let labelRange = match.range(at: 1)
            let urlRange = match.range(at: 2)
            let url = nsText.substring(with: urlRange)
            let openBracket = NSRange(location: full.location, length: 1)
            let closeStart = NSMaxRange(labelRange)
            let closeSuffix = NSRange(location: closeStart, length: NSMaxRange(full) - closeStart)
            spans.append(InlineSpan(
                kind: .link(url: url),
                fullRange: full,
                contentRange: labelRange,
                hiddenRanges: [openBracket, closeSuffix]
            ))
            protectedRanges.append(full)
        }

        // 4. Bold + Italic ***text***
        for match in boldItalicRegex.matches(in: text, range: range) {
            let full = match.range
            if overlaps(full, with: protectedRanges) { continue }
            let delimLen = match.range(at: 1).length
            let content = match.range(at: 2)
            let openRange = NSRange(location: full.location, length: delimLen)
            let closeRange = NSRange(location: NSMaxRange(full) - delimLen, length: delimLen)
            if overlaps(openRange, with: usedDelimiterRanges) || overlaps(closeRange, with: usedDelimiterRanges) { continue }
            spans.append(InlineSpan(
                kind: .boldItalic,
                fullRange: full,
                contentRange: content,
                hiddenRanges: [openRange, closeRange]
            ))
            usedDelimiterRanges.append(openRange)
            usedDelimiterRanges.append(closeRange)
        }

        // 5. Bold **text** / __text__
        for match in boldRegex.matches(in: text, range: range) {
            let full = match.range
            if overlaps(full, with: protectedRanges) { continue }
            let delimLen = match.range(at: 1).length
            let content = match.range(at: 2)
            let openRange = NSRange(location: full.location, length: delimLen)
            let closeRange = NSRange(location: NSMaxRange(full) - delimLen, length: delimLen)
            if overlaps(openRange, with: usedDelimiterRanges) || overlaps(closeRange, with: usedDelimiterRanges) { continue }
            spans.append(InlineSpan(
                kind: .bold,
                fullRange: full,
                contentRange: content,
                hiddenRanges: [openRange, closeRange]
            ))
            usedDelimiterRanges.append(openRange)
            usedDelimiterRanges.append(closeRange)
        }

        // 6. Strikethrough ~~text~~
        for match in strikeRegex.matches(in: text, range: range) {
            let full = match.range
            if overlaps(full, with: protectedRanges) { continue }
            let delimLen = match.range(at: 1).length
            let content = match.range(at: 2)
            let openRange = NSRange(location: full.location, length: delimLen)
            let closeRange = NSRange(location: NSMaxRange(full) - delimLen, length: delimLen)
            if overlaps(openRange, with: usedDelimiterRanges) || overlaps(closeRange, with: usedDelimiterRanges) { continue }
            spans.append(InlineSpan(
                kind: .strikethrough,
                fullRange: full,
                contentRange: content,
                hiddenRanges: [openRange, closeRange]
            ))
            usedDelimiterRanges.append(openRange)
            usedDelimiterRanges.append(closeRange)
        }

        // 7. Italic *text* and _text_
        for regex in [italicStarRegex, italicUnderscoreRegex] {
            for match in regex.matches(in: text, range: range) {
                let full = match.range
                if overlaps(full, with: protectedRanges) { continue }
                let delimLen = match.range(at: 1).length
                let content = match.range(at: 2)
                let openRange = NSRange(location: full.location, length: delimLen)
                let closeRange = NSRange(location: NSMaxRange(full) - delimLen, length: delimLen)
                if overlaps(openRange, with: usedDelimiterRanges) || overlaps(closeRange, with: usedDelimiterRanges) { continue }
                spans.append(InlineSpan(
                    kind: .italic,
                    fullRange: full,
                    contentRange: content,
                    hiddenRanges: [openRange, closeRange]
                ))
                usedDelimiterRanges.append(openRange)
                usedDelimiterRanges.append(closeRange)
            }
        }

        return spans
    }

    private static func computeStats(for text: String) -> (words: Int, chars: Int, minutes: Int) {
        let chars = text.count
        var wordCount = 0
        var inWord = false
        for scalar in text.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                if !inWord {
                    wordCount += 1
                    inWord = true
                }
            } else if scalar == "'" || scalar == "-" {
                // Keep contractions/hyphenated words intact
            } else {
                inWord = false
            }
        }
        let minutes = wordCount == 0 ? 0 : max(1, Int(ceil(Double(wordCount) / 200.0)))
        return (wordCount, chars, minutes)
    }
}
