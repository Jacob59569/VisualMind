import SwiftUI
import AppKit

/// Текстовый редактор с живым оформлением Markdown. Растёт по высоте вместе с текстом,
/// поэтому его можно класть внутрь ScrollView вместе с эмодзи и заголовком.
struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    /// Высота текста по вёрстке — задаётся снаружи через .frame(height:)
    @Binding var height: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> MarkdownTextView {
        let tv = MarkdownTextView(usingTextLayoutManager: false) // TextKit 1: нужен для отрисовки маркеров
        tv.drawsBackground = false
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticLinkDetectionEnabled = false
        tv.isVerticallyResizable = false
        tv.isHorizontallyResizable = false
        tv.textContainerInset = NSSize(width: 0, height: 2)
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = true
        tv.insertionPointColor = MarkdownStyler.textColor
        tv.typingAttributes = MarkdownStyler.baseAttributes
        tv.linkTextAttributes = [.cursor: NSCursor.pointingHand]

        tv.string = text
        tv.setSelectedRange(NSRange(location: 0, length: 0))
        tv.textStorage?.delegate = context.coordinator
        tv.layoutManager?.delegate = context.coordinator
        context.coordinator.textView = tv
        if let storage = tv.textStorage {
            MarkdownStyler.style(storage, in: NSRange(location: 0, length: storage.length), active: nil)
        }
        tv.delegate = context.coordinator
        let coordinator = context.coordinator
        tv.onResize = { [weak tv] in if let tv { coordinator.recalcHeight(tv) } }
        DispatchQueue.main.async { coordinator.recalcHeight(tv) }
        return tv
    }

    func updateNSView(_ tv: MarkdownTextView, context: Context) {
        context.coordinator.parent = self
        if tv.string != text {
            let caret = tv.selectedRange().location
            tv.string = text
            if let storage = tv.textStorage {
                MarkdownStyler.style(storage, in: NSRange(location: 0, length: storage.length), active: nil)
            }
            tv.setSelectedRange(NSRange(location: min(caret, (text as NSString).length), length: 0))
            context.coordinator.recalcHeight(tv)
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate, NSLayoutManagerDelegate {
        var parent: MarkdownEditor
        weak var textView: NSTextView?
        /// Абзацы, в которых сейчас курсор (там служебные символы видны)
        private var activeParagraphs: NSRange?
        init(_ parent: MarkdownEditor) { self.parent = parent }

        private func currentActive() -> NSRange? {
            guard let tv = textView, tv.window?.firstResponder === tv else { return nil }
            let ns = tv.string as NSString
            let sel = tv.selectedRange()
            guard sel.location <= ns.length else { return nil }
            return ns.paragraphRange(for: sel)
        }

        /// Курсор перешёл на другую строку — прячем символы на старой и показываем на новой
        func textViewDidChangeSelection(_ notification: Notification) {
            DispatchQueue.main.async { self.refreshActive() }
        }

        func textDidBeginEditing(_ notification: Notification) { refreshActive() }
        func textDidEndEditing(_ notification: Notification) {
            DispatchQueue.main.async { self.refreshActive() }
        }

        func refreshActive() {
            guard let tv = textView, let storage = tv.textStorage else { return }
            let new = currentActive()
            guard new != activeParagraphs else { return }
            let old = activeParagraphs
            activeParagraphs = new
            for r in [old, new].compactMap({ $0 }) {
                MarkdownStyler.style(storage, in: r, active: new)
            }
            recalcHeight(tv)
        }

        /// Скрытые служебные символы не получают глифов — занимают ноль места
        func layoutManager(_ layoutManager: NSLayoutManager,
                           shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
                           properties props: UnsafePointer<NSLayoutManager.GlyphProperty>,
                           characterIndexes charIndexes: UnsafePointer<Int>,
                           font aFont: NSFont,
                           forGlyphRange glyphRange: NSRange) -> Int {
            guard let storage = layoutManager.textStorage else { return 0 }
            let count = glyphRange.length
            var newProps = Array(UnsafeBufferPointer(start: props, count: count))
            var changed = false
            for i in 0..<count {
                let ci = charIndexes[i]
                if ci < storage.length, storage.attribute(.mdHidden, at: ci, effectiveRange: nil) != nil {
                    newProps[i] = .null
                    changed = true
                }
            }
            guard changed else { return 0 }
            newProps.withUnsafeBufferPointer { buf in
                layoutManager.setGlyphs(glyphs, properties: buf.baseAddress!, characterIndexes: charIndexes,
                                        font: aFont, forGlyphRange: glyphRange)
            }
            return count
        }

        /// Посчитать высоту текста и сообщить её SwiftUI
        func recalcHeight(_ tv: NSTextView) {
            textView = tv
            guard let lm = tv.layoutManager, let tc = tv.textContainer else { return }
            lm.ensureLayout(for: tc)
            var h = lm.usedRect(for: tc).height + tv.textContainerInset.height * 2
            if lm.extraLineFragmentRect.height == 0 { h += MarkdownStyler.baseSize }
            h = max(ceil(h), 28)
            if abs(h - parent.height) > 0.5 {
                DispatchQueue.main.async { self.parent.height = h }
            }
        }

        func textStorage(_ storage: NSTextStorage, didProcessEditing mask: NSTextStorageEditActions,
                         range editedRange: NSRange, changeInLength delta: Int) {
            guard mask.contains(.editedCharacters) else { return }
            // Переоформляем только изменённые абзацы — быстро даже на длинных страницах
            DispatchQueue.main.async {
                let safe = NSIntersectionRange(editedRange, NSRange(location: 0, length: storage.length))
                let r = safe.length == 0 && editedRange.location <= storage.length
                    ? NSRange(location: min(editedRange.location, storage.length), length: 0) : safe
                let active = self.currentActive()
                self.activeParagraphs = active
                MarkdownStyler.style(storage, in: r, active: active)
                if let tv = self.textView { self.recalcHeight(tv) }
            }
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
            recalcHeight(tv)
        }

        /// Клик по ссылке открывает её в браузере
        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            if let url = link as? URL { NSWorkspace.shared.open(url); return true }
            return false
        }
    }
}

