import AppKit

extension NSAttributedString.Key {
    /// Маркер списка «-», вместо которого рисуется точка. Значение — уровень вложенности.
    static let mdBullet = NSAttributedString.Key("VisualMind.mdBullet")
    /// Строка-разделитель «---»
    static let mdRule = NSAttributedString.Key("VisualMind.mdRule")
    /// Цитата «> …»
    static let mdQuote = NSAttributedString.Key("VisualMind.mdQuote")
    /// Чекбокс «[ ]» / «[x]». Значение — Bool (отмечен ли).
    static let mdTask = NSAttributedString.Key("VisualMind.mdTask")
    /// Служебный символ, скрытый вне строки с курсором (#, **, `, ссылки)
    static let mdHidden = NSAttributedString.Key("VisualMind.mdHidden")
}

/// Живое оформление Markdown: текст остаётся обычным Markdown, а редактор
/// оформляет его по мере набора. Служебные символы (#, **, `) скрыты и
/// появляются только на строке с курсором, как в Obsidian. Маркеры списков,
/// чекбоксы и разделители рисуются графикой.
enum MarkdownStyler {
    static let baseSize: CGFloat = 16
    static let baseFont = NSFont.systemFont(ofSize: baseSize)
    static let codeFont = NSFont.monospacedSystemFont(ofSize: baseSize - 1.5, weight: .regular)

    static let textColor = NSColor(red: 0.20, green: 0.19, blue: 0.17, alpha: 1)
    static let markerColor = NSColor(red: 0.72, green: 0.71, blue: 0.68, alpha: 1)
    static let secondaryColor = NSColor(red: 0.47, green: 0.46, blue: 0.43, alpha: 1)
    static let linkColor = NSColor(red: 0.20, green: 0.45, blue: 0.85, alpha: 1)
    static let codeBackground = NSColor(red: 0.53, green: 0.51, blue: 0.47, alpha: 0.12)
    static let codeText = NSColor(red: 0.80, green: 0.30, blue: 0.28, alpha: 1)

    static let baseAttributes: [NSAttributedString.Key: Any] = [
        .font: baseFont, .foregroundColor: textColor, .paragraphStyle: paragraph()
    ]

    // MARK: Регулярные выражения

