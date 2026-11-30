import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let documentController = TypoLiteDocumentController()
    private var didShowInitialDocument = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        _ = documentController
        NSApp.mainMenu = MenuBuilder.buildMainMenu(delegate: self)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.documentController.documents.isEmpty && !self.didShowInitialDocument {
                self.didShowInitialDocument = true
                self.openQuickStartGuide(nil)
            }
        }
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            documentController.newDocument(nil)
        }
        return true
    }

    // MARK: - Theme & Zoom Actions

    @objc func selectThemeMenuItem(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let id = EditorThemeID(rawValue: raw) else { return }
        ThemeManager.shared.selectTheme(id)
    }

    @objc func zoomIn(_ sender: Any?) {
        ThemeManager.shared.adjustFontSize(delta: 1)
    }

    @objc func zoomOut(_ sender: Any?) {
        ThemeManager.shared.adjustFontSize(delta: -1)
    }

    @objc func resetZoom(_ sender: Any?) {
        ThemeManager.shared.resetFontSize()
    }

    @objc func openQuickStartGuide(_ sender: Any?) {
        do {
            if let doc = try documentController.makeUntitledDocument(ofType: "net.daringfireball.markdown") as? MarkdownDocument {
                doc.content = Self.quickStartMarkdown
                documentController.addDocument(doc)
                doc.makeWindowControllers()
                doc.showWindows()
                doc.updateChangeCount(.changeCleared)
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(selectThemeMenuItem(_:)),
           let raw = menuItem.representedObject as? String {
            menuItem.state = (raw == ThemeManager.shared.currentThemeID.rawValue) ? .on : .off
        }
        return true
    }

    private static let quickStartMarkdown = """
    # Welcome to TypoLite

    A tiny, distraction-free native macOS Markdown editor inspired by **Typora**.

    Click anywhere on a formatted line to edit its Markdown syntax directly — move the cursor away and it *renders seamlessly in place*.

    ## Seamless Live Preview

    Try moving your cursor onto **bold text**, *italic emphasis*, ~~strikethrough~~, `inline code`, or [a clickable link](https://daringfireball.net/projects/markdown/) (hold **⌘ + Click** to open links).

    > "Simplicity is the ultimate sophistication." — Click this quote to reveal its `>` marker.

    ## Interactive Checklists & Lists

    Click any checkbox directly to toggle it:

    - [x] Distraction-free centered writing canvas
    - [x] Seamless live preview (no split pane!)
    - [ ] Try **Source Code Mode** with `⌘/`
    - [ ] Try **Focus Mode** (`⌘⇧F`) and **Typewriter Mode** (`⌘⇧T`)
    - [ ] Switch themes in the **Themes** menu (GitHub, Newsprint, Night, Gothic)

    Press **Enter** inside any list to continue it automatically, or **Tab** / **Shift+Tab** to indent.

    ## Code Blocks

    ```swift
    struct TypoLite {
        let fast = true
        let native = "AppKit + Swift"

        func write(thoughts: String) -> String {
            return "# " + thoughts
        }
    }
    ```

    ## Tables & Dividers

    | Shortcut | Action |
    | --- | --- |
    | `⌘1` – `⌘6` | Headings 1–6 (`⌘0` for paragraph) |
    | `⌘B` / `⌘I` / `⌘E` | Bold / Italic / Inline Code |
    | `⌘K` | Insert Link (auto-uses clipboard URL) |
    | `⌘⇧L` | Toggle Outline & Files Sidebar |
    | `⌘/` | Toggle Source Code Mode |
    | `⌘⇧E` | Export Styled HTML |

    ---

    Press `⌘N` for a blank document, or `⌘O` to open any `.md` file on your Mac.
    """
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let appDelegate = AppDelegate()
app.delegate = appDelegate
app.run()
