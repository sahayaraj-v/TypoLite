import AppKit

final class TyporaLayoutManager: NSLayoutManager {
    var currentTheme: EditorTheme = ThemeManager.shared.currentTheme
    var isSourceMode: Bool = false

    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)

        guard !isSourceMode,
              let storage = textStorage,
              let container = textContainers.first,
              glyphsToShow.length > 0 else {
            return
        }

        let charRange = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        guard charRange.length > 0 else { return }

        let padding = container.lineFragmentPadding
        let contentWidth = max(100, container.containerSize.width - padding * 2)

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        drawCodeBlocks(in: storage, charRange: charRange, container: container, origin: origin, padding: padding, contentWidth: contentWidth)
        drawTableHeaders(in: storage, charRange: charRange, container: container, origin: origin, padding: padding, contentWidth: contentWidth)
        drawBlockquotes(in: storage, charRange: charRange, container: container, origin: origin, padding: padding)
        drawInlineCodePills(in: storage, charRange: charRange, container: container, origin: origin)
        drawHorizontalRules(in: storage, charRange: charRange, container: container, origin: origin, padding: padding, contentWidth: contentWidth)
        drawListMarkersAndCheckboxes(in: storage, charRange: charRange, container: container, origin: origin, padding: padding)
    }

    func checkboxBoxRange(at pointInView: NSPoint, textContainerOrigin origin: NSPoint) -> NSRange? {
        guard !isSourceMode,
              let storage = textStorage,
              let container = textContainers.first,
              storage.length > 0 else {
            return nil
        }

        let padding = container.lineFragmentPadding
        var foundRange: NSRange?

        storage.enumerateAttribute(.typoraCheckboxState, in: NSRange(location: 0, length: storage.length), options: []) { value, range, stop in
            guard value != nil else { return }
            guard let isHidden = storage.attribute(.typoraHiddenSyntax, at: range.location, effectiveRange: nil) as? Bool,
                  isHidden else { return }

            let indentLevel = (storage.attribute(.typoraBulletLevel, at: range.location, effectiveRange: nil) as? Int) ?? 0
            let glyphIndex = self.glyphIndexForCharacter(at: range.location)
            guard glyphIndex < self.numberOfGlyphs else { return }
            let lineRect = self.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            let boxRect = self.checkboxRect(forLineRect: lineRect, indentLevel: indentLevel, origin: origin, padding: padding)
            let hitRect = boxRect.insetBy(dx: -5, dy: -5)
            if hitRect.contains(pointInView) {
                if let boxVal = storage.attribute(.typoraCheckboxBoxRange, at: range.location, effectiveRange: nil) as? NSValue {
                    foundRange = boxVal.rangeValue
                    stop.pointee = true
                }
            }
        }

        return foundRange
    }

    // MARK: - Private Drawing Helpers

    private func drawCodeBlocks(
        in storage: NSTextStorage,
        charRange: NSRange,
        container: NSTextContainer,
        origin: NSPoint,
        padding: CGFloat,
        contentWidth: CGFloat
    ) {
        var drawnBlockStarts = Set<Int>()
        let fullDocRange = NSRange(location: 0, length: storage.length)

        storage.enumerateAttribute(.typoraCodeBlock, in: charRange, options: []) { value, range, _ in
            guard (value as? Bool) == true else { return }

            var effective = NSRange(location: 0, length: 0)
            _ = storage.attribute(.typoraCodeBlock, at: range.location, longestEffectiveRange: &effective, in: fullDocRange)
            guard !drawnBlockStarts.contains(effective.location) else { return }
            drawnBlockStarts.insert(effective.location)

            let blockGlyphs = self.glyphRange(forCharacterRange: effective, actualCharacterRange: nil)
            guard blockGlyphs.length > 0 else { return }

            var minY = CGFloat.greatestFiniteMagnitude
            var maxY: CGFloat = 0

            self.enumerateLineFragments(forGlyphRange: blockGlyphs) { rect, _, _, _, _ in
                minY = min(minY, rect.minY)
                maxY = max(maxY, rect.maxY)
            }

            guard maxY > minY else { return }

            let cardRect = NSRect(
                x: origin.x + padding,
                y: origin.y + minY - 3,
                width: contentWidth,
                height: (maxY - minY) + 6
            )

            let path = NSBezierPath(roundedRect: cardRect, xRadius: 7, yRadius: 7)
            self.currentTheme.codeBackgroundColor.setFill()
            path.fill()
            self.currentTheme.codeBorderColor.setStroke()
            path.lineWidth = 0.85
            path.stroke()
        }
    }

    private func drawTableHeaders(
        in storage: NSTextStorage,
        charRange: NSRange,
        container: NSTextContainer,
        origin: NSPoint,
        padding: CGFloat,
        contentWidth: CGFloat
    ) {
        storage.enumerateAttribute(.typoraTableRow, in: charRange, options: []) { value, range, _ in
            guard let rowKind = value as? Int else { return }
            let glyphs = self.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return }

            self.enumerateLineFragments(forGlyphRange: glyphs) { rect, _, _, _, _ in
                let rowRect = NSRect(
                    x: origin.x + padding,
                    y: origin.y + rect.minY,
                    width: contentWidth,
                    height: rect.height
                )
                if rowKind == 2 {
                    let path = NSBezierPath(roundedRect: rowRect, xRadius: 4, yRadius: 4)
                    self.currentTheme.codeBackgroundColor.setFill()
                    path.fill()
                }
                self.currentTheme.hrColor.withAlphaComponent(0.6).setStroke()
                let border = NSBezierPath()
                border.move(to: NSPoint(x: rowRect.minX, y: rowRect.maxY - 0.5))
                border.line(to: NSPoint(x: rowRect.maxX, y: rowRect.maxY - 0.5))
                border.lineWidth = rowKind == 2 ? 1.2 : 0.6
                border.stroke()
            }
        }
    }

    private func drawBlockquotes(
        in storage: NSTextStorage,
        charRange: NSRange,
        container: NSTextContainer,
        origin: NSPoint,
        padding: CGFloat
    ) {
        storage.enumerateAttribute(.typoraBlockquote, in: charRange, options: []) { value, range, _ in
            guard (value as? Bool) == true else { return }
            let glyphs = self.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return }

            self.enumerateLineFragments(forGlyphRange: glyphs) { rect, _, _, _, _ in
                let barRect = NSRect(
                    x: origin.x + padding + 4,
                    y: origin.y + rect.minY + 1,
                    width: 3.5,
                    height: max(4, rect.height - 2)
                )
                let path = NSBezierPath(roundedRect: barRect, xRadius: 1.75, yRadius: 1.75)
                self.currentTheme.blockquoteBarColor.setFill()
                path.fill()
            }
        }
    }

    private func drawInlineCodePills(
        in storage: NSTextStorage,
        charRange: NSRange,
        container: NSTextContainer,
        origin: NSPoint
    ) {
        storage.enumerateAttribute(.typoraInlineCode, in: charRange, options: []) { value, range, _ in
            guard (value as? Bool) == true else { return }
            let glyphs = self.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            guard glyphs.length > 0 else { return }

            self.enumerateEnclosingRects(
                forGlyphRange: glyphs,
                withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0),
                in: container
            ) { rect, _ in
                let pillRect = NSRect(
                    x: origin.x + rect.minX - 3.5,
                    y: origin.y + rect.minY + 1,
                    width: rect.width + 7,
                    height: max(4, rect.height - 2)
                )
                let path = NSBezierPath(roundedRect: pillRect, xRadius: 4, yRadius: 4)
                self.currentTheme.inlineCodeBackground.setFill()
                path.fill()
            }
        }
    }

    private func drawHorizontalRules(
        in storage: NSTextStorage,
        charRange: NSRange,
        container: NSTextContainer,
        origin: NSPoint,
        padding: CGFloat,
        contentWidth: CGFloat
    ) {
        storage.enumerateAttribute(.typoraHorizontalRule, in: charRange, options: []) { value, range, _ in
            guard (value as? Bool) == true else { return }
            guard let isHidden = storage.attribute(.typoraHiddenSyntax, at: range.location, effectiveRange: nil) as? Bool,
                  isHidden else { return }

            let glyphIndex = self.glyphIndexForCharacter(at: range.location)
            guard glyphIndex < self.numberOfGlyphs else { return }
            let lineRect = self.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            let y = origin.y + lineRect.midY
            let rule = NSBezierPath()
            rule.move(to: NSPoint(x: origin.x + padding, y: y))
            rule.line(to: NSPoint(x: origin.x + padding + contentWidth, y: y))
            rule.lineWidth = 1.5
            self.currentTheme.hrColor.setStroke()
            rule.stroke()
        }
    }

    private func drawListMarkersAndCheckboxes(
        in storage: NSTextStorage,
        charRange: NSRange,
        container: NSTextContainer,
        origin: NSPoint,
        padding: CGFloat
    ) {
        let nsString = storage.string as NSString
        var drawnLineStarts = Set<Int>()

        storage.enumerateAttribute(.typoraBulletLevel, in: charRange, options: []) { value, range, _ in
            guard let indentLevel = value as? Int else { return }

            var pos = range.location
            let endPos = NSMaxRange(range)
            while pos < endPos {
                var lineStart = 0
                var lineEnd = 0
                var contentsEnd = 0
                nsString.getLineStart(&lineStart, end: &lineEnd, contentsEnd: &contentsEnd, for: NSRange(location: pos, length: 0))

                if !drawnLineStarts.contains(lineStart), lineStart < storage.length {
                    drawnLineStarts.insert(lineStart)

                    let isHidden = (storage.attribute(.typoraHiddenSyntax, at: lineStart, effectiveRange: nil) as? Bool) == true
                    if isHidden {
                        let glyphIndex = self.glyphIndexForCharacter(at: lineStart)
                        if glyphIndex < self.numberOfGlyphs {
                            let lineRect = self.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)

                            if let checkState = storage.attribute(.typoraCheckboxState, at: lineStart, effectiveRange: nil) as? Int {
                                let boxRect = self.checkboxRect(forLineRect: lineRect, indentLevel: indentLevel, origin: origin, padding: padding)
                                self.drawCheckbox(in: boxRect, checked: checkState == 1)
                            } else {
                                self.drawBullet(forLineRect: lineRect, indentLevel: indentLevel, origin: origin, padding: padding)
                            }
                        }
                    }
                }

                if lineEnd <= pos { break }
                pos = lineEnd
            }
        }
    }

    private func checkboxRect(forLineRect lineRect: NSRect, indentLevel: Int, origin: NSPoint, padding: CGFloat) -> NSRect {
        let size: CGFloat = 14
        let x = origin.x + padding + CGFloat(indentLevel) * 22 + 5
        let y = origin.y + lineRect.minY + max(2, (lineRect.height - size) * 0.42)
        return NSRect(x: x, y: y, width: size, height: size)
    }

    private func drawCheckbox(in rect: NSRect, checked: Bool) {
        let boxPath = NSBezierPath(roundedRect: rect, xRadius: 3.5, yRadius: 3.5)
        if checked {
            currentTheme.accentColor.setFill()
            boxPath.fill()

            let check = NSBezierPath()
            check.move(to: NSPoint(x: rect.minX + 3.2, y: rect.midY + 0.3))
            check.line(to: NSPoint(x: rect.minX + 5.9, y: rect.minY + 10.2))
            check.line(to: NSPoint(x: rect.maxX - 3.0, y: rect.minY + 4.0))
            check.lineWidth = 1.8
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            NSColor.white.setStroke()
            check.stroke()
        } else {
            currentTheme.windowBackground.setFill()
            boxPath.fill()
            currentTheme.mutedTextColor.withAlphaComponent(0.75).setStroke()
            boxPath.lineWidth = 1.3
            boxPath.stroke()
        }
    }

    private func drawBullet(forLineRect lineRect: NSRect, indentLevel: Int, origin: NSPoint, padding: CGFloat) {
        let diameter: CGFloat = 5.2
        let x = origin.x + padding + CGFloat(indentLevel) * 22 + 9
        let y = origin.y + lineRect.minY + max(4, (lineRect.height - diameter) * 0.45)
        let dotRect = NSRect(x: x, y: y, width: diameter, height: diameter)

        switch indentLevel % 3 {
        case 0:
            let path = NSBezierPath(ovalIn: dotRect)
            currentTheme.mutedTextColor.setFill()
            path.fill()
        case 1:
            let path = NSBezierPath(ovalIn: dotRect)
            currentTheme.mutedTextColor.setStroke()
            path.lineWidth = 1.2
            path.stroke()
        default:
            let path = NSBezierPath(roundedRect: dotRect, xRadius: 1, yRadius: 1)
            currentTheme.mutedTextColor.setFill()
            path.fill()
        }
    }
}
