import AppKit

final class TyporaTextView: NSTextView {
    let typoraLayoutManager: TyporaLayoutManager
    let styler = MarkdownStyler()

    private(set) var parsedDocument: ParsedDocument = .empty
    private var isRestyling = false
    private var currentTheme: EditorTheme = ThemeManager.shared.currentTheme

    var isSourceMode: Bool {
        get { styler.isSourceMode }
        set {
            styler.isSourceMode = newValue
            typoraLayoutManager.isSourceMode = newValue
            reparseAndStyle(forceParse: false)
            onModeChanged?()
        }
    }

    var isFocusMode: Bool {
        get { styler.isFocusMode }
        set {
            styler.isFocusMode = newValue
            reparseAndStyle(forceParse: false)
            onModeChanged?()
        }
    }

    var isTypewriterMode: Bool = false {
        didSet {
            updateColumnInsets()
            if isTypewriterMode {
                centerSelectionIfNeeded()
            }
            onModeChanged?()
        }
    }

    var maxColumnWidth: CGFloat = 760 {
        didSet { updateColumnInsets() }
    }

    var onDocumentMetricsChanged: ((ParsedDocument) -> Void)?
    var onActiveHeadingChanged: ((NSRange?) -> Void)?
    var onModeChanged: (() -> Void)?

    // MARK: - Factory (Explicit TextKit 1 Stack)

