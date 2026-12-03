# TypoLite

A tiny, zero-dependency, native macOS Markdown editor inspired by **Typora**, built in Swift + AppKit.

> [!NOTE]
> **Vibecoded Project:** This app is largely **vibecoded** (built with AI assistance as a lightweight, experimental project). It is provided as-is without guarantees—expect occasional quirks or rough edges, and always keep backups of important files. Issues, forks, and pull requests are welcome!

## Highlights

- **Seamless Live Preview (WYSIWYM)** — Single distraction-free writing canvas with no split pane. Markdown markers (`#`, `**`, `*`, `~~`, `` ` ``, `> `, `- `, `[text](url)`) render cleanly in place and reveal automatically when your cursor enters them.
- **Interactive Markdown Blocks**
  - Headings (`H1`–`H6`) with live **Outline** sidebar navigation
  - **Clickable task checkboxes** (`- [ ]` / `- [x]`) right in the editor
  - **Fenced code blocks** with rounded cards and lightweight syntax highlighting
  - **Inline code pills**, **blockquotes** with left accent bars, **tables**, and **horizontal rules**
  - **⌘ + Click** on links to open them in your browser (regular click edits them)
- **Typora Modes**
  - **Source Code Mode** (`⌘/`) — raw monospace Markdown with syntax highlighting
  - **Focus Mode** (`⌘⇧F`) — dims everything except the current paragraph or code block
  - **Typewriter Mode** (`⌘⇧T`) — keeps the active line vertically centered
- **4 Curated Themes** — **GitHub**, **Newsprint** (warm serif paper), **Night** (dark slate), and **Gothic**
- **Native macOS Document App** — Multi-window & native tabs, auto-save, full Undo/Redo, Find & Replace bar (`⌘F` / `⌘⌥F`), Folder sidebar, **Export as HTML** (`⌘⇧E`), and Print / Save as PDF (`⌘P`).

## Build on macOS

Requires macOS 12+ and Apple's Command Line Tools (`xcode-select --install`). No Xcode project or external packages needed.

```bash
cd TypoLite
chmod +x build.sh
./build.sh --run
```

### Build Options

- `./build.sh` — builds `build/TypoLite.app` for your Mac's architecture (Apple Silicon or Intel)
- `./build.sh --run` — builds and launches `TypoLite.app`
- `./build.sh --install` — builds and installs to `/Applications/TypoLite.app`
- `./build.sh --universal` — builds a Universal (`arm64` + `x86_64`) `.app` bundle
- `swift run` — also works directly via Swift Package Manager (`Package.swift`)

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘1` – `⌘6` | Heading 1–6 (`⌘0` for Paragraph) |
| `⌘B` / `⌘I` | **Bold** / *Italic* |
| `⌘⇧X` / `⌘E` | ~~Strikethrough~~ / `Inline Code` |
| `⌘K` | Insert Link (auto-fills clipboard URL) |
| `⌘⌥Q` | Blockquote |
| `⌘⌥C` | Fenced Code Block |
| `⌘⌥L` / `⌘⌥O` / `⌘⌥T` | Bullet / Ordered / Task List |
| `⌘⌥-` | Horizontal Rule |
| `⌘⇧L` | Toggle Sidebar (Outline & Files) |
| `⌘/` | Source Code Mode |
| `⌘⇧F` | Focus Mode |
| `⌘⇧T` | Typewriter Mode |
| `⌘+` / `⌘-` / `⌘⌥0` | Zoom In / Out / Reset |
| `⌘⇧E` | Export Styled HTML |
| `⌘⇧C` | Copy as HTML |

## Project Structure

```text
TypoLite/
├── Package.swift
├── build.sh
├── Resources/
│   └── Info.plist
├── scripts/
│   └── generate_icon.swift
└── Sources/TypoLite/
    ├── main.swift                   # App bootstrap, AppDelegate, Quick Start guide
    ├── Theme.swift                  # GitHub, Newsprint, Night, Gothic themes & zoom
    ├── MarkdownModel.swift          # AST types & custom NSAttributedString keys
    ├── MarkdownParser.swift         # UTF-16 NSRange-safe block & inline parser
    ├── MarkdownStyler.swift         # Seamless WYSIWYM styling, Focus & Source modes
    ├── TyporaLayoutManager.swift    # Custom drawing (code cards, quotes, pills, checkboxes)
    ├── TyporaTextView.swift         # TextKit 1 editor, smart Enter/Tab, shortcuts, clicks
    ├── SidebarViewController.swift  # Collapsible Outline & Folder File Tree
    ├── EditorWindowController.swift # Unified window, split view, subtle status bar
    ├── MarkdownDocument.swift       # NSDocument read/write, print/PDF, HTML export
    ├── HTMLExporter.swift           # Self-contained themed HTML5 exporter
    └── MenuBuilder.swift            # Complete Typora-style macOS menu bar
```