/// NSTextView, который дорисовывает точки списков, чекбоксы, линии цитат и разделители.
final class MarkdownTextView: NSTextView {
    var onResize: (() -> Void)?

    override func setFrameSize(_ newSize: NSSize) {
        let widthChanged = abs(newSize.width - frame.width) > 0.5
        super.setFrameSize(newSize)
        if widthChanged { onResize?() }
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let lm = layoutManager, let tc = textContainer, let storage = textStorage else { return }
        let origin = textContainerOrigin
        let glyphs = lm.glyphRange(forBoundingRect: rect.offsetBy(dx: -origin.x, dy: -origin.y), in: tc)
        let chars = lm.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)

        func rectFor(_ r: NSRange) -> NSRect {
            let g = lm.glyphRange(forCharacterRange: r, actualCharacterRange: nil)
            return lm.boundingRect(forGlyphRange: g, in: tc).offsetBy(dx: origin.x, dy: origin.y)
        }
        func lineRect(_ charIndex: Int) -> NSRect {
            let g = lm.glyphIndexForCharacter(at: charIndex)
            return lm.lineFragmentUsedRect(forGlyphAt: g, effectiveRange: nil).offsetBy(dx: origin.x, dy: origin.y)
        }

        // Разделители ---
        storage.enumerateAttribute(.mdRule, in: chars) { v, r, _ in
            guard v != nil else { return }
            let line = lineRect(r.location)
            let y = floor(line.midY) + 0.5
            NSColor.black.withAlphaComponent(0.12).setFill()
            NSRect(x: origin.x, y: y, width: tc.containerSize.width, height: 1).fill()
        }
        // Цитаты
        storage.enumerateAttribute(.mdQuote, in: chars) { v, r, _ in
            guard v != nil else { return }
            let box = rectFor(r)
            MarkdownStyler.textColor.setFill()
            NSBezierPath(roundedRect: NSRect(x: origin.x + 2, y: box.minY, width: 3, height: box.height),
                         xRadius: 1.5, yRadius: 1.5).fill()
        }
        // Точки списков
        let symbols = ["•", "◦", "▪︎"]
        storage.enumerateAttribute(.mdBullet, in: chars) { v, r, _ in
            guard let level = v as? Int else { return }
            let box = rectFor(r)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: MarkdownStyler.baseSize + 2),
                .foregroundColor: MarkdownStyler.textColor
            ]
            let sym = symbols[level % symbols.count] as NSString
            let size = sym.size(withAttributes: attrs)
            sym.draw(at: NSPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2), withAttributes: attrs)
        }
        // Чекбоксы
        storage.enumerateAttribute(.mdTask, in: chars) { v, r, _ in
            guard let checked = v as? Bool else { return }
            let box = rectFor(r)
            let side: CGFloat = 14
            let frame = NSRect(x: box.minX + 1, y: box.midY - side / 2, width: side, height: side)
            let path = NSBezierPath(roundedRect: frame, xRadius: 3, yRadius: 3)
            if checked {
                NSColor(red: 0.20, green: 0.45, blue: 0.85, alpha: 1).setFill()
                path.fill()
                let check = NSBezierPath()
                check.move(to: NSPoint(x: frame.minX + 3.5, y: frame.midY))
                check.line(to: NSPoint(x: frame.minX + 6, y: frame.maxY - 3.5))
                check.line(to: NSPoint(x: frame.maxX - 3, y: frame.minY + 3.5))
                check.lineWidth = 1.8
                NSColor.white.setStroke()
                check.stroke()
            } else {
                NSColor.black.withAlphaComponent(0.35).setStroke()
                path.lineWidth = 1.2
                path.stroke()
            }
        }
    }

    /// Клик по чекбоксу переключает [ ] ↔ [x]
    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let lm = layoutManager, let tc = textContainer, let storage = textStorage {
            let p = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
            var fraction: CGFloat = 0
            let g = lm.glyphIndex(for: p, in: tc, fractionOfDistanceThroughGlyph: &fraction)
            let i = lm.characterIndexForGlyph(at: g)
            if i < storage.length {
                var r = NSRange()
                if let checked = storage.attribute(.mdTask, at: i, effectiveRange: &r) as? Bool,
                   lm.boundingRect(forGlyphRange: lm.glyphRange(forCharacterRange: r, actualCharacterRange: nil), in: tc)
                       .insetBy(dx: -3, dy: -3).contains(p) {
                    let inner = NSRange(location: r.location + 1, length: 1)
                    let replacement = checked ? " " : "x"
                    if shouldChangeText(in: inner, replacementString: replacement) {
                        storage.replaceCharacters(in: inner, with: replacement)
                        didChangeText()
                    }
                    return
                }
            }
        }
        super.mouseDown(with: event)
    }

    /// ⌘B — жирный, ⌘I — курсив, ⌘E — код: оборачивает выделение в разметку
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }
        // Работает и в русской раскладке (и, ш, у)
        let marks: [String: String] = ["b": "**", "и": "**", "i": "*", "ш": "*", "e": "`", "у": "`"]
        guard let mark = marks[key] else { return super.performKeyEquivalent(with: event) }
        wrapSelection(with: mark)
        return true
    }

    private func wrapSelection(with mark: String) {
        let sel = selectedRange()
        let ns = string as NSString
        let selected = ns.substring(with: sel)
        let replacement = mark + selected + mark
        insertText(replacement, replacementRange: sel)
        let markLen = (mark as NSString).length
        setSelectedRange(NSRange(location: sel.location + markLen, length: sel.length))
    }

    /// Enter в списке продолжает список; Enter на пустом пункте завершает его
    override func insertNewline(_ sender: Any?) {
        let ns = string as NSString
        let sel = selectedRange()
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: NSRange(location: lineRange.location, length: sel.location - lineRange.location))
        let pattern = #"^([ \t]*)([-*+]\s+(\[[ xX]\]\s+)?|(\d+)([.)])\s+)"#
        if let re = try? NSRegularExpression(pattern: pattern),
           let m = re.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) {
            let prefix = (line as NSString).substring(with: m.range)
            if (line as NSString).length == m.range.length {
                // Пустой пункт — убрать маркер
                let r = NSRange(location: lineRange.location, length: m.range.length)
                if shouldChangeText(in: r, replacementString: "") {
                    textStorage?.replaceCharacters(in: r, with: "")
                    didChangeText()
                }
                return
            }
            var next = prefix
            if m.range(at: 3).location != NSNotFound {
                next = (prefix as NSString).replacingCharacters(in: m.range(at: 3), with: "[ ] ")
            }
            if m.range(at: 4).location != NSNotFound, let n = Int((line as NSString).substring(with: m.range(at: 4))) {
                let indent = (line as NSString).substring(with: m.range(at: 1))
                let sep = (line as NSString).substring(with: m.range(at: 5))
                next = "\(indent)\(n + 1)\(sep) "
            }
            insertText("\n" + next, replacementRange: sel)
            return
        }
        super.insertNewline(sender)
    }

    /// Tab / Shift-Tab в пункте списка меняет вложенность
    override func insertTab(_ sender: Any?) {
        if adjustListIndent(by: 1) { return }
        super.insertTab(sender)
    }

    override func insertBacktab(_ sender: Any?) {
        if adjustListIndent(by: -1) { return }
        super.insertBacktab(sender)
    }

    private func adjustListIndent(by step: Int) -> Bool {
        let ns = string as NSString
        let sel = selectedRange()
        let lineRange = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        let line = ns.substring(with: lineRange)
        guard line.range(of: #"^[ \t]*([-*+]|\d+[.)])\s"#, options: .regularExpression) != nil else { return false }
        if step > 0 {
            let r = NSRange(location: lineRange.location, length: 0)
            guard shouldChangeText(in: r, replacementString: "  ") else { return true }
            textStorage?.replaceCharacters(in: r, with: "  ")
            didChangeText()
            setSelectedRange(NSRange(location: sel.location + 2, length: sel.length))
        } else {
            let lead = line.prefix { $0 == " " }.count
            let remove = min(2, lead)
            guard remove > 0 else { return true }
            let r = NSRange(location: lineRange.location, length: remove)
            guard shouldChangeText(in: r, replacementString: "") else { return true }
            textStorage?.replaceCharacters(in: r, with: "")
            didChangeText()
            setSelectedRange(NSRange(location: max(lineRange.location, sel.location - remove), length: sel.length))
        }
        return true
    }
}
