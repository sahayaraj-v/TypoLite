import AppKit

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output_iconset_dir>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let specs: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx

    let margin = s * 0.08
    let cardRect = NSRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let corner = s * 0.21

    // Soft outer shadow + warm paper squircle
    let bgPath = NSBezierPath(roundedRect: cardRect, xRadius: corner, yRadius: corner)
    let gradient = NSGradient(
        starting: NSColor(srgbRed: 0.99, green: 0.985, blue: 0.965, alpha: 1.0),
        ending: NSColor(srgbRed: 0.93, green: 0.92, blue: 0.89, alpha: 1.0)
    )
    gradient?.draw(in: bgPath, angle: -90)

    NSColor(srgbRed: 0.82, green: 0.80, blue: 0.76, alpha: 1.0).setStroke()
    bgPath.lineWidth = max(1, s * 0.015)
    bgPath.stroke()

    // Crisp editorial serif "T"
    let fontSize = s * 0.54
    let font = NSFont(name: "Georgia-Bold", size: fontSize) ?? NSFont.systemFont(ofSize: fontSize, weight: .bold)
    let glyph = NSAttributedString(string: "T", attributes: [
        .font: font,
        .foregroundColor: NSColor(srgbRed: 0.13, green: 0.15, blue: 0.19, alpha: 1.0)
    ])
    let glyphSize = glyph.size()
    let glyphOrigin = NSPoint(
        x: (s - glyphSize.width) * 0.48,
        y: (s - glyphSize.height) * 0.50
    )
    glyph.draw(at: glyphOrigin)

    // Subtle accent caret bar beside the T (signature writing cue)
    let caretWidth = max(1.5, s * 0.042)
    let caretHeight = s * 0.44
    let caretRect = NSRect(
        x: glyphOrigin.x + glyphSize.width + s * 0.02,
        y: (s - caretHeight) * 0.50,
        width: caretWidth,
        height: caretHeight
    )
    let caretPath = NSBezierPath(roundedRect: caretRect, xRadius: caretWidth * 0.5, yRadius: caretWidth * 0.5)
    NSColor(srgbRed: 0.15, green: 0.39, blue: 0.92, alpha: 1.0).setFill()
    caretPath.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for spec in specs {
    if let pngData = renderIcon(size: spec.pixels) {
        let dest = outputDir.appendingPathComponent(spec.name)
        try pngData.write(to: dest)
    }
}