    static func makeEditor() -> (NSScrollView, TyporaTextView, TyporaLayoutManager) {
        let storage = NSTextStorage()
        let layoutManager = TyporaLayoutManager()
        storage.addLayoutManager(layoutManager)

        let container = NSTextContainer(size: NSSize(width: 760, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 8
        layoutManager.addTextContainer(container)

        let textView = TyporaTextView(frame: NSRect(x: 0, y: 0, width: 760, height: 600), textContainer: container, typoraLayoutManager: layoutManager)

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true

        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]

        return (scrollView, textView, layoutManager)
    }

    init(frame frameRect: NSRect, textContainer container: NSTextContainer?, typoraLayoutManager: TyporaLayoutManager) {
        self.typoraLayoutManager = typoraLayoutManager
        super.init(frame: frameRect, textContainer: container)
        configureDefaults()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported; use TyporaTextView.makeEditor()")
    }

    private func configureDefaults() {
        isRichText = true
        importsGraphics = false
        allowsImageEditing = false
        allowsUndo = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isContinuousSpellCheckingEnabled = true
        smartInsertDeleteEnabled = false
        drawsBackground = true
        applyTheme(ThemeManager.shared.currentTheme)
    }

    // MARK: - Theme & Layout

    func applyTheme(_ theme: EditorTheme) {
        currentTheme = theme
        typoraLayoutManager.currentTheme = theme
        backgroundColor = theme.windowBackground
        enclosingScrollView?.backgroundColor = theme.windowBackground
        insertionPointColor = theme.accentColor
        selectedTextAttributes = [
            .backgroundColor: theme.selectionColor
        ]
        reparseAndStyle(forceParse: false)
    }

    func updateColumnInsets() {
        guard let scrollView = enclosingScrollView else { return }
        let viewportWidth = scrollView.contentSize.width
        let viewportHeight = scrollView.contentSize.height
        let horizontalInset = max(36, floor((viewportWidth - maxColumnWidth) / 2))
        let verticalInset: CGFloat = isTypewriterMode ? max(64, floor(viewportHeight * 0.44)) : 48
        textContainerInset = NSSize(width: horizontalInset, height: verticalInset)
        needsDisplay = true
    }

    func setMarkdownText(_ text: String) {
        string = text
        setSelectedRange(NSRange(location: 0, length: 0))
        reparseAndStyle(forceParse: true)
    }

    func reparseAndStyle(forceParse: Bool = true) {
        guard !isRestyling, let storage = textStorage else { return }
        isRestyling = true
        defer { isRestyling = false }

        if forceParse {
            parsedDocument = MarkdownParser.parse(storage.string)
            onDocumentMetricsChanged?(parsedDocument)
        }

        let currentSelection = selectedRange()
        let fontOffset = ThemeManager.shared.fontSizeOffset

        styler.style(
            textStorage: storage,
            parsed: parsedDocument,
            selectedRange: currentSelection,
            theme: currentTheme,
            fontSizeOffset: fontOffset
        )

        typingAttributes = styler.typingAttributes(
            for: parsedDocument,
            at: currentSelection.location,
            theme: currentTheme,
            fontSizeOffset: fontOffset
        )

        notifyActiveHeading(for: currentSelection.location)
        needsDisplay = true
    }

    override func didChangeText() {
        super.didChangeText()
        reparseAndStyle(forceParse: true)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting stillSelectingFlag: Bool) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelectingFlag)
        if !stillSelectingFlag {
            reparseAndStyle(forceParse: false)
            if isTypewriterMode {
                centerSelectionIfNeeded()
            }
        }
    }

    func scrollToHeading(range: NSRange) {
        let clampedLoc = min(range.location, (string as NSString).length)
        let target = NSRange(location: clampedLoc, length: 0)
        setSelectedRange(target)
        scrollRangeToVisible(target)

        if let scrollView = enclosingScrollView {
            let glyphIndex = typoraLayoutManager.glyphIndexForCharacter(at: clampedLoc)
            if glyphIndex < typoraLayoutManager.numberOfGlyphs {
                let rect = typoraLayoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
                let targetY = max(0, rect.minY + textContainerOrigin.y - 36)
                scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
                scrollView.reflectScrolledClipView(scrollView.contentView)
            }
        }
        window?.makeFirstResponder(self)
    }

    func centerSelectionIfNeeded() {
        guard isTypewriterMode, let scrollView = enclosingScrollView else { return }
        let loc = min(selectedRange().location, max(0, (string as NSString).length))
        let glyphIndex = typoraLayoutManager.glyphIndexForCharacter(at: loc)
        let lineRect: NSRect
        if glyphIndex < typoraLayoutManager.numberOfGlyphs {
            lineRect = typoraLayoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
        } else {
            lineRect = typoraLayoutManager.extraLineFragmentRect
        }
        guard lineRect.height > 0 else { return }
        let viewportHeight = scrollView.contentSize.height
        let lineCenterY = lineRect.midY + textContainerOrigin.y
        let targetY = max(0, lineCenterY - viewportHeight * 0.45)
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: targetY))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    // MARK: - Mouse Interaction (Checkboxes & Cmd+Click Links)

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)

        // 1. Toggle checkbox if clicked directly
        if let boxRange = typoraLayoutManager.checkboxBoxRange(at: point, textContainerOrigin: textContainerOrigin) {
            toggleCheckbox(at: boxRange)
            return
        }

        // 2. Cmd+Click opens Markdown links in browser (regular click edits them like Typora!)
        if event.modifierFlags.contains(.command), let storage = textStorage, storage.length > 0 {
            let charIndex = characterIndexForInsertion(at: point)
            if charIndex < storage.length,
               let urlString = storage.attribute(.typoraLinkURL, at: charIndex, effectiveRange: nil) as? String {
                openMarkdownLink(urlString)
                return
            }
        }

        super.mouseDown(with: event)
    }

    private func toggleCheckbox(at boxRange: NSRange) {
        let ns = string as NSString
        guard NSMaxRange(boxRange) <= ns.length else { return }
        let current = ns.substring(with: boxRange)
        let replacement = (current == "[ ]") ? "[x]" : "[ ]"
        performUndoableEdit(range: boxRange, replacement: replacement)
    }

    private func openMarkdownLink(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: trimmed), url.scheme != nil {
            NSWorkspace.shared.open(url)
        } else if let url = URL(string: "https://" + trimmed) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Smart Plain-Text Paste

    override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
    }

    // MARK: - Smart Markdown Editing (Enter, Tab, Auto-Wrap)

    override func insertNewline(_ sender: Any?) {
        guard !isSourceMode else {
            super.insertNewline(sender)
            return
        }

        let sel = selectedRange()
        guard sel.length == 0 else {
            super.insertNewline(sender)
            return
        }

        let ns = string as NSString
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let lineText = ns.substring(with: lineRange).trimmingCharacters(in: .newlines)

        // Task list continuation
        if let match = firstMatch(pattern: #"^([ \t]*)([-*+])[ \t]+\[[ xX]\][ \t]+(.*)$"#, in: lineText) {
            let lineNS = lineText as NSString
            let indent = lineNS.substring(with: match.range(at: 1))
            let bullet = lineNS.substring(with: match.range(at: 2))
            let content = lineNS.substring(with: match.range(at: 3))
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let clearRange = NSRange(location: lineRange.location, length: (lineText as NSString).length)
                performUndoableEdit(range: clearRange, replacement: "")
                return
            }
            let prefix = "\n\(indent)\(bullet) [ ] "
            performUndoableEdit(range: sel, replacement: prefix)
            return
        }

        // Bullet list continuation
        if let match = firstMatch(pattern: #"^([ \t]*)([-*+])[ \t]+(.*)$"#, in: lineText) {
            let lineNS = lineText as NSString
            let indent = lineNS.substring(with: match.range(at: 1))
            let bullet = lineNS.substring(with: match.range(at: 2))
            let content = lineNS.substring(with: match.range(at: 3))
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let clearRange = NSRange(location: lineRange.location, length: (lineText as NSString).length)
                performUndoableEdit(range: clearRange, replacement: "")
                return
            }
            let prefix = "\n\(indent)\(bullet) "
            performUndoableEdit(range: sel, replacement: prefix)
            return
        }

        // Ordered list continuation (auto-increment)
        if let match = firstMatch(pattern: #"^([ \t]*)(\d+)\.[ \t]+(.*)$"#, in: lineText) {
            let lineNS = lineText as NSString
            let indent = lineNS.substring(with: match.range(at: 1))
            let number = Int(lineNS.substring(with: match.range(at: 2))) ?? 1
            let content = lineNS.substring(with: match.range(at: 3))
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let clearRange = NSRange(location: lineRange.location, length: (lineText as NSString).length)
                performUndoableEdit(range: clearRange, replacement: "")
                return
            }
            let prefix = "\n\(indent)\(number + 1). "
            performUndoableEdit(range: sel, replacement: prefix)
            return
        }

        // Blockquote continuation
        if let match = firstMatch(pattern: #"^([ \t]*>[ \t]*)(.*)$"#, in: lineText) {
            let lineNS = lineText as NSString
            let content = lineNS.substring(with: match.range(at: 2))
            if content.trimmingCharacters(in: .whitespaces).isEmpty {
                let clearRange = NSRange(location: lineRange.location, length: (lineText as NSString).length)
                performUndoableEdit(range: clearRange, replacement: "")
                return
            }
            performUndoableEdit(range: sel, replacement: "\n> ")
            return
        }

        super.insertNewline(sender)
    }

    override func insertTab(_ sender: Any?) {
        let sel = selectedRange()
        let ns = string as NSString
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let lineText = ns.substring(with: lineRange)

        // Indent list lines cleanly at start of line
        if firstMatch(pattern: #"^[ \t]*([-*+]|\d+\.)[ \t]+"#, in: lineText) != nil {
            let insertRange = NSRange(location: lineRange.location, length: 0)
            performUndoableEdit(range: insertRange, replacement: "  ", newSelection: NSRange(location: sel.location + 2, length: sel.length))
            return
        }

        performUndoableEdit(range: sel, replacement: "  ")
    }

    override func insertBacktab(_ sender: Any?) {
        let sel = selectedRange()
        let ns = string as NSString
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let lineText = ns.substring(with: lineRange)

        if lineText.hasPrefix("  ") {
            let removeRange = NSRange(location: lineRange.location, length: 2)
            let newLoc = max(lineRange.location, sel.location - 2)
            performUndoableEdit(range: removeRange, replacement: "", newSelection: NSRange(location: newLoc, length: sel.length))
        } else if lineText.hasPrefix("\t") || lineText.hasPrefix(" ") {
            let removeRange = NSRange(location: lineRange.location, length: 1)
            let newLoc = max(lineRange.location, sel.location - 1)
            performUndoableEdit(range: removeRange, replacement: "", newSelection: NSRange(location: newLoc, length: sel.length))
        }
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        let sel = selectedRange()
        if sel.length > 0, let str = string as? String, str.count == 1 {
            let pairs: [String: (String, String)] = [
                "*": ("*", "*"),
                "_": ("_", "_"),
                "`": ("`", "`"),
                "~": ("~", "~"),
                "(": ("(", ")"),
                "[": ("[", "]"),
                "\"": ("\"", "\"")
            ]
            if let (open, close) = pairs[str] {
                let selectedText = (self.string as NSString).substring(with: sel)
                let wrapped = open + selectedText + close
                let newSel = NSRange(location: sel.location + (open as NSString).length, length: sel.length)
                performUndoableEdit(range: sel, replacement: wrapped, newSelection: newSel)
                return
            }
        }
        super.insertText(string, replacementRange: replacementRange)
    }

    // MARK: - Typora Formatting Actions

    @objc func toggleBold(_ sender: Any?) {
        toggleInlineWrapper("**")
    }

    @objc func toggleItalic(_ sender: Any?) {
        toggleInlineWrapper("*")
    }

    @objc func toggleStrikethrough(_ sender: Any?) {
        toggleInlineWrapper("~~")
    }

    @objc func toggleInlineCode(_ sender: Any?) {
        toggleInlineWrapper("`")
    }

    @objc func insertLink(_ sender: Any?) {
        let sel = selectedRange()
        let ns = string as NSString
        let selectedText = sel.length > 0 ? ns.substring(with: sel) : "link text"
        var defaultURL = "https://"
        if let paste = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
           (paste.hasPrefix("http://") || paste.hasPrefix("https://")) {
            defaultURL = paste
        }
        let insertion = "[\(selectedText)](\(defaultURL))"
        let urlLoc = sel.location + 1 + (selectedText as NSString).length + 2
        let urlSelection = NSRange(location: urlLoc, length: (defaultURL as NSString).length)
        performUndoableEdit(range: sel, replacement: insertion, newSelection: urlSelection)
    }

    @objc func clearInlineFormat(_ sender: Any?) {
        let sel = selectedRange()
        guard sel.length > 0 else { return }
        let ns = string as NSString
        let raw = ns.substring(with: sel)
        let cleaned = raw
            .replacingOccurrences(of: "***", with: "")
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "~~", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "*", with: "")
        performUndoableEdit(range: sel, replacement: cleaned, newSelection: NSRange(location: sel.location, length: (cleaned as NSString).length))
    }

    @objc func setHeading1(_ sender: Any?) { toggleHeading(level: 1) }
    @objc func setHeading2(_ sender: Any?) { toggleHeading(level: 2) }
    @objc func setHeading3(_ sender: Any?) { toggleHeading(level: 3) }
    @objc func setHeading4(_ sender: Any?) { toggleHeading(level: 4) }
    @objc func setHeading5(_ sender: Any?) { toggleHeading(level: 5) }
    @objc func setHeading6(_ sender: Any?) { toggleHeading(level: 6) }
    @objc func setParagraph(_ sender: Any?) { toggleHeading(level: 0) }

    @objc func toggleBlockquote(_ sender: Any?) {
        toggleLinePrefix("> ")
    }

    @objc func toggleBulletList(_ sender: Any?) {
        toggleLinePrefix("- ")
    }

    @objc func toggleOrderedList(_ sender: Any?) {
        toggleLinePrefix("1. ")
    }

    @objc func toggleTaskList(_ sender: Any?) {
        toggleLinePrefix("- [ ] ")
    }

    @objc func insertCodeBlock(_ sender: Any?) {
        let sel = selectedRange()
        let ns = string as NSString
        let selected = sel.length > 0 ? ns.substring(with: sel) : ""
        let prefix = (sel.location > 0 && ns.character(at: sel.location - 1) != 0x0A) ? "\n" : ""
        let snippet = "\(prefix)```swift\n\(selected)\n```\n"
        let cursorOffset = (prefix as NSString).length + 9 + (selected as NSString).length
        performUndoableEdit(range: sel, replacement: snippet, newSelection: NSRange(location: sel.location + cursorOffset, length: 0))
    }

    @objc func insertHorizontalRule(_ sender: Any?) {
        let sel = selectedRange()
        let ns = string as NSString
        let prefix = (sel.location > 0 && ns.character(at: sel.location - 1) != 0x0A) ? "\n\n" : ""
        let snippet = "\(prefix)---\n\n"
        performUndoableEdit(range: sel, replacement: snippet)
    }

    @objc func insertTable(_ sender: Any?) {
        let sel = selectedRange()
        let ns = string as NSString
        let prefix = (sel.location > 0 && ns.character(at: sel.location - 1) != 0x0A) ? "\n\n" : ""
        let snippet = """
        \(prefix)| Column 1 | Column 2 | Column 3 |
        | --- | --- | --- |
        | Cell 1 | Cell 2 | Cell 3 |

        """
        performUndoableEdit(range: sel, replacement: snippet)
    }

    @objc func toggleSourceMode(_ sender: Any?) {
        isSourceMode.toggle()
    }

    @objc func toggleFocusMode(_ sender: Any?) {
        isFocusMode.toggle()
    }

    @objc func toggleTypewriterMode(_ sender: Any?) {
        isTypewriterMode.toggle()
    }

    @objc func copyAsHTML(_ sender: Any?) {
        let html = HTMLExporter.renderBodyHTML(markdown: string)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(html, forType: .html)
        pb.setString(html, forType: .string)
    }

    // MARK: - Edit Primitives

    private func toggleInlineWrapper(_ marker: String) {
        let sel = selectedRange()
        let ns = string as NSString
        let mLen = (marker as NSString).length

        if sel.length == 0 {
            let inserted = marker + marker
            performUndoableEdit(range: sel, replacement: inserted, newSelection: NSRange(location: sel.location + mLen, length: 0))
            return
        }

        let selected = ns.substring(with: sel)
        if selected.hasPrefix(marker) && selected.hasSuffix(marker) && (selected as NSString).length >= mLen * 2 {
            let inner = (selected as NSString).substring(with: NSRange(location: mLen, length: (selected as NSString).length - mLen * 2))
            performUndoableEdit(range: sel, replacement: inner, newSelection: NSRange(location: sel.location, length: (inner as NSString).length))
            return
        }

        if sel.location >= mLen && NSMaxRange(sel) + mLen <= ns.length {
            let before = ns.substring(with: NSRange(location: sel.location - mLen, length: mLen))
            let after = ns.substring(with: NSRange(location: NSMaxRange(sel), length: mLen))
            if before == marker && after == marker {
                let outerRange = NSRange(location: sel.location - mLen, length: sel.length + mLen * 2)
                performUndoableEdit(range: outerRange, replacement: selected, newSelection: NSRange(location: outerRange.location, length: sel.length))
                return
            }
        }

        let wrapped = marker + selected + marker
        performUndoableEdit(range: sel, replacement: wrapped, newSelection: NSRange(location: sel.location + mLen, length: sel.length))
    }

    private func toggleHeading(level: Int) {
        let sel = selectedRange()
        let ns = string as NSString
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let lineText = ns.substring(with: lineRange)

        let existingHeadingPrefixLen: Int
        var existingLevel = 0
        if let match = firstMatch(pattern: #"^(#{1,6})[ \t]+"#, in: lineText) {
            existingHeadingPrefixLen = match.range.length
            existingLevel = match.range(at: 1).length
        } else {
            existingHeadingPrefixLen = 0
        }

        let targetPrefix = (level == 0 || level == existingLevel) ? "" : String(repeating: "#", count: level) + " "
        let replaceRange = NSRange(location: lineRange.location, length: existingHeadingPrefixLen)
        let delta = (targetPrefix as NSString).length - existingHeadingPrefixLen
        let newCursor = max(lineRange.location, sel.location + delta)
        performUndoableEdit(range: replaceRange, replacement: targetPrefix, newSelection: NSRange(location: newCursor, length: sel.length))
    }

    private func toggleLinePrefix(_ prefix: String) {
        let sel = selectedRange()
        let ns = string as NSString
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let lineText = ns.substring(with: lineRange)
        let prefixLen = (prefix as NSString).length

        if lineText.hasPrefix(prefix) {
            let removeRange = NSRange(location: lineRange.location, length: prefixLen)
            let newCursor = max(lineRange.location, sel.location - prefixLen)
            performUndoableEdit(range: removeRange, replacement: "", newSelection: NSRange(location: newCursor, length: sel.length))
        } else {
            let insertRange = NSRange(location: lineRange.location, length: 0)
            performUndoableEdit(range: insertRange, replacement: prefix, newSelection: NSRange(location: sel.location + prefixLen, length: sel.length))
        }
    }

    private func performUndoableEdit(range: NSRange, replacement: String, newSelection: NSRange? = nil) {
        if shouldChangeText(in: range, replacementString: replacement) {
            replaceCharacters(in: range, with: replacement)
            didChangeText()
            if let sel = newSelection {
                let maxLen = (string as NSString).length
                let safeLoc = max(0, min(sel.location, maxLen))
                let safeLen = max(0, min(sel.length, maxLen - safeLoc))
                setSelectedRange(NSRange(location: safeLoc, length: safeLen))
            }
        }
    }

    private func notifyActiveHeading(for cursorLocation: Int) {
        var active: NSRange?
        for heading in parsedDocument.headings {
            if heading.range.location <= cursorLocation {
                active = heading.range
            } else {
                break
            }
        }
        onActiveHeadingChanged?(active)
    }

    private func firstMatch(pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        return regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }
}
