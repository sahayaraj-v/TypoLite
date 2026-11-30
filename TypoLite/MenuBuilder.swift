import AppKit

enum MenuBuilder {
    static func buildMainMenu(delegate: AppDelegate) -> NSMenu {
        let mainMenu = NSMenu()

        // 1. App Menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "TypoLite")
        appMenu.addItem(withTitle: "About TypoLite", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let servicesItem = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        let servicesMenu = NSMenu(title: "Services")
        servicesItem.submenu = servicesMenu
        NSApp.servicesMenu = servicesMenu
        appMenu.addItem(servicesItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide TypoLite", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit TypoLite", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // 2. File Menu
        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(withTitle: "New", action: #selector(NSDocumentController.newDocument(_:)), keyEquivalent: "n")
        fileMenu.addItem(withTitle: "Open…", action: #selector(NSDocumentController.openDocument(_:)), keyEquivalent: "o")
        let openFolder = fileMenu.addItem(withTitle: "Open Folder…", action: #selector(EditorWindowController.openFolderPanel(_:)), keyEquivalent: "O")
        openFolder.keyEquivalentModifierMask = [.command, .shift]

        let openRecentItem = NSMenuItem(title: "Open Recent", action: nil, keyEquivalent: "")
        let openRecentMenu = NSMenu(title: "Open Recent")
        openRecentMenu.addItem(withTitle: "Clear Menu", action: #selector(NSDocumentController.clearRecentDocuments(_:)), keyEquivalent: "")
        openRecentItem.submenu = openRecentMenu
        fileMenu.addItem(openRecentItem)

        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileMenu.addItem(withTitle: "Save", action: #selector(NSDocument.save(_:)), keyEquivalent: "s")
        let saveAs = fileMenu.addItem(withTitle: "Save As…", action: #selector(NSDocument.saveAs(_:)), keyEquivalent: "S")
        saveAs.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(withTitle: "Revert to Saved", action: #selector(NSDocument.revertToSaved(_:)), keyEquivalent: "")
        fileMenu.addItem(.separator())
        let exportHTML = fileMenu.addItem(withTitle: "Export as HTML…", action: #selector(MarkdownDocument.exportAsHTML(_:)), keyEquivalent: "E")
        exportHTML.keyEquivalentModifierMask = [.command, .shift]
        fileMenu.addItem(withTitle: "Print / Save as PDF…", action: #selector(NSDocument.printDocument(_:)), keyEquivalent: "p")
        fileItem.submenu = fileMenu
        mainMenu.addItem(fileItem)

        // 3. Edit Menu
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        let copyHTML = editMenu.addItem(withTitle: "Copy as HTML", action: #selector(TyporaTextView.copyAsHTML(_:)), keyEquivalent: "C")
        copyHTML.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())

        let findItem = NSMenuItem(title: "Find", action: nil, keyEquivalent: "")
        let findMenu = NSMenu(title: "Find")
        let findOpen = findMenu.addItem(withTitle: "Find…", action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "f")
        findOpen.tag = NSTextFinder.Action.showFindInterface.rawValue
        let findReplace = findMenu.addItem(withTitle: "Find and Replace…", action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "f")
        findReplace.keyEquivalentModifierMask = [.command, .option]
        findReplace.tag = NSTextFinder.Action.showReplaceInterface.rawValue
        let findNext = findMenu.addItem(withTitle: "Find Next", action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "g")
        findNext.tag = NSTextFinder.Action.nextMatch.rawValue
        let findPrev = findMenu.addItem(withTitle: "Find Previous", action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "G")
        findPrev.keyEquivalentModifierMask = [.command, .shift]
        findPrev.tag = NSTextFinder.Action.previousMatch.rawValue
        let useSelection = findMenu.addItem(withTitle: "Use Selection for Find", action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "e")
        useSelection.keyEquivalentModifierMask = [.command, .option]
        useSelection.tag = NSTextFinder.Action.setSearchString.rawValue
        findItem.submenu = findMenu
        editMenu.addItem(findItem)

        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        // 4. Paragraph Menu (Typora-style)
        let paraItem = NSMenuItem()
        let paraMenu = NSMenu(title: "Paragraph")
        paraMenu.addItem(withTitle: "Heading 1", action: #selector(TyporaTextView.setHeading1(_:)), keyEquivalent: "1")
        paraMenu.addItem(withTitle: "Heading 2", action: #selector(TyporaTextView.setHeading2(_:)), keyEquivalent: "2")
        paraMenu.addItem(withTitle: "Heading 3", action: #selector(TyporaTextView.setHeading3(_:)), keyEquivalent: "3")
        paraMenu.addItem(withTitle: "Heading 4", action: #selector(TyporaTextView.setHeading4(_:)), keyEquivalent: "4")
        paraMenu.addItem(withTitle: "Heading 5", action: #selector(TyporaTextView.setHeading5(_:)), keyEquivalent: "5")
        paraMenu.addItem(withTitle: "Heading 6", action: #selector(TyporaTextView.setHeading6(_:)), keyEquivalent: "6")
        paraMenu.addItem(withTitle: "Paragraph", action: #selector(TyporaTextView.setParagraph(_:)), keyEquivalent: "0")
        paraMenu.addItem(.separator())

        let quote = paraMenu.addItem(withTitle: "Quote", action: #selector(TyporaTextView.toggleBlockquote(_:)), keyEquivalent: "q")
        quote.keyEquivalentModifierMask = [.command, .option]
        let codeBlock = paraMenu.addItem(withTitle: "Code Fences", action: #selector(TyporaTextView.insertCodeBlock(_:)), keyEquivalent: "c")
        codeBlock.keyEquivalentModifierMask = [.command, .option]
        let table = paraMenu.addItem(withTitle: "Table", action: #selector(TyporaTextView.insertTable(_:)), keyEquivalent: "t")
        table.keyEquivalentModifierMask = [.command, .option, .shift]
        let hr = paraMenu.addItem(withTitle: "Horizontal Line", action: #selector(TyporaTextView.insertHorizontalRule(_:)), keyEquivalent: "-")
        hr.keyEquivalentModifierMask = [.command, .option]
        paraMenu.addItem(.separator())

        let bullet = paraMenu.addItem(withTitle: "Unordered List", action: #selector(TyporaTextView.toggleBulletList(_:)), keyEquivalent: "l")
        bullet.keyEquivalentModifierMask = [.command, .option]
        let ordered = paraMenu.addItem(withTitle: "Ordered List", action: #selector(TyporaTextView.toggleOrderedList(_:)), keyEquivalent: "o")
        ordered.keyEquivalentModifierMask = [.command, .option]
        let task = paraMenu.addItem(withTitle: "Task List", action: #selector(TyporaTextView.toggleTaskList(_:)), keyEquivalent: "t")
        task.keyEquivalentModifierMask = [.command, .option]

        paraItem.submenu = paraMenu
        mainMenu.addItem(paraItem)

        // 5. Format Menu
        let formatItem = NSMenuItem()
        let formatMenu = NSMenu(title: "Format")
        formatMenu.addItem(withTitle: "Strong (Bold)", action: #selector(TyporaTextView.toggleBold(_:)), keyEquivalent: "b")
        formatMenu.addItem(withTitle: "Emphasis (Italic)", action: #selector(TyporaTextView.toggleItalic(_:)), keyEquivalent: "i")
        let strike = formatMenu.addItem(withTitle: "Strikethrough", action: #selector(TyporaTextView.toggleStrikethrough(_:)), keyEquivalent: "X")
        strike.keyEquivalentModifierMask = [.command, .shift]
        formatMenu.addItem(withTitle: "Inline Code", action: #selector(TyporaTextView.toggleInlineCode(_:)), keyEquivalent: "e")
        formatMenu.addItem(withTitle: "Hyperlink", action: #selector(TyporaTextView.insertLink(_:)), keyEquivalent: "k")
        formatMenu.addItem(.separator())
        formatMenu.addItem(withTitle: "Clear Format", action: #selector(TyporaTextView.clearInlineFormat(_:)), keyEquivalent: "\\")
        formatItem.submenu = formatMenu
        mainMenu.addItem(formatItem)

        // 6. View Menu
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        let toggleSidebar = viewMenu.addItem(withTitle: "Toggle Sidebar", action: #selector(EditorWindowController.toggleSidebar(_:)), keyEquivalent: "L")
        toggleSidebar.keyEquivalentModifierMask = [.command, .shift]
        let showOutline = viewMenu.addItem(withTitle: "Outline", action: #selector(EditorWindowController.showOutlineSidebar(_:)), keyEquivalent: "1")
        showOutline.keyEquivalentModifierMask = [.command, .control]
        let showFiles = viewMenu.addItem(withTitle: "File Tree", action: #selector(EditorWindowController.showFilesSidebar(_:)), keyEquivalent: "2")
        showFiles.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(.separator())

        viewMenu.addItem(withTitle: "Source Code Mode", action: #selector(EditorWindowController.toggleSourceMode(_:)), keyEquivalent: "/")
        let focusItem = viewMenu.addItem(withTitle: "Focus Mode", action: #selector(EditorWindowController.toggleFocusMode(_:)), keyEquivalent: "F")
        focusItem.keyEquivalentModifierMask = [.command, .shift]
        let typewriterItem = viewMenu.addItem(withTitle: "Typewriter Mode", action: #selector(EditorWindowController.toggleTypewriterMode(_:)), keyEquivalent: "T")
        typewriterItem.keyEquivalentModifierMask = [.command, .shift]
        viewMenu.addItem(.separator())

        let zoomIn = viewMenu.addItem(withTitle: "Zoom In", action: #selector(AppDelegate.zoomIn(_:)), keyEquivalent: "=")
        zoomIn.target = delegate
        let zoomOut = viewMenu.addItem(withTitle: "Zoom Out", action: #selector(AppDelegate.zoomOut(_:)), keyEquivalent: "-")
        zoomOut.target = delegate
        let zoomReset = viewMenu.addItem(withTitle: "Actual Size", action: #selector(AppDelegate.resetZoom(_:)), keyEquivalent: "0")
        zoomReset.keyEquivalentModifierMask = [.command, .option]
        zoomReset.target = delegate
        viewMenu.addItem(.separator())

        let fullScreen = viewMenu.addItem(withTitle: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        // 7. Themes Menu
        let themesItem = NSMenuItem()
        let themesMenu = NSMenu(title: "Themes")
        for themeID in EditorThemeID.allCases {
            let item = NSMenuItem(
                title: themeID.displayName,
                action: #selector(AppDelegate.selectThemeMenuItem(_:)),
                keyEquivalent: ""
            )
            item.target = delegate
            item.representedObject = themeID.rawValue
            themesMenu.addItem(item)
        }
        themesItem.submenu = themesMenu
        mainMenu.addItem(themesItem)

        // 8. Window Menu
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowMenu.addItem(.separator())
        windowMenu.addItem(withTitle: "Merge All Windows", action: #selector(NSWindow.mergeAllWindows(_:)), keyEquivalent: "")
        windowMenu.addItem(withTitle: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        windowItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu
        mainMenu.addItem(windowItem)

        // 9. Help Menu
        let helpItem = NSMenuItem()
        let helpMenu = NSMenu(title: "Help")
        let guideItem = helpMenu.addItem(withTitle: "Open Quick Start Guide", action: #selector(AppDelegate.openQuickStartGuide(_:)), keyEquivalent: "")
        guideItem.target = delegate
        helpItem.submenu = helpMenu
        NSApp.helpMenu = helpMenu
        mainMenu.addItem(helpItem)

        return mainMenu
    }
}
