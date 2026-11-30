import AppKit

enum EditorThemeID: String, CaseIterable {
    case github = "github"
    case newsprint = "newsprint"
    case night = "night"
    case gothic = "gothic"

    var displayName: String {
        switch self {
        case .github: return "GitHub"
        case .newsprint: return "Newsprint"
        case .night: return "Night"
        case .gothic: return "Gothic"
        }
    }
}

struct EditorTheme {
    let id: EditorThemeID
    let name: String
    let isDark: Bool
    let windowBackground: NSColor
    let sidebarBackground: NSColor
    let sidebarBorder: NSColor
    let statusBarBackground: NSColor
    let textColor: NSColor
    let headingColor: NSColor
    let mutedTextColor: NSColor
    let syntaxColor: NSColor
    let accentColor: NSColor
    let linkColor: NSColor
    let codeTextColor: NSColor
    let codeBackgroundColor: NSColor
    let codeBorderColor: NSColor
    let inlineCodeBackground: NSColor
    let codeKeywordColor: NSColor
    let codeStringColor: NSColor
    let codeCommentColor: NSColor
    let codeNumberColor: NSColor
    let blockquoteBarColor: NSColor
    let blockquoteTextColor: NSColor
    let hrColor: NSColor
    let selectionColor: NSColor
    let bodyFontName: String?
    let baseFontSize: CGFloat

    var appearance: NSAppearance? {
        NSAppearance(named: isDark ? .darkAqua : .aqua)
    }

    func bodyFont(size: CGFloat, weight: NSFont.Weight = .regular, italic: Bool = false) -> NSFont {
        var font: NSFont
        if let name = bodyFontName, let custom = NSFont(name: name, size: size) {
            font = custom
            var traits: NSFontTraitMask = []
            if weight.rawValue >= NSFont.Weight.semibold.rawValue {
                traits.insert(.boldFontMask)
            }
            if italic {
                traits.insert(.italicFontMask)
            }
            if !traits.isEmpty {
                font = NSFontManager.shared.convert(font, toHaveTrait: traits)
            }
        } else {
            font = NSFont.systemFont(ofSize: size, weight: weight)
            if italic {
                font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
            }
        }
        return font
    }

    func headingFont(level: Int, sizeOffset: CGFloat) -> NSFont {
        let base = max(11, baseFontSize + sizeOffset)
        let multiplier: CGFloat
        let weight: NSFont.Weight
        switch level {
        case 1:
            multiplier = 1.95
            weight = .bold
        case 2:
            multiplier = 1.52
            weight = .bold
        case 3:
            multiplier = 1.28
            weight = .semibold
        case 4:
            multiplier = 1.12
            weight = .semibold
        case 5:
            multiplier = 1.02
            weight = .semibold
        default:
            multiplier = 0.96
            weight = .medium
        }
        return bodyFont(size: base * multiplier, weight: weight)
    }

