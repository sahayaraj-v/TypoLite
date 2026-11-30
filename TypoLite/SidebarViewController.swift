import AppKit

final class SidebarViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    enum Mode: Int {
        case outline = 0
        case files = 1
    }

    var onSelectHeading: ((NSRange) -> Void)?
    var onOpenFile: ((URL) -> Void)?
    var onOpenFolderRequested: (() -> Void)?
    var onNewNoteInFolder: ((URL) -> Void)?

    private(set) var mode: Mode = .outline
    private var headings: [HeadingItem] = []
    private var activeHeadingRange: NSRange?
    private var folderURL: URL?
    private var files: [URL] = []
    private var currentFileURL: URL?
    private var theme: EditorTheme = ThemeManager.shared.currentTheme

    private let headerContainer = NSView()
    private let segmentedControl = NSSegmentedControl(labels: ["Outline", "Files"], trackingMode: .selectOne, target: nil, action: nil)
    private let tableView = NSTableView()
    private let scrollView = NSScrollView()
    private let emptyLabel = NSTextField(labelWithString: "No headings yet")
    private let footerContainer = NSView()
    private let folderButton = NSButton(title: "Open Folder…", target: nil, action: nil)
    private let newFileButton = NSButton(title: "+ Note", target: nil, action: nil)
    private let rightBorder = NSView()

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 230, height: 600))
        root.wantsLayer = true
        self.view = root
        setupUI()
        applyTheme(theme)
    }

    private func setupUI() {
        headerContainer.translatesAutoresizingMaskIntoConstraints = false
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        footerContainer.translatesAutoresizingMaskIntoConstraints = false
        folderButton.translatesAutoresizingMaskIntoConstraints = false
        newFileButton.translatesAutoresizingMaskIntoConstraints = false
        rightBorder.translatesAutoresizingMaskIntoConstraints = false

        segmentedControl.selectedSegment = 0
        segmentedControl.segmentStyle = .rounded
        segmentedControl.controlSize = .small
        segmentedControl.target = self
        segmentedControl.action = #selector(modeSegmentChanged(_:))

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("SidebarColumn"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .regular
        tableView.intercellSpacing = NSSize(width: 0, height: 2)
        tableView.rowHeight = 26
        tableView.style = .plain
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(tableRowClicked(_:))

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false

        emptyLabel.alignment = .center
        emptyLabel.font = NSFont.systemFont(ofSize: 12)
        emptyLabel.isHidden = true

        folderButton.bezelStyle = .recessed
        folderButton.controlSize = .small
        folderButton.isBordered = false
        folderButton.target = self
        folderButton.action = #selector(openFolderClicked(_:))

        newFileButton.bezelStyle = .recessed
        newFileButton.controlSize = .small
        newFileButton.isBordered = false
        newFileButton.target = self
        newFileButton.action = #selector(newNoteClicked(_:))

        rightBorder.wantsLayer = true

        headerContainer.addSubview(segmentedControl)
        footerContainer.addSubview(folderButton)
        footerContainer.addSubview(newFileButton)

        view.addSubview(headerContainer)
        view.addSubview(scrollView)
        view.addSubview(emptyLabel)
        view.addSubview(footerContainer)
        view.addSubview(rightBorder)

        NSLayoutConstraint.activate([
            headerContainer.topAnchor.constraint(equalTo: view.topAnchor, constant: 34),
            headerContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerContainer.heightAnchor.constraint(equalToConstant: 36),

            segmentedControl.centerXAnchor.constraint(equalTo: headerContainer.centerXAnchor),
            segmentedControl.centerYAnchor.constraint(equalTo: headerContainer.centerYAnchor),
            segmentedControl.widthAnchor.constraint(equalToConstant: 170),

            scrollView.topAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: 4),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            scrollView.bottomAnchor.constraint(equalTo: footerContainer.topAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: scrollView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: scrollView.centerYAnchor, constant: -20),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),

            footerContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            footerContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            footerContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            footerContainer.heightAnchor.constraint(equalToConstant: 32),

            folderButton.leadingAnchor.constraint(equalTo: footerContainer.leadingAnchor, constant: 10),
            folderButton.centerYAnchor.constraint(equalTo: footerContainer.centerYAnchor),

            newFileButton.trailingAnchor.constraint(equalTo: footerContainer.trailingAnchor, constant: -10),
            newFileButton.centerYAnchor.constraint(equalTo: footerContainer.centerYAnchor),

            rightBorder.topAnchor.constraint(equalTo: view.topAnchor),
            rightBorder.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            rightBorder.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rightBorder.widthAnchor.constraint(equalToConstant: 1)
        ])

        updateFooterVisibility()
    }

    // MARK: - Public Updates

    func applyTheme(_ theme: EditorTheme) {
        self.theme = theme
        view.layer?.backgroundColor = theme.sidebarBackground.cgColor
        rightBorder.layer?.backgroundColor = theme.sidebarBorder.cgColor
        emptyLabel.textColor = theme.mutedTextColor
        folderButton.contentTintColor = theme.mutedTextColor
        newFileButton.contentTintColor = theme.accentColor
        tableView.reloadData()
    }

    func selectMode(_ newMode: Mode) {
        mode = newMode
        segmentedControl.selectedSegment = newMode.rawValue
        updateFooterVisibility()
        reloadContent()
    }

    func updateHeadings(_ newHeadings: [HeadingItem]) {
        guard headings != newHeadings else { return }
        headings = newHeadings
        if mode == .outline {
            reloadContent()
        }
    }

    func updateActiveHeading(_ range: NSRange?) {
        guard activeHeadingRange != range else { return }
        activeHeadingRange = range
        if mode == .outline {
            tableView.reloadData()
        }
    }

    func setFolder(_ url: URL?, activeFile: URL? = nil) {
        if let active = activeFile {
            currentFileURL = active
        }
        if let dir = url {
            folderURL = dir
            loadFiles(in: dir)
        }
        updateFooterVisibility()
        if mode == .files {
            reloadContent()
        }
    }

    func refreshFolder() {
        if let dir = folderURL {
            loadFiles(in: dir)
            if mode == .files {
                reloadContent()
            }
        }
    }

    private func loadFiles(in directory: URL) {
        let fm = FileManager.default
        let allowedExts = Set(["md", "markdown", "mdown", "mkd", "txt"])
        guard let items = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) else {
            files = []
            return
        }

        files = items.filter { url in
            let ext = url.pathExtension.lowercased()
            return allowedExts.contains(ext)
        }.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    private func reloadContent() {
        tableView.reloadData()
        switch mode {
        case .outline:
            emptyLabel.stringValue = "No headings yet.\nType # to add one."
            emptyLabel.isHidden = !headings.isEmpty
        case .files:
            if folderURL == nil {
                emptyLabel.stringValue = "Save a file or click\nOpen Folder… below."
                emptyLabel.isHidden = false
            } else if files.isEmpty {
                emptyLabel.stringValue = "No Markdown files\nin this folder."
                emptyLabel.isHidden = false
            } else {
                emptyLabel.isHidden = true
            }
        }
    }

    private func updateFooterVisibility() {
        footerContainer.isHidden = (mode != .files)
        newFileButton.isHidden = (folderURL == nil)
    }

    // MARK: - Actions

    @objc private func modeSegmentChanged(_ sender: NSSegmentedControl) {
        if let newMode = Mode(rawValue: sender.selectedSegment) {
            mode = newMode
            updateFooterVisibility()
            reloadContent()
        }
    }

    @objc private func tableRowClicked(_ sender: NSTableView) {
        let row = sender.clickedRow >= 0 ? sender.clickedRow : sender.selectedRow
        guard row >= 0 else { return }

        switch mode {
        case .outline:
            guard row < headings.count else { return }
            onSelectHeading?(headings[row].range)
        case .files:
            guard row < files.count else { return }
            onOpenFile?(files[row])
        }
    }

    @objc private func openFolderClicked(_ sender: Any?) {
        onOpenFolderRequested?()
    }

    @objc private func newNoteClicked(_ sender: Any?) {
        if let dir = folderURL {
            onNewNoteInFolder?(dir)
        }
    }

    // MARK: - NSTableViewDataSource & Delegate

    func numberOfRows(in tableView: NSTableView) -> Int {
        switch mode {
        case .outline: return headings.count
        case .files: return files.count
        }
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cellID = NSUserInterfaceItemIdentifier("SidebarCell")
        let container: NSTableCellView
        let label: NSTextField

        if let existing = tableView.makeView(withIdentifier: cellID, owner: self) as? NSTableCellView,
           let tf = existing.textField {
            container = existing
            label = tf
        } else {
            container = NSTableCellView()
            container.identifier = cellID
            label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingTail
            container.addSubview(label)
            container.textField = label

            let leading = label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 10)
            leading.identifier = "indent"
            NSLayoutConstraint.activate([
                leading,
                label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
                label.centerYAnchor.constraint(equalTo: container.centerYAnchor)
            ])
        }

        let leadingConstraint = container.constraints.first { $0.identifier == "indent" }

        switch mode {
        case .outline:
            guard row < headings.count else { return container }
            let item = headings[row]
            let isActive = (activeHeadingRange == item.range)
            label.stringValue = item.title
            let size: CGFloat = item.level == 1 ? 13 : (item.level == 2 ? 12.5 : 12)
            let weight: NSFont.Weight = isActive ? .semibold : (item.level == 1 ? .medium : .regular)
            label.font = NSFont.systemFont(ofSize: size, weight: weight)
            label.textColor = isActive ? theme.accentColor : (item.level <= 2 ? theme.textColor : theme.mutedTextColor)
            leadingConstraint?.constant = CGFloat(8 + (item.level - 1) * 12)

        case .files:
            guard row < files.count else { return container }
            let url = files[row]
            let isCurrent = (url.standardizedFileURL == currentFileURL?.standardizedFileURL)
            label.stringValue = url.lastPathComponent
            label.font = NSFont.systemFont(ofSize: 12.5, weight: isCurrent ? .semibold : .regular)
            label.textColor = isCurrent ? theme.accentColor : theme.textColor
            leadingConstraint?.constant = 10
        }

        return container
    }
}
