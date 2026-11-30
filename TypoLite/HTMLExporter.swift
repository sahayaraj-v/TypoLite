import Foundation

enum HTMLExporter {
    static func export(markdown: String, title: String, theme: EditorTheme) -> String {
        let body = renderBodyHTML(markdown: markdown)
        let escapedTitle = escapeHTML(title)
        let fontStack = theme.bodyFontName != nil
            ? "\"\(theme.bodyFontName!)\", Georgia, serif"
            : "-apple-system, BlinkMacSystemFont, \"Segoe UI\", Helvetica, Arial, sans-serif"

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>\(escapedTitle)</title>
        <style>
          :root { color-scheme: \(theme.isDark ? "dark" : "light"); }
          body {
            background: \(theme.windowBackground.cssHex);
            color: \(theme.textColor.cssHex);
            font-family: \(fontStack);
            font-size: \(Int(theme.baseFontSize))px;
            line-height: 1.65;
            margin: 0;
            padding: 48px 24px 80px;
          }
          main {
            max-width: 760px;
            margin: 0 auto;
          }
          h1, h2, h3, h4, h5, h6 {
            color: \(theme.headingColor.cssHex);
            line-height: 1.3;
            margin-top: 1.5em;
            margin-bottom: 0.6em;
          }
          h1 { font-size: 2em; padding-bottom: 0.25em; border-bottom: 1px solid \(theme.hrColor.cssHex); }
          h2 { font-size: 1.5em; }
          h3 { font-size: 1.25em; }
          a { color: \(theme.linkColor.cssHex); text-decoration: underline; }
          blockquote {
            margin: 1em 0;
            padding: 0.2em 0 0.2em 1em;
            border-left: 3.5px solid \(theme.blockquoteBarColor.cssHex);
            color: \(theme.blockquoteTextColor.cssHex);
            font-style: italic;
          }
          code {
            font-family: "SF Mono", Menlo, Consolas, monospace;
            font-size: 0.88em;
            background: \(theme.inlineCodeBackground.cssHex);
            color: \(theme.codeTextColor.cssHex);
            padding: 0.15em 0.38em;
            border-radius: 4px;
          }
          pre {
            background: \(theme.codeBackgroundColor.cssHex);
            border: 1px solid \(theme.codeBorderColor.cssHex);
            border-radius: 7px;
            padding: 14px 16px;
            overflow-x: auto;
          }
          pre code {
            background: transparent;
            padding: 0;
            font-size: 0.88em;
          }
          hr {
            border: 0;
            border-top: 1.5px solid \(theme.hrColor.cssHex);
            margin: 1.8em 0;
          }
          table {
            border-collapse: collapse;
            width: 100%;
            margin: 1em 0;
          }
          th, td {
            border: 1px solid \(theme.hrColor.cssHex);
            padding: 8px 12px;
            text-align: left;
          }
          th {
            background: \(theme.codeBackgroundColor.cssHex);
          }
          ul.task-list {
            list-style: none;
            padding-left: 0.4em;
          }
          li.task-item input[type="checkbox"] {
            margin-right: 0.5em;
          }
          li.task-done {
            color: \(theme.mutedTextColor.cssHex);
            text-decoration: line-through;
          }
        </style>
        </head>
        <body>
        <main>
        \(body)
        </main>
        </body>
        </html>
        """
    }

    static func renderBodyHTML(markdown: String) -> String {
        let lines = markdown.components(separatedBy: .newlines)
        var html: [String] = []
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Fenced code block
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                let fence = trimmed.hasPrefix("```") ? "```" : "~~~"
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(fence) {
                        i += 1
                        break
                    }
                    codeLines.append(escapeHTML(lines[i]))
                    i += 1
                }
                let classAttr = lang.isEmpty ? "" : " class=\"language-\(escapeHTML(lang))\""
                html.append("<pre><code\(classAttr)>\(codeLines.joined(separator: "\n"))</code></pre>")
                continue
            }

            // Heading
            if let (level, content) = parseHeading(line) {
                html.append("<h\(level)>\(renderInline(content))</h\(level)>")
                i += 1
                continue
            }

            // Horizontal rule
            if isHorizontalRule(trimmed) {
                html.append("<hr>")
                i += 1
                continue
            }

            // Blockquote
            if trimmed.hasPrefix(">") {
                var quoteLines: [String] = []
                while i < lines.count && lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
                    var q = lines[i].trimmingCharacters(in: .whitespaces)
                    q = String(q.dropFirst())
                    if q.hasPrefix(" ") { q = String(q.dropFirst()) }
                    quoteLines.append(renderInline(q))
                    i += 1
                }
                html.append("<blockquote><p>\(quoteLines.joined(separator: "<br>"))</p></blockquote>")
                continue
            }

            // Task list
            if isTaskItem(trimmed) {
                var items: [String] = []
                while i < lines.count && isTaskItem(lines[i].trimmingCharacters(in: .whitespaces)) {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    let checked = t.contains("[x]") || t.contains("[X]")
                    let text = stripTaskPrefix(t)
                    let cls = checked ? "task-item task-done" : "task-item"
                    let checkedAttr = checked ? " checked" : ""
                    items.append("<li class=\"\(cls)\"><input type=\"checkbox\" disabled\(checkedAttr)>\(renderInline(text))</li>")
                    i += 1
                }
                html.append("<ul class=\"task-list\">\n\(items.joined(separator: "\n"))\n</ul>")
                continue
            }

            // Bullet list
            if isBulletItem(trimmed) {
                var items: [String] = []
                while i < lines.count && isBulletItem(lines[i].trimmingCharacters(in: .whitespaces)) && !isTaskItem(lines[i].trimmingCharacters(in: .whitespaces)) {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    let content = String(t.dropFirst(2))
                    items.append("<li>\(renderInline(content))</li>")
                    i += 1
                }
                html.append("<ul>\n\(items.joined(separator: "\n"))\n</ul>")
                continue
            }

            // Ordered list
            if isOrderedItem(trimmed) {
                var items: [String] = []
                while i < lines.count && isOrderedItem(lines[i].trimmingCharacters(in: .whitespaces)) {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if let dot = t.firstIndex(of: ".") {
                        let content = String(t[t.index(after: dot)...]).trimmingCharacters(in: .whitespaces)
                        items.append("<li>\(renderInline(content))</li>")
                    }
                    i += 1
                }
                html.append("<ol>\n\(items.joined(separator: "\n"))\n</ol>")
                continue
            }

            // Table
            if trimmed.contains("|") && i + 1 < lines.count && isTableSeparator(lines[i + 1]) {
                let headers = splitTableCells(line)
                i += 2
                var rows: [[String]] = []
                while i < lines.count && lines[i].contains("|") && !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                    rows.append(splitTableCells(lines[i]))
                    i += 1
                }
                var tableHTML = "<table><thead><tr>"
                for h in headers {
                    tableHTML += "<th>\(renderInline(h))</th>"
                }
                tableHTML += "</tr></thead><tbody>"
                for row in rows {
                    tableHTML += "<tr>"
                    for cell in row {
                        tableHTML += "<td>\(renderInline(cell))</td>"
                    }
                    tableHTML += "</tr>"
                }
                tableHTML += "</tbody></table>"
                html.append(tableHTML)
                continue
            }

            // Paragraph
            var paraLines: [String] = [renderInline(line)]
            i += 1
            while i < lines.count {
                let next = lines[i]
                let nextTrim = next.trimmingCharacters(in: .whitespaces)
                if nextTrim.isEmpty || nextTrim.hasPrefix("#") || nextTrim.hasPrefix(">") ||
                    nextTrim.hasPrefix("```") || nextTrim.hasPrefix("~~~") ||
                    isHorizontalRule(nextTrim) || isBulletItem(nextTrim) || isOrderedItem(nextTrim) {
                    break
                }
                paraLines.append(renderInline(next))
                i += 1
            }
            html.append("<p>\(paraLines.joined(separator: "<br>"))</p>")
        }

        return html.joined(separator: "\n")
    }

    private static func renderInline(_ text: String) -> String {
        var result = escapeHTML(text)
        result = replace(result, pattern: #"`([^`]+)`"#, template: "<code>$1</code>")
        result = replace(result, pattern: #"!\[([^\]]*)\]\(([^)]+)\)"#, template: "<img alt=\"$1\" src=\"$2\">")
        result = replace(result, pattern: #"\[([^\]]+)\]\(([^)]+)\)"#, template: "<a href=\"$2\">$1</a>")
        result = replace(result, pattern: #"\*\*\*(.+?)\*\*\*"#, template: "<strong><em>$1</em></strong>")
        result = replace(result, pattern: #"\*\*(.+?)\*\*"#, template: "<strong>$1</strong>")
        result = replace(result, pattern: #"__(.+?)__"#, template: "<strong>$1</strong>")
        result = replace(result, pattern: #"~~(.+?)~~"#, template: "<del>$1</del>")
        result = replace(result, pattern: #"(?<!\*)\*(?!\*)(.+?)(?<!\*)\*(?!\*)"#, template: "<em>$1</em>")
        return result
    }

    private static func replace(_ input: String, pattern: String, template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return input }
        let range = NSRange(location: 0, length: (input as NSString).length)
        return regex.stringByReplacingMatches(in: input, range: range, withTemplate: template)
    }

    private static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func parseHeading(_ line: String) -> (Int, String)? {
        guard line.hasPrefix("#") else { return nil }
        let hashes = line.prefix(while: { $0 == "#" })
        guard hashes.count >= 1 && hashes.count <= 6 else { return nil }
        let rest = line.dropFirst(hashes.count)
        guard rest.first == " " || rest.first == "\t" else { return nil }
        return (hashes.count, rest.trimmingCharacters(in: .whitespaces))
    }

    private static func isHorizontalRule(_ trimmed: String) -> Bool {
        guard trimmed.count >= 3 else { return false }
        let stripped = trimmed.replacingOccurrences(of: " ", with: "")
        guard stripped.count >= 3 else { return false }
        return stripped.allSatisfy({ $0 == "-" }) || stripped.allSatisfy({ $0 == "*" }) || stripped.allSatisfy({ $0 == "_" })
    }

    private static func isTaskItem(_ trimmed: String) -> Bool {
        trimmed.hasPrefix("- [ ] ") || trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") ||
        trimmed.hasPrefix("* [ ] ") || trimmed.hasPrefix("* [x] ") || trimmed.hasPrefix("* [X] ")
    }

    private static func stripTaskPrefix(_ trimmed: String) -> String {
        String(trimmed.dropFirst(6))
    }

    private static func isBulletItem(_ trimmed: String) -> Bool {
        trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ")
    }

    private static func isOrderedItem(_ trimmed: String) -> Bool {
        guard let dot = trimmed.firstIndex(of: "."), dot > trimmed.startIndex else { return false }
        let digits = trimmed[..<dot]
        guard digits.allSatisfy({ $0.isNumber }) else { return false }
        let afterDot = trimmed.index(after: dot)
        return afterDot < trimmed.endIndex && trimmed[afterDot] == " "
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("-") && trimmed.contains("|") &&
            trimmed.allSatisfy({ $0 == "|" || $0 == "-" || $0 == ":" || $0 == " " || $0 == "\t" })
    }

    private static func splitTableCells(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed = String(trimmed.dropFirst()) }
        if trimmed.hasSuffix("|") { trimmed = String(trimmed.dropLast()) }
        return trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