    private static func re(_ p: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: p, options: [])
    }

    private static let heading   = re(#"^(#{1,6})(\s+)"#)
    private static let rule      = re(#"^\s{0,3}([-*_])(\s*\1){2,}\s*$"#)
    private static let bullet    = re(#"^([ \t]*)([-*+])(\s+)(\[[ xX]\]\s+)?"#)
    private static let ordered   = re(#"^([ \t]*)(\d+[.)])(\s+)"#)
    private static let quote     = re(#"^(>\s?)"#)

    private static let code      = re(#"(`+)([^`\n]+?)\1"#)
    private static let bold      = re(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic    = re(#"(?<![\*\w])([*_])(?=[^\s*_])(.+?)(?<=[^\s*_])\1(?![\*\w])"#)
    private static let strike    = re(#"(~~)(?=\S)(.+?)(?<=\S)~~"#)
    private static let link      = re(#"\[([^\]\n]+)\]\(([^)\s]+)\)"#)

    // MARK: Оформление

    /// Переоформить абзацы, которые пересекаются с `range`.
    /// `active` — абзацы с курсором: в них служебные символы видны (приглушённо).
    static func style(_ storage: NSTextStorage, in range: NSRange, active: NSRange?) {
        let ns = storage.string as NSString
        let safe = NSRange(location: min(range.location, ns.length),
                           length: min(range.length, ns.length - min(range.location, ns.length)))
        let paraRange = ns.paragraphRange(for: safe)
        storage.beginEditing()
        ns.enumerateSubstrings(in: paraRange, options: [.byParagraphs]) { sub, lineRange, enclosing, _ in
            guard let line = sub else { return }
            let isActive = active.map { a in
                NSIntersectionRange(a, enclosing).length > 0
                    || (a.location >= enclosing.location && a.location <= NSMaxRange(lineRange))
            } ?? false
            styleLine(storage, line: line as NSString, lineRange: lineRange, enclosing: enclosing, active: isActive)
        }
        storage.endEditing()
    }

    private static func styleLine(_ s: NSTextStorage, line: NSString, lineRange: NSRange, enclosing: NSRange, active: Bool) {
        // Сброс к обычному тексту
        s.setAttributes(baseAttributes, range: enclosing)
        guard lineRange.length > 0 else { return }
        let full = NSRange(location: 0, length: line.length)
        func abs(_ r: NSRange) -> NSRange { NSRange(location: lineRange.location + r.location, length: r.length) }
        let hide = { (r: NSRange) in marker(s, r, active: active) }

        // --- Разделитель (на строке с курсором показываем сам текст)
        if rule.firstMatch(in: line as String, range: full) != nil {
            if active { dim(s, lineRange); return }
            s.addAttributes([.mdRule: true, .foregroundColor: NSColor.clear], range: lineRange)
            return
        }

        var inlineStart = 0

        if let m = heading.firstMatch(in: line as String, range: full) {
            // # Заголовок
            let level = m.range(at: 1).length
            let sizes: [CGFloat] = [30, 24, 20, 17.5, 16.5, 16]
            let font = NSFont.systemFont(ofSize: sizes[level - 1], weight: level <= 2 ? .bold : .semibold)
            let p = paragraph(spacingBefore: level <= 2 ? 14 : 8, spacingAfter: 4)
            s.addAttributes([.font: font, .paragraphStyle: p], range: lineRange)
            hide(abs(active ? m.range(at: 1) : m.range))
            inlineStart = m.range.length
        } else if let m = bullet.firstMatch(in: line as String, range: full) {
            // - Список (с вложенностью и чекбоксами)
            let indent = m.range(at: 1)
            let level = indentLevel(line.substring(with: indent))
            let prefixLen = m.range.length
            let p = paragraph(headIndent: width(of: line.substring(to: prefixLen)))
            s.addAttribute(.paragraphStyle, value: p, range: lineRange)
            s.addAttributes([.mdBullet: level, .foregroundColor: NSColor.clear], range: abs(m.range(at: 2)))
            let box = m.range(at: 4)
            if box.location != NSNotFound {
                let checked = line.substring(with: box).lowercased().contains("x")
                s.addAttributes([.mdTask: checked, .foregroundColor: NSColor.clear],
                                range: abs(NSRange(location: box.location, length: 3)))
                if checked {
                    let rest = NSRange(location: prefixLen, length: line.length - prefixLen)
                    s.addAttributes([.foregroundColor: secondaryColor,
                                     .strikethroughStyle: NSUnderlineStyle.single.rawValue], range: abs(rest))
                }
            }
            inlineStart = prefixLen
        } else if let m = ordered.firstMatch(in: line as String, range: full) {
            // 1. Нумерованный список
            let p = paragraph(headIndent: width(of: line.substring(to: m.range.length)))
            s.addAttribute(.paragraphStyle, value: p, range: lineRange)
            s.addAttribute(.foregroundColor, value: secondaryColor, range: abs(m.range(at: 2)))
            inlineStart = m.range.length
        } else if let m = quote.firstMatch(in: line as String, range: full) {
            // > Цитата
            let p = paragraph(headIndent: 18, firstLineIndent: 18)
            s.addAttributes([.mdQuote: true, .paragraphStyle: p, .foregroundColor: secondaryColor], range: lineRange)
            if active { dim(s, abs(m.range(at: 1))) } else { hide(abs(m.range(at: 1))) }
            inlineStart = m.range.length
        }

        styleInline(s, line: line, offset: lineRange.location,
                    range: NSRange(location: inlineStart, length: line.length - inlineStart), active: active)
    }

    private static func styleInline(_ s: NSTextStorage, line: NSString, offset: Int, range: NSRange, active: Bool) {
        guard range.length > 0 else { return }
        let str = line as String
        func abs(_ r: NSRange) -> NSRange { NSRange(location: offset + r.location, length: r.length) }
        let hide = { (r: NSRange) in marker(s, r, active: active) }
        var codeRanges: [NSRange] = []

        for m in code.matches(in: str, range: range) {
            let ticks = m.range(at: 1).length
            s.addAttributes([.font: codeFont, .foregroundColor: codeText, .backgroundColor: codeBackground],
                            range: abs(m.range))
            hide(abs(NSRange(location: m.range.location, length: ticks)))
            hide(abs(NSRange(location: NSMaxRange(m.range) - ticks, length: ticks)))
            codeRanges.append(m.range)
        }
        func insideCode(_ r: NSRange) -> Bool { codeRanges.contains { NSIntersectionRange($0, r).length > 0 } }

        for m in bold.matches(in: str, range: range) where !insideCode(m.range) {
            addTrait(s, .boldFontMask, abs(m.range))
            hideMarkers(m, abs, hide)
        }
        for m in italic.matches(in: str, range: range) where !insideCode(m.range) {
            addTrait(s, .italicFontMask, abs(m.range))
            hideMarkers(m, abs, hide)
        }
        for m in strike.matches(in: str, range: range) where !insideCode(m.range) {
            s.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: abs(m.range))
            hideMarkers(m, abs, hide)
        }
        for m in link.matches(in: str, range: range) where !insideCode(m.range) {
            let text = m.range(at: 1), url = m.range(at: 2)
            hide(abs(NSRange(location: m.range.location, length: 1)))            // [
            hide(abs(NSRange(location: NSMaxRange(text), length: NSMaxRange(m.range) - NSMaxRange(text)))) // ](url)
            var attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: linkColor,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ]
            if let u = URL(string: line.substring(with: url)) { attrs[.link] = u }
            s.addAttributes(attrs, range: abs(text))
        }
    }

    // MARK: Помощники

    private static func dim(_ s: NSTextStorage, _ r: NSRange) {
        s.addAttribute(.foregroundColor, value: markerColor, range: r)
    }

    /// Служебные символы: на активной строке приглушены, на остальных скрыты совсем
    private static func marker(_ s: NSTextStorage, _ r: NSRange, active: Bool) {
        guard r.length > 0 else { return }
        dim(s, r)
        if !active { s.addAttribute(.mdHidden, value: true, range: r) }
    }

    private static func hideMarkers(_ m: NSTextCheckingResult, _ abs: (NSRange) -> NSRange, _ hide: (NSRange) -> Void) {
        let len = m.range(at: 1).length
        hide(abs(NSRange(location: m.range.location, length: len)))
        hide(abs(NSRange(location: NSMaxRange(m.range) - len, length: len)))
    }

    private static func addTrait(_ s: NSTextStorage, _ trait: NSFontTraitMask, _ r: NSRange) {
        s.enumerateAttribute(.font, in: r) { value, sub, _ in
            let font = (value as? NSFont) ?? baseFont
            if font.fontDescriptor.symbolicTraits.contains(.monoSpace) { return }
            s.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: trait), range: sub)
        }
    }

    private static func indentLevel(_ ws: String) -> Int {
        let spaces = ws.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        return spaces / 2
    }

    private static func width(of prefix: String) -> CGFloat {
        let expanded = prefix.replacingOccurrences(of: "\t", with: "    ")
        return ceil((expanded as NSString).size(withAttributes: [.font: baseFont]).width)
    }

    static func paragraph(headIndent: CGFloat = 0, firstLineIndent: CGFloat = 0,
                          spacingBefore: CGFloat = 0, spacingAfter: CGFloat = 2) -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 3
        p.paragraphSpacing = spacingAfter
        p.paragraphSpacingBefore = spacingBefore
        p.headIndent = headIndent
        p.firstLineHeadIndent = firstLineIndent
        p.tabStops = []
        p.defaultTabInterval = width(of: "    ")
        return p
    }
}
