import AppKit

final class EditorWindowController: NSWindowController, NSSplitViewDelegate, NSWindowDelegate, NSMenuItemValidation {
    let sidebarVC = SidebarViewController()
    let scrollView: NSScrollView
    let textView: TyporaTextView
    let layoutManager: TyporaLayoutManager

    private let splitView = NSSplitView()
    private let editorPane = NSView()
    private let titlebarBackdrop = NSView()
    private let statusBar = NSView()
    private let statusTopBorder = NSView()
    private let sidebarToggleButton = NSButton()
    private let sourceModeButton = NSButton()
    private let modeBadgeLabel = NSTextField(labelWithString: "")
    private let statsButton = NSButton()

    private var isSidebarCollapsed = false
    private var showDetailedStats = false
    private var lastMetrics: ParsedDocument = .empty
    private var themeObserver: NSObjectProtocol?
    private var frameObserver: NSObjectProtocol?

    var currentText: String {
        textView.string
    }

    init(initialText: String, fileURL: URL?) {
        let (sv, tv, lm) = TyporaTextView.makeEditor()
        self.scrollView = sv
        self.textView = tv
        self.layoutManager = lm

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.minSize = NSSize(width: 640, height: 440)
        window.tabbingMode = .preferred
        window.center()

        super.init(window: window)
        window.delegate = self

        setupLayout()
        wireCallbacks()

        if let url = fileURL {
            sidebarVC.setFolder(url.deletingLastPathComponent(), activeFile: url)
        }

        textView.setMarkdownText(initialText)
        applyCurrentTheme()

        themeObserver = NotificationCenter.default.addObserver(
            forName: ThemeManager.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyCurrentTheme()
        }

        scrollView.postsFrameChangedNotifications = true
        frameObserver = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: scrollView,
            queue: .main
        ) { [weak self] _ in
            self?.textView.updateColumnInsets()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let observer = themeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = frameObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func updateFileURL(_ url: URL?) {
        if let url = url {
            sidebarVC.setFolder(url.deletingLastPathComponent(), activeFile: url)
        }
    }

    func loadMarkdown(_ text: String) {
        textView.setMarkdownText(text)
    }

    // MARK: - Layout Setup

    private func setupLayout() {
        guard let contentView = window?.contentView else { return }

        splitView.translatesAutoresizingMaskIntoConstraints = false
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        splitView.delegate = self

        // Left pane: Sidebar
        let sidebarView = sidebarVC.view
        sidebarView.translatesAutoresizingMaskIntoConstraints = true

        // Right pane: Editor + Subtle Bottom Status Bar
        editorPane.wantsLayer = true
        editorPane.translatesAutoresizingMaskIntoConstraints = true

        titlebarBackdrop.translatesAutoresizingMaskIntoConstraints = false
        titlebarBackdrop.wantsLayer = true

        scrollView.translatesAutoresizingMaskIntoConstraints = false

        statusBar.translatesAutoresizingMaskIntoConstraints = false
        statusBar.wantsLayer = true

        statusTopBorder.translatesAutoresizingMaskIntoConstraints = false
        statusTopBorder.wantsLayer = true

        configureIconButton(
            sidebarToggleButton,
            symbolName: "sidebar.left",
            fallbackTitle: "Sidebar",
            tooltip: "Toggle Sidebar (⌘⇧L)",
            action: #selector(toggleSidebar(_:))
        )

        configureIconButton(
            sourceModeButton,
            symbolName: "chevron.left.forwardslash.chevron.right",
            fallbackTitle: "</>",
            tooltip: "Toggle Source Code Mode (⌘/)",
            action: #selector(toggleSourceMode(_:))
        )

        modeBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        modeBadgeLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        modeBadgeLabel.alignment = .right

        statsButton.translatesAutoresizingMaskIntoConstraints = false
        statsButton.isBordered = false
        statsButton.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        statsButton.title = "0 words"
        statsButton.toolTip = "Click to toggle detailed statistics"
        statsButton.target = self
        statsButton.action = #selector(toggleStatsFormat(_:))

        statusBar.addSubview(statusTopBorder)
        statusBar.addSubview(sidebarToggleButton)
        statusBar.addSubview(sourceModeButton)
        statusBar.addSubview(modeBadgeLabel)
        statusBar.addSubview(statsButton)

        editorPane.addSubview(titlebarBackdrop)
        editorPane.addSubview(scrollView)
        editorPane.addSubview(statusBar)

        NSLayoutConstraint.activate([
            titlebarBackdrop.topAnchor.constraint(equalTo: editorPane.topAnchor),
            titlebarBackdrop.leadingAnchor.constraint(equalTo: editorPane.leadingAnchor),
            titlebarBackdrop.trailingAnchor.constraint(equalTo: editorPane.trailingAnchor),
            titlebarBackdrop.heightAnchor.constraint(equalToConstant: 28),

            scrollView.topAnchor.constraint(equalTo: titlebarBackdrop.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: editorPane.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: editorPane.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: statusBar.topAnchor),

            statusBar.leadingAnchor.constraint(equalTo: editorPane.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: editorPane.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: editorPane.bottomAnchor),
            statusBar.heightAnchor.constraint(equalToConstant: 28),

            statusTopBorder.topAnchor.constraint(equalTo: statusBar.topAnchor),
            statusTopBorder.leadingAnchor.constraint(equalTo: statusBar.leadingAnchor),
            statusTopBorder.trailingAnchor.constraint(equalTo: statusBar.trailingAnchor),
            statusTopBorder.heightAnchor.constraint(equalToConstant: 1),

            sidebarToggleButton.leadingAnchor.constraint(equalTo: statusBar.leadingAnchor, constant: 10),
            sidebarToggleButton.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),
            sidebarToggleButton.widthAnchor.constraint(equalToConstant: 26),
            sidebarToggleButton.heightAnchor.constraint(equalToConstant: 22),

            sourceModeButton.leadingAnchor.constraint(equalTo: sidebarToggleButton.trailingAnchor, constant: 6),
            sourceModeButton.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),
            sourceModeButton.widthAnchor.constraint(equalToConstant: 28),
            sourceModeButton.heightAnchor.constraint(equalToConstant: 22),

            statsButton.trailingAnchor.constraint(equalTo: statusBar.trailingAnchor, constant: -14),
            statsButton.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),

            modeBadgeLabel.trailingAnchor.constraint(equalTo: statsButton.leadingAnchor, constant: -12),
            modeBadgeLabel.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor)
        ])

        splitView.addArrangedSubview(sidebarView)
        splitView.addArrangedSubview(editorPane)
        splitView.setHoldingPriority(.defaultHigh, forSubviewAt: 0)
        splitView.setHoldingPriority(.defaultLow, forSubviewAt: 1)

        contentView.addSubview(splitView)
        NSLayoutConstraint.activate([
            splitView.topAnchor.constraint(equalTo: contentView.topAnchor),
            splitView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            splitView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            splitView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])

        splitView.setPosition(225, ofDividerAt: 0)
    }

    private func configureIconButton(
        _ button: NSButton,
        symbolName: String,
        fallbackTitle: String,
        tooltip: String,
        action: Selector
    ) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isBordered = false
        button.toolTip = tooltip
        button.target = self
        button.action = action
        if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: fallbackTitle) {
            button.image = img
            button.imagePosition = .imageOnly
            button.title = ""
        } else {
            button.title = fallbackTitle
            button.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .medium)
        }
    }

    private func wireCallbacks() {
        textView.onDocumentMetricsChanged = { [weak self] parsed in
            guard let self = self else { return }
            self.lastMetrics = parsed
            self.sidebarVC.updateHeadings(parsed.headings)
            self.refreshStatsLabel()
            if let doc = self.document as? MarkdownDocument {
                doc.content = self.textView.string
            }
        }

        textView.onActiveHeadingChanged = { [weak self] activeRange in
            self?.sidebarVC.updateActiveHeading(activeRange)
        }

        textView.onModeChanged = { [weak self] in
            self?.refreshModeIndicators()
        }

        sidebarVC.onSelectHeading = { [weak self] range in
            self?.textView.scrollToHeading(range: range)
        }

        sidebarVC.onOpenFile = { url in
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in }
        }

        sidebarVC.onOpenFolderRequested = { [weak self] in
            self?.openFolderPanel(nil)
        }

        sidebarVC.onNewNoteInFolder = { [weak self] folderURL in
            self?.createNewNote(in: folderURL)
        }
    }

    // MARK: - Theme & Indicators

    private func applyCurrentTheme() {
        let theme = ThemeManager.shared.currentTheme
        window?.appearance = theme.appearance
        window?.backgroundColor = theme.windowBackground
        editorPane.layer?.backgroundColor = theme.windowBackground.cgColor
        titlebarBackdrop.layer?.backgroundColor = theme.windowBackground.cgColor
        statusBar.layer?.backgroundColor = theme.statusBarBackground.cgColor
        statusTopBorder.layer?.backgroundColor = theme.sidebarBorder.cgColor

        sidebarToggleButton.contentTintColor = theme.mutedTextColor
        modeBadgeLabel.textColor = theme.accentColor
        statsButton.contentTintColor = theme.mutedTextColor

        sidebarVC.applyTheme(theme)
        textView.applyTheme(theme)
        textView.updateColumnInsets()
        refreshModeIndicators()
    }

    private func refreshModeIndicators() {
        let theme = ThemeManager.shared.currentTheme
        sourceModeButton.contentTintColor = textView.isSourceMode ? theme.accentColor : theme.mutedTextColor

        var badges: [String] = []
        if textView.isSourceMode { badges.append("Source") }
        if textView.isFocusMode { badges.append("Focus") }
        if textView.isTypewriterMode { badges.append("Typewriter") }
        modeBadgeLabel.stringValue = badges.joined(separator: " · ")
    }

    private func refreshStatsLabel() {
        if showDetailedStats {
            let lines = max(1, lastMetrics.lines.count)
            statsButton.title = "\(lastMetrics.characterCount) chars · \(lines) lines"
        } else {
            let wordLabel = lastMetrics.wordCount == 1 ? "word" : "words"
            if lastMetrics.readingMinutes > 0 {
                statsButton.title = "\(lastMetrics.wordCount) \(wordLabel) · \(lastMetrics.readingMinutes) min read"
            } else {
                statsButton.title = "\(lastMetrics.wordCount) \(wordLabel)"
            }
        }
    }

    // MARK: - Window Actions

    @objc func toggleSidebar(_ sender: Any?) {
        isSidebarCollapsed.toggle()
        sidebarVC.view.isHidden = isSidebarCollapsed
        if !isSidebarCollapsed {
            splitView.setPosition(225, ofDividerAt: 0)
        }
        splitView.adjustSubviews()
        textView.updateColumnInsets()
    }

    @objc func showOutlineSidebar(_ sender: Any?) {
        if isSidebarCollapsed {
            toggleSidebar(nil)
        }
        sidebarVC.selectMode(.outline)
    }

    @objc func showFilesSidebar(_ sender: Any?) {
        if isSidebarCollapsed {
            toggleSidebar(nil)
        }
        sidebarVC.selectMode(.files)
    }

    @objc func openFolderPanel(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Open Folder"
        panel.message = "Choose a folder of Markdown notes for the sidebar"

        let handler: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url, let self = self else { return }
            self.sidebarVC.setFolder(url)
            self.showFilesSidebar(nil)
        }

        if let window = window {
            panel.beginSheetModal(for: window, completionHandler: handler)
        } else {
            handler(panel.runModal())
        }
    }

    @objc func toggleSourceMode(_ sender: Any?) {
        textView.toggleSourceMode(sender)
    }

    @objc func toggleFocusMode(_ sender: Any?) {
        textView.toggleFocusMode(sender)
    }

    @objc func toggleTypewriterMode(_ sender: Any?) {
        textView.toggleTypewriterMode(sender)
    }

    @objc private func toggleStatsFormat(_ sender: Any?) {
        showDetailedStats.toggle()
        refreshStatsLabel()
    }

    private func createNewNote(in folderURL: URL) {
        let fm = FileManager.default
        var index = 1
        var targetURL = folderURL.appendingPathComponent("Untitled.md")
        while fm.fileExists(atPath: targetURL.path) {
            index += 1
            targetURL = folderURL.appendingPathComponent("Untitled \(index).md")
        }
        let starter = "# Untitled\n\n"
        try? starter.write(to: targetURL, atomically: true, encoding: .utf8)
        sidebarVC.refreshFolder()
        NSDocumentController.shared.openDocument(withContentsOf: targetURL, display: true) { _, _, _ in }
    }

    // MARK: - NSSplitViewDelegate & NSWindowDelegate

    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        175
    }

    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat {
        360
    }

    func splitView(_ splitView: NSSplitView, canCollapseSubview subview: NSView) -> Bool {
        subview === sidebarVC.view
    }

    func splitViewDidResizeSubviews(_ notification: Notification) {
        textView.updateColumnInsets()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        window?.makeFirstResponder(textView)
        textView.updateColumnInsets()
    }

    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        (document as? NSDocument)?.undoManager
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(toggleSourceMode(_:)):
            menuItem.state = textView.isSourceMode ? .on : .off
        case #selector(toggleFocusMode(_:)):
            menuItem.state = textView.isFocusMode ? .on : .off
        case #selector(toggleTypewriterMode(_:)):
            menuItem.state = textView.isTypewriterMode ? .on : .off
        case #selector(toggleSidebar(_:)):
            menuItem.title = isSidebarCollapsed ? "Show Sidebar" : "Hide Sidebar"
        default:
            break
        }
        return true
    }
}
