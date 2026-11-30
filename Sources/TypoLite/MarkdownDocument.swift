import AppKit
import UniformTypeIdentifiers

@objc(MarkdownDocument)
final class MarkdownDocument: NSDocument {
    var content: String = ""

    var editorWindowController: EditorWindowController? {
        windowControllers.first as? EditorWindowController
    }

    override class var autosavesInPlace: Bool {
        true
    }

    override func makeWindowControllers() {
        let wc = EditorWindowController(initialText: content, fileURL: fileURL)
        addWindowController(wc)
    }

    override var fileURL: URL? {
        didSet {
            editorWindowController?.updateFileURL(fileURL)
        }
    }

    override func data(ofType typeName: String) throws -> Data {
        if let latest = editorWindowController?.currentText {
            content = latest
        }
        guard let data = content.data(using: .utf8) else {
            throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteInapplicableStringEncodingError)
        }
        return data
    }

    override func read(from data: Data, ofType typeName: String) throws {
        if let utf8 = String(data: data, encoding: .utf8) {
            content = utf8
        } else if let latin1 = String(data: data, encoding: .isoLatin1) {
            content = latin1
        } else {
            throw NSError(domain: NSCocoaErrorDomain, code: NSFileReadInapplicableStringEncodingError)
        }
        editorWindowController?.loadMarkdown(content)
    }

    override func printOperation(withSettings printSettings: [NSPrintInfo.AttributeKey: Any]) throws -> NSPrintOperation {
        let info = printInfo.copy() as! NSPrintInfo
        info.dictionary().addEntries(from: printSettings)
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isHorizontallyCentered = true
        info.leftMargin = 54
        info.rightMargin = 54
        info.topMargin = 54
        info.bottomMargin = 54

        guard let textView = editorWindowController?.textView else {
            throw NSError(domain: NSCocoaErrorDomain, code: NSFeatureUnsupportedError)
        }
        return NSPrintOperation(view: textView, printInfo: info)
    }

    @objc func exportAsHTML(_ sender: Any?) {
        let markdown = editorWindowController?.currentText ?? content
        let docTitle = displayName ?? "Document"
        let theme = ThemeManager.shared.currentTheme
        let html = HTMLExporter.export(markdown: markdown, title: docTitle, theme: theme)

        let panel = NSSavePanel()
        panel.title = "Export as HTML"
        panel.nameFieldStringValue = (docTitle as NSString).deletingPathExtension + ".html"
        panel.allowedContentTypes = [.html]
        panel.canCreateDirectories = true

        let writeBlock: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try html.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                NSAlert(error: error).runModal()
            }
        }

        if let window = editorWindowController?.window {
            panel.beginSheetModal(for: window, completionHandler: writeBlock)
        } else {
            writeBlock(panel.runModal())
        }
    }
}

final class TypoLiteDocumentController: NSDocumentController {
    override var defaultType: String? {
        "net.daringfireball.markdown"
    }

    override var documentClassNames: [String] {
        ["MarkdownDocument"]
    }

    override func documentClass(forType typeName: String) -> AnyClass? {
        MarkdownDocument.self
    }

    override func typeForContents(of url: URL) throws -> String {
        "net.daringfireball.markdown"
    }
}