    func monoFont(size: CGFloat) -> NSFont {
        if let sfMono = NSFont(name: "SFMono-Regular", size: size) {
            return sfMono
        }
        if let menlo = NSFont(name: "Menlo-Regular", size: size) {
            return menlo
        }
        return NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    static func theme(for id: EditorThemeID) -> EditorTheme {
        switch id {
        case .github:
            return EditorTheme(
                id: .github,
                name: "GitHub",
                isDark: false,
                windowBackground: NSColor(hex: 0xFFFFFF),
                sidebarBackground: NSColor(hex: 0xF7F8FA),
                sidebarBorder: NSColor(hex: 0xE5E7EB),
                statusBarBackground: NSColor(hex: 0xFAFAFB),
                textColor: NSColor(hex: 0x24292F),
                headingColor: NSColor(hex: 0x111827),
                mutedTextColor: NSColor(hex: 0x6E7781),
                syntaxColor: NSColor(hex: 0x9CA3AF),
                accentColor: NSColor(hex: 0x2563EB),
                linkColor: NSColor(hex: 0x0969DA),
                codeTextColor: NSColor(hex: 0x24292F),
                codeBackgroundColor: NSColor(hex: 0xF6F8FA),
                codeBorderColor: NSColor(hex: 0xE1E4E8),
                inlineCodeBackground: NSColor(hex: 0xEFF1F3),
                codeKeywordColor: NSColor(hex: 0xCF222E),
                codeStringColor: NSColor(hex: 0x0A3069),
                codeCommentColor: NSColor(hex: 0x6E7781),
                codeNumberColor: NSColor(hex: 0x0550AE),
                blockquoteBarColor: NSColor(hex: 0xD0D7DE),
                blockquoteTextColor: NSColor(hex: 0x57606A),
                hrColor: NSColor(hex: 0xD8DEE4),
                selectionColor: NSColor(hex: 0x2563EB, alpha: 0.18),
                bodyFontName: nil,
                baseFontSize: 16
            )

        case .newsprint:
            return EditorTheme(
                id: .newsprint,
                name: "Newsprint",
                isDark: false,
                windowBackground: NSColor(hex: 0xF8F5EE),
                sidebarBackground: NSColor(hex: 0xF1ECE2),
                sidebarBorder: NSColor(hex: 0xDDD6C7),
                statusBarBackground: NSColor(hex: 0xF3EFE6),
                textColor: NSColor(hex: 0x2B2927),
                headingColor: NSColor(hex: 0x1A1816),
                mutedTextColor: NSColor(hex: 0x7A7368),
                syntaxColor: NSColor(hex: 0xA69E91),
                accentColor: NSColor(hex: 0x9A5B25),
                linkColor: NSColor(hex: 0x8C4A1C),
                codeTextColor: NSColor(hex: 0x35312D),
                codeBackgroundColor: NSColor(hex: 0xEFEAE0),
                codeBorderColor: NSColor(hex: 0xDDD5C5),
                inlineCodeBackground: NSColor(hex: 0xEAE4D7),
                codeKeywordColor: NSColor(hex: 0x9C3D28),
                codeStringColor: NSColor(hex: 0x3B6637),
                codeCommentColor: NSColor(hex: 0x8A8276),
                codeNumberColor: NSColor(hex: 0x7E4E8C),
                blockquoteBarColor: NSColor(hex: 0xC6BCAE),
                blockquoteTextColor: NSColor(hex: 0x5F5950),
                hrColor: NSColor(hex: 0xD4CCBD),
                selectionColor: NSColor(hex: 0x9A5B25, alpha: 0.18),
                bodyFontName: "Georgia",
                baseFontSize: 16.5
            )

        case .night:
            return EditorTheme(
                id: .night,
                name: "Night",
                isDark: true,
                windowBackground: NSColor(hex: 0x1E222A),
                sidebarBackground: NSColor(hex: 0x181B22),
                sidebarBorder: NSColor(hex: 0x2A303C),
                statusBarBackground: NSColor(hex: 0x1A1E26),
                textColor: NSColor(hex: 0xD8DEE9),
                headingColor: NSColor(hex: 0xF3F6FC),
                mutedTextColor: NSColor(hex: 0x7B8499),
                syntaxColor: NSColor(hex: 0x5E677A),
                accentColor: NSColor(hex: 0x61AFEF),
                linkColor: NSColor(hex: 0x79C0FF),
                codeTextColor: NSColor(hex: 0xABB2BF),
                codeBackgroundColor: NSColor(hex: 0x252A34),
                codeBorderColor: NSColor(hex: 0x343B48),
                inlineCodeBackground: NSColor(hex: 0x2C323E),
                codeKeywordColor: NSColor(hex: 0xC678DD),
                codeStringColor: NSColor(hex: 0x98C379),
                codeCommentColor: NSColor(hex: 0x677083),
                codeNumberColor: NSColor(hex: 0xD19A66),
                blockquoteBarColor: NSColor(hex: 0x4C566A),
                blockquoteTextColor: NSColor(hex: 0x9AA5BA),
                hrColor: NSColor(hex: 0x323946),
                selectionColor: NSColor(hex: 0x61AFEF, alpha: 0.25),
                bodyFontName: nil,
                baseFontSize: 16
            )

        case .gothic:
            return EditorTheme(
                id: .gothic,
                name: "Gothic",
                isDark: false,
                windowBackground: NSColor(hex: 0xFCFCFC),
                sidebarBackground: NSColor(hex: 0xF4F4F5),
                sidebarBorder: NSColor(hex: 0xE4E4E7),
                statusBarBackground: NSColor(hex: 0xF9F9FA),
                textColor: NSColor(hex: 0x18181B),
                headingColor: NSColor(hex: 0x09090B),
                mutedTextColor: NSColor(hex: 0x71717A),
                syntaxColor: NSColor(hex: 0xA1A1AA),
                accentColor: NSColor(hex: 0x18181B),
                linkColor: NSColor(hex: 0x3F3F46),
                codeTextColor: NSColor(hex: 0x27272A),
                codeBackgroundColor: NSColor(hex: 0xF4F4F5),
                codeBorderColor: NSColor(hex: 0xE4E4E7),
                inlineCodeBackground: NSColor(hex: 0xECECEE),
                codeKeywordColor: NSColor(hex: 0x18181B),
                codeStringColor: NSColor(hex: 0x52525B),
                codeCommentColor: NSColor(hex: 0xA1A1AA),
                codeNumberColor: NSColor(hex: 0x3F3F46),
                blockquoteBarColor: NSColor(hex: 0xA1A1AA),
                blockquoteTextColor: NSColor(hex: 0x52525B),
                hrColor: NSColor(hex: 0xD4D4D8),
                selectionColor: NSColor(hex: 0x18181B, alpha: 0.14),
                bodyFontName: "Avenir Next",
                baseFontSize: 16
            )
        }
    }
}

final class ThemeManager {
    static let shared = ThemeManager()
    static let didChangeNotification = Notification.Name("TypoLiteThemeDidChange")

    private let themeDefaultsKey = "TypoLite.SelectedTheme"
    private let fontOffsetDefaultsKey = "TypoLite.FontSizeOffset"

    private(set) var currentThemeID: EditorThemeID
    private(set) var fontSizeOffset: CGFloat

    var currentTheme: EditorTheme {
        EditorTheme.theme(for: currentThemeID)
    }

    private init() {
        if let saved = UserDefaults.standard.string(forKey: themeDefaultsKey),
           let id = EditorThemeID(rawValue: saved) {
            currentThemeID = id
        } else {
            let isSystemDark = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            currentThemeID = isSystemDark ? .night : .github
        }
        fontSizeOffset = CGFloat(UserDefaults.standard.double(forKey: fontOffsetDefaultsKey))
    }

    func selectTheme(_ id: EditorThemeID) {
        currentThemeID = id
        UserDefaults.standard.set(id.rawValue, forKey: themeDefaultsKey)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }

    func adjustFontSize(delta: CGFloat) {
        fontSizeOffset = max(-4, min(12, fontSizeOffset + delta))
        UserDefaults.standard.set(Double(fontSizeOffset), forKey: fontOffsetDefaultsKey)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }

    func resetFontSize() {
        fontSizeOffset = 0
        UserDefaults.standard.set(0.0, forKey: fontOffsetDefaultsKey)
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    var cssHex: String {
        guard let rgb = usingColorSpace(.sRGB) else { return "#24292F" }
        let r = Int(round(rgb.redComponent * 255))
        let g = Int(round(rgb.greenComponent * 255))
        let b = Int(round(rgb.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
