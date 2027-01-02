import Cocoa
import Carbon
import UniformTypeIdentifiers

// MARK: - Screenshot hotkey model

struct ShotHotkey: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let defaultHotkey = ShotHotkey(
        keyCode: UInt32(kVK_ANSI_A),
        modifiers: UInt32(cmdKey | shiftKey)
    )
    static let petToggleHotkey = ShotHotkey(
        keyCode: UInt32(kVK_ANSI_P),
        modifiers: UInt32(cmdKey | optionKey)
    )

    var label: String {
        ShotHotkey.symbols(for: modifiers) + (ShotHotkey.keyLabel(for: keyCode) ?? "?")
    }

    static func symbols(for modifiers: UInt32) -> String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text
    }

    static func keyLabel(for keyCode: UInt32) -> String? {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_F13: return "F13"
        case kVK_F14: return "F14"
        case kVK_F15: return "F15"
        case kVK_F16: return "F16"
        case kVK_F17: return "F17"
        case kVK_F18: return "F18"
        case kVK_F19: return "F19"
        case kVK_F20: return "F20"
        case kVK_Space: return "Space"
        case kVK_Return, kVK_ANSI_KeypadEnter: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Grave: return "`"
        default: return nil
        }
    }

    static func validate(keyCode: UInt32, modifiers: UInt32) -> String? {
        guard keyLabel(for: keyCode) != nil else {
            return "不支持该按键，请换用字母、数字、方向键或 F1–F20 功能键。"
        }
        let strong = UInt32(cmdKey | optionKey | controlKey)
        guard modifiers & strong != 0 else {
            return "请至少搭配 ⌘、⌥ 或 ⌃ 其中一个修饰键（不能只用 Shift + 字母）。"
        }
        if ShotHotkey(keyCode: keyCode, modifiers: modifiers) == ShotHotkey.petToggleHotkey {
            return "与显示/隐藏宠物快捷键（⌥⌘P）冲突"
        }
        return nil
    }

    static func validate(_ hotkey: ShotHotkey) -> String? {
        validate(keyCode: hotkey.keyCode, modifiers: hotkey.modifiers)
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        return modifiers
    }
}

// MARK: - Screenshot editor model / palette

enum ShotTool {
    case move, rect, ellipse, arrow, pen, text, mosaic

    var title: String {
        switch self {
        case .move: return "移动"
        case .rect: return "矩形"
        case .ellipse: return "椭圆"
        case .arrow: return "箭头"
        case .pen: return "画笔"
        case .text: return "文字"
        case .mosaic: return "马赛克"
        }
    }

    static func fromShortcut(_ key: String) -> ShotTool? {
        switch key {
        case "v": return .move
        case "r": return .rect
        case "o": return .ellipse
        case "a": return .arrow
        case "p": return .pen
        case "t": return .text
        case "m": return .mosaic
        default: return nil
        }
    }
}

func shotColorFromHex(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
        green: CGFloat((hex >> 8) & 0xFF) / 255.0,
        blue: CGFloat(hex & 0xFF) / 255.0,
        alpha: 1.0
    )
}

let shotColors: [NSColor] = [
    shotColorFromHex(0xff3b30),
    shotColorFromHex(0xff9500),
    shotColorFromHex(0xffcc00),
    shotColorFromHex(0x34c759),
    shotColorFromHex(0x0a84ff),
    shotColorFromHex(0xffffff),
    shotColorFromHex(0x1d1d1f),
]
let shotLineWidths: [CGFloat] = [2, 4, 7]
let shotFontSizes: [CGFloat] = [14, 18, 24]
let shotMosaicBlocks: [CGFloat] = [8, 12, 18]
let shotAccentBlue = shotColorFromHex(0x0a84ff)

struct ShotShape {
    enum Kind {
        case rect, ellipse, arrow, pen, text, mosaic
    }

    var kind: Kind
    var rect: CGRect = .zero
    var start: CGPoint = .zero
    var end: CGPoint = .zero
    var points: [CGPoint] = []
    var text: String = ""
    var colorIndex: Int = 0
    var lineWidth: CGFloat = 4
    var fontSize: CGFloat = 18
    var blockSize: CGFloat = 12

    init(kind: Kind) {
        self.kind = kind
    }
}

// MARK: - Toolbar layout

enum ShotToolbarAction {
    case tool(ShotTool)
    case color(Int)
    case width(Int)
    case undo, redo, save, cancel, copy, divider
}

struct ShotToolbarItem {
    let rect: CGRect
    let action: ShotToolbarAction
}

struct ShotToolbarLayout {
    let frame: CGRect
    let items: [ShotToolbarItem]
}

enum ShotToolbarBuilder {
    static let height: CGFloat = 44
    static let font = NSFont.systemFont(ofSize: 12, weight: .regular)
    static let boldFont = NSFont.systemFont(ofSize: 12, weight: .semibold)

    static let toolDefs: [(ShotTool, String)] = [
        (.move, "移动"),
        (.rect, "矩形"),
        (.ellipse, "椭圆"),
        (.arrow, "箭头"),
        (.pen, "画笔"),
        (.text, "文字"),
        (.mosaic, "马赛克"),
    ]

    static func build() -> (size: CGSize, items: [(CGRect, ShotToolbarAction)]) {
        var x: CGFloat = 8
        let y: CGFloat = 8
        let h: CGFloat = 28
        var items: [(CGRect, ShotToolbarAction)] = []

        func addButton(_ title: String, _ action: ShotToolbarAction, padding: CGFloat) {
            let width = ceil((title as NSString).size(withAttributes: [.font: font]).width) + padding
            items.append((CGRect(x: x, y: y, width: width, height: h), action))
            x += width + 2
        }
        func addDivider() {
            items.append((CGRect(x: x, y: y + 4, width: 1, height: 20), .divider))
            x += 9
        }

        for (tool, title) in toolDefs {
            addButton(title, .tool(tool), padding: 14)
        }
        x += 2
        addDivider()

        for index in shotColors.indices {
            items.append((CGRect(x: x, y: y, width: 22, height: h), .color(index)))
            x += 22
        }
        x += 2
        addDivider()

        for index in shotLineWidths.indices {
            items.append((CGRect(x: x, y: y, width: 28, height: h), .width(index)))
            x += 28
        }
        x += 2
        addDivider()

        items.append((CGRect(x: x, y: y, width: 30, height: h), .undo))
        x += 30
        items.append((CGRect(x: x, y: y, width: 30, height: h), .redo))
        x += 30
        x += 2
        addDivider()

        addButton("保存", .save, padding: 18)
        addButton("✕", .cancel, padding: 14)
        addButton("✓ 复制", .copy, padding: 18)
        x += 6

        return (CGSize(width: ceil(x), height: height), items)
    }
}

// MARK: - Screenshot editor view

final class ShotView: NSView, NSTextFieldDelegate {
    private struct TextSession {
        let localX: CGFloat
        let localY: CGFloat
        let colorIndex: Int
        let fontSize: CGFloat
        let before: [ShotShape]
    }

    private enum Interaction {
        case new(start: CGPoint)
        case move(original: CGRect, start: CGPoint)
        case resize(original: CGRect, handle: String, start: CGPoint)
        case draw(start: CGPoint)
    }

    private let baseImage: NSImage
    private let pixelScale: CGFloat
    private let hotkeyLabel: String

    var onClose: (() -> Void)?

    var selection: CGRect? {
        didSet {
            invalidateRender()
            window?.invalidateCursorRects(for: self)
        }
    }
    var tool: ShotTool = .rect
    var colorIndex: Int = 0
    var widthIndex: Int = 1
    var shapes: [ShotShape] = [] {
        didSet { invalidateRender() }
    }

    private var past: [[ShotShape]] = []
    private var future: [[ShotShape]] = []
    private var draft: ShotShape? {
        didSet { invalidateRender() }
    }
    private var interaction: Interaction?
    private var annotatedCache: CGImage?
    private var textField: NSTextField?
    private var textSession: TextSession?
    private var finishing = false
    private var toastMessage: String?
    private var toastTimer: Timer?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(frame: NSRect, baseImage: NSImage, pixelScale: CGFloat, hotkeyLabel: String) {
        self.baseImage = baseImage
        self.pixelScale = max(0.5, pixelScale)
        self.hotkeyLabel = hotkeyLabel
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: Geometry helpers

    private func invalidateRender() {
        annotatedCache = nil
    }

    private func clampPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(0, point.x), bounds.width),
            y: min(max(0, point.y), bounds.height)
        )
    }

    private func clampLocal(_ point: CGPoint, in selection: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(0, point.x - selection.minX), selection.width),
            y: min(max(0, point.y - selection.minY), selection.height)
        )
    }

    private func roundedRect(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        let x = min(a.x, b.x)
        let y = min(a.y, b.y)
        return CGRect(
            x: x.rounded(),
            y: y.rounded(),
            width: abs(a.x - b.x).rounded(),
            height: abs(a.y - b.y).rounded()
        )
    }

    private func normalizedLocalRect(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        let x = min(a.x, b.x)
        let y = min(a.y, b.y)
        return CGRect(
            x: x.rounded(),
            y: y.rounded(),
            width: abs(a.x - b.x).rounded(),
            height: abs(a.y - b.y).rounded()
        )
    }

    private func moveSelection(_ rect: CGRect, dx: CGFloat, dy: CGFloat) -> CGRect {
        let x = min(max(0, rect.minX + dx), max(0, bounds.width - rect.width))
        let y = min(max(0, rect.minY + dy), max(0, bounds.height - rect.height))
        return CGRect(x: x.rounded(), y: y.rounded(), width: rect.width, height: rect.height)
    }

    private func resizeSelection(_ original: CGRect, handle: String, dx: CGFloat, dy: CGFloat) -> CGRect {
        let minSize: CGFloat = 8
        var left = original.minX
        var top = original.minY
        var right = original.maxX
        var bottom = original.maxY
        if handle.contains("w") { left = max(0, min(left + dx, right - minSize)) }
        if handle.contains("e") { right = min(bounds.width, max(right + dx, left + minSize)) }
        if handle.contains("n") { top = max(0, min(top + dy, bottom - minSize)) }
        if handle.contains("s") { bottom = min(bounds.height, max(bottom + dy, top + minSize)) }
        return CGRect(
            x: left.rounded(),
            y: top.rounded(),
            width: max(1, (right - left).rounded()),
            height: max(1, (bottom - top).rounded())
        )
    }

    private func handleCenters(_ rect: CGRect) -> [(String, CGPoint)] {
        [
            ("nw", CGPoint(x: rect.minX, y: rect.minY)),
            ("n", CGPoint(x: rect.midX, y: rect.minY)),
            ("ne", CGPoint(x: rect.maxX, y: rect.minY)),
            ("e", CGPoint(x: rect.maxX, y: rect.midY)),
            ("se", CGPoint(x: rect.maxX, y: rect.maxY)),
            ("s", CGPoint(x: rect.midX, y: rect.maxY)),
            ("sw", CGPoint(x: rect.minX, y: rect.maxY)),
            ("w", CGPoint(x: rect.minX, y: rect.midY)),
        ]
    }

    private func hitHandle(_ point: CGPoint, in rect: CGRect) -> String? {
        for (name, center) in handleCenters(rect) {
            if abs(point.x - center.x) <= 8 && abs(point.y - center.y) <= 8 {
                return name
            }
        }
        return nil
    }

    private var isCreatingSelection: Bool {
        if case .new = interaction { return true }
        return false
    }

    // MARK: Toolbar layout

    private func toolbarLayout() -> ShotToolbarLayout? {
        guard let selection, selection.width >= 1, selection.height >= 1, !isCreatingSelection else {
            return nil
        }
        let built = ShotToolbarBuilder.build()
        let tbW = built.size.width
        let tbH = built.size.height
        let rawX = selection.minX + (selection.width - tbW) / 2
        let x = min(max(8, rawX.rounded()), max(8, bounds.width - tbW - 8))
        var y = selection.maxY + 12
        if y + tbH > bounds.height - 8 {
            y = selection.minY - tbH - 12
        }
        if y < 8 {
            y = max(8, bounds.height - tbH - 12)
        }
        let frame = CGRect(x: x, y: y, width: tbW, height: tbH)
        let items = built.items.map {
            ShotToolbarItem(rect: $0.0.offsetBy(dx: x, dy: y), action: $0.1)
        }
        return ShotToolbarLayout(frame: frame, items: items)
    }

    // MARK: History

    private func pushHistory() {
        past.append(shapes)
        if past.count > 100 { past.removeFirst() }
        future.removeAll()
    }

    private func undo() {
        commitTextInputIfNeeded()
        guard let previous = past.popLast() else { return }
        future.append(shapes)
        shapes = previous
        needsDisplay = true
    }

    private func redo() {
        guard let next = future.popLast() else { return }
        past.append(shapes)
        shapes = next
        needsDisplay = true
    }

    private func setTool(_ next: ShotTool) {
        commitTextInputIfNeeded()
        tool = next
        needsDisplay = true
    }

    // MARK: Text input

    private func openTextInput(at point: CGPoint) {
        guard let selection else { return }
        commitTextInputIfNeeded()
        let localX = max(0, min(point.x - selection.minX, max(0, selection.width - 20)))
        let localY = max(0, min(point.y - selection.minY, max(0, selection.height - 24)))
        let fontSize = shotFontSizes[min(max(widthIndex, 0), shotFontSizes.count - 1)]
        textSession = TextSession(
            localX: localX,
            localY: localY,
            colorIndex: colorIndex,
            fontSize: fontSize,
            before: shapes
        )
        let field = NSTextField(frame: NSRect(
            x: selection.minX + localX,
            y: selection.minY + localY,
            width: max(160, selection.maxX - (selection.minX + localX)),
            height: fontSize + 12
        ))
        field.font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        field.textColor = shotColors[min(max(colorIndex, 0), shotColors.count - 1)]
        field.backgroundColor = NSColor.white.withAlphaComponent(0.95)
        field.isBordered = true
        field.bezelStyle = .roundedBezel
        field.focusRingType = .none
        field.placeholderString = "输入文字，Enter 确定"
        field.delegate = self
        field.stringValue = ""
        addSubview(field)
        textField = field
        window?.makeFirstResponder(field)
        needsDisplay = true
    }

    private func commitTextInputIfNeeded() {
        guard let field = textField, let session = textSession else { return }
        let value = field.stringValue
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        textField = nil
        textSession = nil
        field.delegate = nil
        field.removeFromSuperview()
        if !value.isEmpty {
            past.append(session.before)
            if past.count > 100 { past.removeFirst() }
            future.removeAll()
            var shape = ShotShape(kind: .text)
            shape.rect = CGRect(x: session.localX, y: session.localY, width: 0, height: 0)
            shape.text = value
            shape.colorIndex = session.colorIndex
            shape.fontSize = session.fontSize
            shapes.append(shape)
        }
        if let window, window.firstResponder !== self {
            window.makeFirstResponder(self)
        }
        needsDisplay = true
    }

    private func cancelTextInput() {
        guard let field = textField else { return }
        textField = nil
        textSession = nil
        field.delegate = nil
        field.removeFromSuperview()
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            commitTextInputIfNeeded()
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            cancelTextInput()
            return true
        }
        return false
    }

    func textFieldDidEndEditing(_ notification: Notification) {
        if textField != nil { commitTextInputIfNeeded() }
    }

    // MARK: Mouse events

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        window.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        let hadTextSession = textField != nil

        if let layout = toolbarLayout(), layout.frame.contains(point) {
            commitTextInputIfNeeded()
            for item in layout.items where item.rect.contains(point) {
                if case .divider = item.action { return }
                performToolbarAction(item.action)
                return
            }
            return
        }

        commitTextInputIfNeeded()

        if let current = selection {
            if event.clickCount >= 2, tool != .text, !hadTextSession, current.contains(point) {
                finishCopy()
                return
            }
            if let handle = hitHandle(point, in: current) {
                interaction = .resize(original: current, handle: handle, start: point)
                return
            }
            if current.contains(point) {
                switch tool {
                case .move:
                    interaction = .move(original: current, start: point)
                case .text:
                    openTextInput(at: point)
                default:
                    let local = clampLocal(point, in: current)
                    draft = makeDraft(from: local, to: local, in: current)
                    interaction = .draw(start: local)
                    needsDisplay = true
                }
                return
            }
        }

        shapes = []
        past = []
        future = []
        draft = nil
        let start = clampPoint(point)
        selection = CGRect(x: start.x.rounded(), y: start.y.rounded(), width: 0, height: 0)
        interaction = .new(start: start)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let interaction else { return }
        let point = clampPoint(convert(event.locationInWindow, from: nil))
        switch interaction {
        case .new(let start):
            selection = roundedRect(start, point)
        case .move(let original, let start):
            selection = moveSelection(original, dx: point.x - start.x, dy: point.y - start.y)
        case .resize(let original, let handle, let start):
            selection = resizeSelection(original, handle: handle, dx: point.x - start.x, dy: point.y - start.y)
        case .draw(let localStart):
            guard let selection else { return }
            let local = clampLocal(point, in: selection)
            if draft?.kind == .pen {
                if let last = draft?.points.last {
                    let distance = hypot(local.x - last.x, local.y - last.y)
                    if distance >= 1.2 {
                        draft?.points.append(local)
                    }
                }
            } else {
                draft = makeDraft(from: localStart, to: local, in: selection)
            }
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let currentInteraction = interaction else { return }
        interaction = nil
        switch currentInteraction {
        case .new:
            if let selection, selection.width < 4 || selection.height < 4 {
                self.selection = nil
            }
        case .draw:
            if let finished = draft {
                draft = nil
                if isValidShape(finished) {
                    pushHistory()
                    shapes.append(finished)
                }
            }
        case .move, .resize:
            break
        }
        invalidateRender()
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }

    override func rightMouseDown(with event: NSEvent) {}

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .crosshair)
        if let layout = toolbarLayout() {
            addCursorRect(layout.frame, cursor: .arrow)
        }
    }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        if textField != nil {
            super.keyDown(with: event)
            return
        }
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if event.keyCode == UInt16(kVK_Escape) {
            onClose?()
            return
        }
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            if selection != nil { finishCopy() }
            return
        }
        if flags.contains(.command) {
            let chars = (event.charactersIgnoringModifiers ?? "").lowercased()
            if chars == "z" {
                if flags.contains(.shift) { redo() } else { undo() }
                return
            }
            if chars == "y" {
                redo()
                return
            }
        }
        if flags.subtracting(.shift).isEmpty {
            let chars = (event.charactersIgnoringModifiers ?? "").lowercased()
            if let mapped = ShotTool.fromShortcut(chars), selection != nil {
                setTool(mapped)
                return
            }
        }
        if selection != nil, flags.subtracting(.shift).isEmpty {
            let step: CGFloat = flags.contains(.shift) ? 10 : 1
            var dx: CGFloat = 0
            var dy: CGFloat = 0
            switch Int(event.keyCode) {
            case kVK_LeftArrow: dx = -step
            case kVK_RightArrow: dx = step
            case kVK_UpArrow: dy = -step
            case kVK_DownArrow: dy = step
            default: break
            }
            if dx != 0 || dy != 0, let current = selection {
                selection = moveSelection(current, dx: dx, dy: dy)
                needsDisplay = true
                return
            }
        }
        super.keyDown(with: event)
    }

    // MARK: Drawing actions

    private func makeDraft(from start: CGPoint, to current: CGPoint, in selection: CGRect) -> ShotShape {
        var shape = ShotShape(kind: .pen)
        shape.colorIndex = colorIndex
        shape.lineWidth = shotLineWidths[min(max(widthIndex, 0), shotLineWidths.count - 1)]
        switch tool {
        case .rect:
            shape.kind = .rect
            shape.rect = normalizedLocalRect(start, current)
        case .ellipse:
            shape.kind = .ellipse
            shape.rect = normalizedLocalRect(start, current)
        case .mosaic:
            shape.kind = .mosaic
            shape.rect = normalizedLocalRect(start, current)
            shape.blockSize = shotMosaicBlocks[min(max(widthIndex, 0), shotMosaicBlocks.count - 1)]
        case .arrow:
            shape.kind = .arrow
            shape.start = start
            shape.end = current
        default:
            shape.kind = .pen
            shape.points = [start, current]
        }
        return shape
    }

    private func isValidShape(_ shape: ShotShape) -> Bool {
        switch shape.kind {
        case .rect, .ellipse, .mosaic:
            return shape.rect.width >= 3 && shape.rect.height >= 3
        case .arrow:
            return hypot(shape.end.x - shape.start.x, shape.end.y - shape.start.y) >= 5
        case .pen:
            var length: CGFloat = 0
            var previous: CGPoint?
            for point in shape.points {
                if let previous {
                    length += hypot(point.x - previous.x, point.y - previous.y)
                }
                previous = point
            }
            return length >= 3
        case .text:
            return !shape.text.isEmpty
        }
    }

    private func performToolbarAction(_ action: ShotToolbarAction) {
        switch action {
        case .tool(let next):
            setTool(next)
        case .color(let index):
            colorIndex = index
            needsDisplay = true
        case .width(let index):
            widthIndex = index
            needsDisplay = true
        case .undo:
            undo()
        case .redo:
            redo()
        case .save:
            saveSelection()
        case .cancel:
            onClose?()
        case .copy:
            finishCopy()
        case .divider:
            break
        }
    }

    private func finishCopy() {
        guard !finishing, let selection, selection.width >= 1, selection.height >= 1 else { return }
        finishing = true
        guard let image = exportSelectionImage() else {
            finishing = false
            showToast("复制失败：无法渲染选区")
            return
        }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            finishing = false
            showToast("复制失败：无法编码 PNG")
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(png, forType: .png)
        if let tiff = rep.tiffRepresentation {
            pasteboard.setData(tiff, forType: .tiff)
        }
        debugLog("screenshot copied to clipboard")
        onClose?()
    }

    private func saveSelection() {
        guard let image = exportSelectionImage() else {
            showToast("请先框选截图区域")
            return
        }
        let rep = NSBitmapImageRep(cgImage: image)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            showToast("保存失败：无法编码 PNG")
            return
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        let panel = NSSavePanel()
        panel.title = "保存截图"
        panel.nameFieldStringValue = "截图-\(stamp).png"
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        if let pictures = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first {
            let directory = pictures.appendingPathComponent("DSH Pet", isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            panel.directoryURL = directory
        }
        let previousLevel = window?.level ?? .screenSaver
        window?.level = .normal
        NSApp.activate(ignoringOtherApps: true)
        let response = panel.runModal()
        window?.level = previousLevel
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(self)
        guard response == .OK, let url = panel.url else { return }
        do {
            try png.write(to: url)
            debugLog("screenshot saved to \(url.path)")
            showToast("已保存：\(url.path)")
        } catch {
            showToast("保存失败：\(error.localizedDescription)")
        }
    }

    private func exportSelectionImage() -> CGImage? {
        commitTextInputIfNeeded()
        guard let selection, selection.width >= 1, selection.height >= 1 else { return nil }
        draft = nil
        invalidateRender()
        return annotatedSelectionImage(selection, includeDraft: false)
    }

    private func showToast(_ message: String) {
        toastMessage = message
        toastTimer?.invalidate()
        toastTimer = Timer.scheduledTimer(withTimeInterval: 2.8, repeats: false) { [weak self] _ in
            self?.toastMessage = nil
            self?.needsDisplay = true
        }
        needsDisplay = true
    }

    // MARK: Rendering

    override func draw(_ dirtyRect: NSRect) {
        baseImage.draw(
            in: bounds,
            from: .zero,
            operation: .copy,
            fraction: 1,
            respectFlipped: true,
            hints: [.interpolation: NSImageInterpolation.high]
        )

        if let selection {
            if selection.width > 0, selection.height > 0,
               let image = annotatedSelectionImage(selection, includeDraft: true) {
                let nsImage = NSImage(cgImage: image, size: selection.size)
                nsImage.draw(
                    in: selection,
                    from: .zero,
                    operation: .sourceOver,
                    fraction: 1,
                    respectFlipped: true,
                    hints: [.interpolation: NSImageInterpolation.high]
                )
            }
            dimOutside(selection)
            drawSelectionChrome(selection)
            drawSizeBadge(selection)
        } else {
            NSColor.black.withAlphaComponent(0.42).setFill()
            bounds.fill()
        }

        if selection == nil {
            drawHint()
        } else if let layout = toolbarLayout() {
            drawToolbar(layout)
            drawSubHint(below: layout.frame)
        }

        if let toastMessage {
            drawToast(toastMessage)
        }
    }

    private func annotatedSelectionImage(_ selection: CGRect, includeDraft: Bool) -> CGImage? {
        if let annotatedCache { return annotatedCache }
        let pixelWidth = max(1, Int((selection.width * pixelScale).rounded()))
        let pixelHeight = max(1, Int((selection.height * pixelScale).rounded()))
        guard let cg = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        cg.translateBy(x: 0, y: CGFloat(pixelHeight))
        cg.scaleBy(x: pixelScale, y: -pixelScale)
        cg.translateBy(x: -selection.minX, y: -selection.minY)
        let nsContext = NSGraphicsContext(cgContext: cg, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext
        baseImage.draw(
            in: NSRect(origin: .zero, size: baseImage.size),
            from: .zero,
            operation: .copy,
            fraction: 1,
            respectFlipped: true,
            hints: [.interpolation: NSImageInterpolation.high]
        )
        cg.saveGState()
        cg.clip(to: selection)
        var toDraw = shapes
        if includeDraft, let draft {
            toDraw.append(draft)
        }
        for shape in toDraw {
            drawShape(shape, in: selection, cg: cg)
        }
        cg.restoreGState()
        let image = cg.makeImage()
        NSGraphicsContext.restoreGraphicsState()
        annotatedCache = image
        return image
    }

    private func drawShape(_ shape: ShotShape, in selection: CGRect, cg: CGContext) {
        let color = shotColors[min(max(shape.colorIndex, 0), shotColors.count - 1)]
        switch shape.kind {
        case .rect:
            let rect = shape.rect.offsetBy(dx: selection.minX, dy: selection.minY)
            guard rect.width > 0, rect.height > 0 else { return }
            let path = NSBezierPath(rect: rect)
            path.lineWidth = shape.lineWidth
            path.lineJoinStyle = .round
            color.setStroke()
            path.stroke()
        case .ellipse:
            let rect = shape.rect.offsetBy(dx: selection.minX, dy: selection.minY)
            guard rect.width > 0, rect.height > 0 else { return }
            let path = NSBezierPath(ovalIn: rect)
            path.lineWidth = shape.lineWidth
            color.setStroke()
            path.stroke()
        case .arrow:
            let start = CGPoint(x: selection.minX + shape.start.x, y: selection.minY + shape.start.y)
            let end = CGPoint(x: selection.minX + shape.end.x, y: selection.minY + shape.end.y)
            let dx = end.x - start.x
            let dy = end.y - start.y
            let angle = atan2(dy, dx)
            let headLength = max(10, shape.lineWidth * 3.4)
            let line = NSBezierPath()
            line.move(to: start)
            line.line(to: CGPoint(
                x: end.x - cos(angle) * headLength * 0.35,
                y: end.y - sin(angle) * headLength * 0.35
            ))
            line.lineWidth = shape.lineWidth
            line.lineCapStyle = .round
            color.setStroke()
            line.stroke()

            let head = NSBezierPath()
            head.move(to: end)
            head.line(to: CGPoint(
                x: end.x - headLength * cos(angle - .pi / 6),
                y: end.y - headLength * sin(angle - .pi / 6)
            ))
            head.line(to: CGPoint(
                x: end.x - headLength * cos(angle + .pi / 6),
                y: end.y - headLength * sin(angle + .pi / 6)
            ))
            head.close()
            color.setFill()
            head.fill()
        case .pen:
            let points = shape.points.map {
                CGPoint(x: selection.minX + $0.x, y: selection.minY + $0.y)
            }
            guard let first = points.first else { return }
            if points.count == 1 {
                let radius = shape.lineWidth / 2
                color.setFill()
                NSBezierPath(ovalIn: CGRect(
                    x: first.x - radius,
                    y: first.y - radius,
                    width: shape.lineWidth,
                    height: shape.lineWidth
                )).fill()
                return
            }
            let path = NSBezierPath()
            path.move(to: first)
            if points.count > 2 {
                for index in 1..<(points.count - 1) {
                    let mid = CGPoint(
                        x: (points[index].x + points[index + 1].x) / 2,
                        y: (points[index].y + points[index + 1].y) / 2
                    )
                    path.curve(
                        to: mid,
                        controlPoint1: points[index],
                        controlPoint2: points[index]
                    )
                }
            }
            path.line(to: points[points.count - 1])
            path.lineWidth = shape.lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            color.setStroke()
            path.stroke()
        case .text:
            let position = CGPoint(
                x: selection.minX + shape.rect.minX,
                y: selection.minY + shape.rect.minY
            )
            drawText(shape.text, at: position, fontSize: shape.fontSize, color: color)
        case .mosaic:
            drawMosaic(shape, in: selection, cg: cg)
        }
    }

    private func drawText(_ text: String, at point: CGPoint, fontSize: CGFloat, color: NSColor) {
        let font = NSFont.systemFont(ofSize: fontSize, weight: .semibold)
        let srgb = color.usingColorSpace(.sRGB) ?? color
        let luminance = 0.299 * srgb.redComponent + 0.587 * srgb.greenComponent + 0.114 * srgb.blueComponent
        let halo = luminance < 0.57
            ? NSColor.white.withAlphaComponent(0.92)
            : NSColor.black.withAlphaComponent(0.65)
        let haloAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: halo,
        ]
        let offsets: [(CGFloat, CGFloat)] = [
            (-1.5, 0), (1.5, 0), (0, -1.5), (0, 1.5),
            (1, 1), (-1, -1), (1, -1), (-1, 1),
        ]
        for (dx, dy) in offsets {
            (text as NSString).draw(
                at: CGPoint(x: point.x + dx, y: point.y + dy),
                withAttributes: haloAttributes
            )
        }
        (text as NSString).draw(
            at: point,
            withAttributes: [
                .font: font,
                .foregroundColor: color,
            ]
        )
    }

    private func drawMosaic(_ shape: ShotShape, in selection: CGRect, cg: CGContext) {
        let local = shape.rect
        guard local.width >= 1, local.height >= 1 else { return }
        guard let snapshot = cg.makeImage() else { return }
        let pxX = max(0, Int((local.minX * pixelScale).rounded(.down)))
        let pxY = max(0, Int((local.minY * pixelScale).rounded(.down)))
        let pxW = max(1, Int((local.width * pixelScale).rounded()))
        let pxH = max(1, Int((local.height * pixelScale).rounded()))
        let cropRect = CGRect(
            x: pxX,
            y: pxY,
            width: min(pxW, snapshot.width - pxX),
            height: min(pxH, snapshot.height - pxY)
        )
        guard cropRect.width >= 1, cropRect.height >= 1,
              let cropped = snapshot.cropping(to: cropRect) else { return }
        let blockPixels = max(4, (shape.blockSize * pixelScale).rounded())
        let tinyWidth = max(1, Int(ceil(cropRect.width / blockPixels)))
        let tinyHeight = max(1, Int(ceil(cropRect.height / blockPixels)))
        guard let tiny = CGContext(
            data: nil,
            width: tinyWidth,
            height: tinyHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }
        tiny.interpolationQuality = .medium
        tiny.draw(cropped, in: CGRect(x: 0, y: 0, width: tinyWidth, height: tinyHeight))
        guard let tinyImage = tiny.makeImage() else { return }
        let destination = CGRect(
            x: selection.minX + local.minX,
            y: selection.minY + local.minY,
            width: local.width,
            height: local.height
        )
        let tinyNSImage = NSImage(cgImage: tinyImage, size: local.size)
        tinyNSImage.draw(
            in: destination,
            from: .zero,
            operation: .copy,
            fraction: 1,
            respectFlipped: true,
            hints: [.interpolation: NSImageInterpolation.none]
        )
    }

    private func dimOutside(_ selection: CGRect) {
        let dim = NSColor.black.withAlphaComponent(0.42)
        dim.setFill()
        if selection.minY > 0 {
            CGRect(x: 0, y: 0, width: bounds.width, height: selection.minY).fill()
        }
        if selection.maxY < bounds.height {
            CGRect(x: 0, y: selection.maxY, width: bounds.width, height: bounds.height - selection.maxY).fill()
        }
        if selection.height > 0 {
            if selection.minX > 0 {
                CGRect(x: 0, y: selection.minY, width: selection.minX, height: selection.height).fill()
            }
            if selection.maxX < bounds.width {
                CGRect(x: selection.maxX, y: selection.minY, width: bounds.width - selection.maxX, height: selection.height).fill()
            }
        }
    }

    private func drawSelectionChrome(_ selection: CGRect) {
        let border = NSBezierPath(rect: selection.insetBy(dx: 0.75, dy: 0.75))
        border.lineWidth = 1.5
        shotAccentBlue.setStroke()
        border.stroke()
        for (_, center) in handleCenters(selection) {
            let rect = CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)
            let handle = NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2)
            NSColor.white.setFill()
            handle.fill()
            shotAccentBlue.setStroke()
            handle.lineWidth = 1.5
            handle.stroke()
        }
    }

    private func drawSizeBadge(_ selection: CGRect) {
        let text = "\(Int(selection.width)) × \(Int(selection.height))"
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white,
        ]
        let textSize = (text as NSString).size(withAttributes: attributes)
        let badgeSize = CGSize(width: ceil(textSize.width) + 14, height: ceil(textSize.height) + 4)
        let y = selection.minY >= 32 ? selection.minY - 27 : selection.minY + 6
        let x = min(max(0, selection.minX), max(0, bounds.width - badgeSize.width))
        let rect = CGRect(x: x, y: y, width: badgeSize.width, height: badgeSize.height)
        shotAccentBlue.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).fill()
        (text as NSString).draw(
            at: CGPoint(x: rect.minX + 7, y: rect.minY + 2),
            withAttributes: attributes
        )
    }

    private func drawHint() {
        let text = "拖拽鼠标框选截图区域 · Esc 取消" + (hotkeyLabel.isEmpty ? "" : " · 当前快捷键 \(hotkeyLabel)")
        let font = NSFont.systemFont(ofSize: 13, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: shotColorFromHex(0xf5f5f7),
        ]
        let textSize = (text as NSString).size(withAttributes: attributes)
        let size = CGSize(width: ceil(textSize.width) + 32, height: ceil(textSize.height) + 16)
        let rect = CGRect(x: (bounds.width - size.width) / 2, y: 28, width: size.width, height: size.height)
        NSColor.black.withAlphaComponent(0.88).setFill()
        NSBezierPath(roundedRect: rect, xRadius: size.height / 2, yRadius: size.height / 2).fill()
        (text as NSString).draw(
            at: CGPoint(x: rect.minX + 16, y: rect.minY + 8),
            withAttributes: attributes
        )
    }

    private func drawSubHint(below toolbar: CGRect) {
        let text = "双击选区完成并复制 · 拖动边缘调整 · Enter 复制 · Esc 取消"
        let font = NSFont.systemFont(ofSize: 11, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: shotColorFromHex(0xf5f5f7).withAlphaComponent(0.92),
        ]
        let textSize = (text as NSString).size(withAttributes: attributes)
        let size = CGSize(width: ceil(textSize.width) + 18, height: ceil(textSize.height) + 6)
        let y = toolbar.maxY + 6
        guard y + size.height < bounds.height - 4 else { return }
        let x = max(8, min(bounds.width - size.width - 8, toolbar.minX))
        let rect = CGRect(x: x, y: y, width: size.width, height: size.height)
        NSColor.black.withAlphaComponent(0.78).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
        (text as NSString).draw(
            at: CGPoint(x: rect.minX + 9, y: rect.minY + 3),
            withAttributes: attributes
        )
    }

    private func drawToast(_ message: String) {
        let font = NSFont.systemFont(ofSize: 12, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.white,
        ]
        var text = message
        let maxWidth: CGFloat = 640
        if (text as NSString).size(withAttributes: attributes).width > maxWidth - 28 {
            while text.count > 1,
                  (text as NSString).size(withAttributes: attributes).width > maxWidth - 28 {
                text = String(text.dropLast())
            }
            text += "…"
        }
        let textSize = (text as NSString).size(withAttributes: attributes)
        let size = CGSize(width: ceil(textSize.width) + 28, height: ceil(textSize.height) + 16)
        let rect = CGRect(
            x: (bounds.width - size.width) / 2,
            y: bounds.height - 36 - size.height,
            width: size.width,
            height: size.height
        )
        NSColor.black.withAlphaComponent(0.92).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8).fill()
        (text as NSString).draw(
            at: CGPoint(x: rect.minX + 14, y: rect.minY + 8),
            withAttributes: attributes
        )
    }

    private func centerText(
        _ text: String,
        font: NSFont,
        color: NSColor,
        in rect: CGRect
    ) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
        ]
        let size = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(
            at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
            withAttributes: attributes
        )
    }

    private func drawToolbar(_ layout: ShotToolbarLayout) {
        let frame = layout.frame
        let cg = NSGraphicsContext.current?.cgContext
        cg?.saveGState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
        shadow.shadowBlurRadius = 24
        shadow.shadowOffset = NSSize(width: 0, height: 6)
        shadow.set()
        let card = NSBezierPath(roundedRect: frame, xRadius: 10, yRadius: 10)
        shotColorFromHex(0xf8f8fa).withAlphaComponent(0.98).setFill()
        card.fill()
        cg?.restoreGState()

        shotColorFromHex(0x000000).withAlphaComponent(0.10).setStroke()
        card.lineWidth = 1
        card.stroke()

        let toolFont = ShotToolbarBuilder.font
        let boldFont = ShotToolbarBuilder.boldFont
        for item in layout.items {
            let rect = item.rect
            switch item.action {
            case .divider:
                shotColorFromHex(0x3c3c43).withAlphaComponent(0.18).setFill()
                rect.fill()
            case .tool(let tool):
                if tool == self.tool {
                    shotAccentBlue.setFill()
                    NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
                }
                centerText(
                    tool.title,
                    font: toolFont,
                    color: tool == self.tool ? .white : shotColorFromHex(0x1d1d1f),
                    in: rect
                )
            case .color(let index):
                let swatch = CGRect(x: rect.midX - 10, y: rect.midY - 10, width: 20, height: 20)
                let circle = NSBezierPath(ovalIn: swatch)
                shotColors[index].setFill()
                circle.fill()
                shotColorFromHex(0x000000).withAlphaComponent(0.22).setStroke()
                circle.lineWidth = 1.5
                circle.stroke()
                if index == colorIndex {
                    let ring = NSBezierPath(ovalIn: swatch.insetBy(dx: -3, dy: -3))
                    shotAccentBlue.setStroke()
                    ring.lineWidth = 2
                    ring.stroke()
                }
            case .width(let index):
                if index == widthIndex {
                    shotAccentBlue.setFill()
                    NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: 6, yRadius: 6).fill()
                }
                let barHeight = shotLineWidths[index]
                let bar = CGRect(x: rect.midX - 7, y: rect.midY - barHeight / 2, width: 14, height: barHeight)
                (index == widthIndex ? NSColor.white : shotColorFromHex(0x1d1d1f)).setFill()
                NSBezierPath(roundedRect: bar, xRadius: min(2, barHeight / 2), yRadius: min(2, barHeight / 2)).fill()
            case .undo:
                let enabled = !past.isEmpty
                centerText(
                    "↶",
                    font: NSFont.systemFont(ofSize: 16, weight: .medium),
                    color: shotColorFromHex(0x1d1d1f).withAlphaComponent(enabled ? 1 : 0.35),
                    in: rect
                )
            case .redo:
                let enabled = !future.isEmpty
                centerText(
                    "↷",
                    font: NSFont.systemFont(ofSize: 16, weight: .medium),
                    color: shotColorFromHex(0x1d1d1f).withAlphaComponent(enabled ? 1 : 0.35),
                    in: rect
                )
            case .save:
                centerText("保存", font: boldFont, color: shotColorFromHex(0x1d1d1f), in: rect)
            case .cancel:
                centerText("✕", font: boldFont, color: shotColorFromHex(0x1d1d1f), in: rect)
            case .copy:
                shotAccentBlue.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6).fill()
                centerText("✓ 复制", font: boldFont, color: .white, in: rect)
            }
        }
    }
}

// MARK: - Screenshot session

final class ShotWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class ScreenshotSession {
    private let screen: NSScreen
    private let image: NSImage
    private let pixelScale: CGFloat
    private let hotkeyLabel: String
    private let onEnd: () -> Void
    private var window: ShotWindow?
    private var closed = false

    var isOpen: Bool { window != nil && !closed }

    init(
        screen: NSScreen,
        image: NSImage,
        pixelScale: CGFloat,
        hotkeyLabel: String,
        onEnd: @escaping () -> Void
    ) {
        self.screen = screen
        self.image = image
        self.pixelScale = pixelScale
        self.hotkeyLabel = hotkeyLabel
        self.onEnd = onEnd
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let frame = screen.frame
        let win = ShotWindow(
            contentRect: NSRect(origin: .zero, size: frame.size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        win.isReleasedWhenClosed = false
        win.level = .screenSaver
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.isOpaque = true
        win.backgroundColor = .black
        win.hasShadow = false
        win.hidesOnDeactivate = false
        win.setFrame(frame, display: true)

        let view = ShotView(
            frame: NSRect(origin: .zero, size: frame.size),
            baseImage: image,
            pixelScale: pixelScale,
            hotkeyLabel: hotkeyLabel
        )
        view.onClose = { [weak self] in self?.close() }
        win.contentView = view
        window = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        win.makeFirstResponder(view)
        debugLog("screenshot overlay opened frame=\(NSStringFromRect(frame))")
    }

    private func close() {
        guard !closed else { return }
        closed = true
        window?.orderOut(nil)
        window?.close()
        window = nil
        onEnd()
    }
}

// MARK: - Hotkey settings window

final class HotkeyRecorderView: NSView {
    var onActivate: (() -> Void)?
    var onCandidate: ((UInt32, UInt32) -> Void)?
    var onCancel: (() -> Void)?

    var recording = false {
        didSet {
            previewText = nil
            needsDisplay = true
        }
    }
    var text = "" {
        didSet { needsDisplay = true }
    }
    private(set) var previewText: String? {
        didSet { needsDisplay = true }
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        shotAccentBlue.withAlphaComponent(recording ? 0.14 : 0.06).setFill()
        path.fill()
        shotAccentBlue.withAlphaComponent(0.75).setStroke()
        path.lineWidth = 2
        path.setLineDash(recording ? [] : [6, 5], count: recording ? 0 : 2, phase: 0)
        path.stroke()

        let shown = recording ? (previewText ?? "请按下新的快捷键组合…") : text
        let font = NSFont.systemFont(ofSize: 20, weight: .semibold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: shotAccentBlue,
        ]
        let size = (shown as NSString).size(withAttributes: attributes)
        (shown as NSString).draw(
            at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
            withAttributes: attributes
        )
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        onActivate?()
    }

    override func keyDown(with event: NSEvent) {
        guard recording else {
            super.keyDown(with: event)
            return
        }
        if event.isARepeat { return }
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if event.keyCode == UInt16(kVK_Escape), flags.isEmpty {
            onCancel?()
            return
        }
        onCandidate?(UInt32(event.keyCode), ShotHotkey.carbonModifiers(from: flags))
    }

    override func flagsChanged(with event: NSEvent) {
        guard recording else {
            super.flagsChanged(with: event)
            return
        }
        let modifiers = ShotHotkey.carbonModifiers(
            from: event.modifierFlags.intersection([.command, .control, .option, .shift])
        )
        let symbols = ShotHotkey.symbols(for: modifiers)
        previewText = symbols.isEmpty ? "请按下快捷键组合…" : symbols + " + …"
    }
}

final class ScreenshotSettingsController: NSObject {
    private let window: NSWindow
    private let recorder = HotkeyRecorderView()
    private let statusLabel = NSTextField(labelWithString: "")
    private let resetButton = NSButton(title: "", target: nil, action: nil)
    private let toggleButton = NSButton(title: "", target: nil, action: nil)
    private let closeButton = NSButton(title: "完成", target: nil, action: nil)
    private let defaultHotkey = ShotHotkey.defaultHotkey
    private let onApply: (ShotHotkey?) -> String?

    private var currentHotkey: ShotHotkey?
    private var registered: Bool
    private var recording = false

    init(currentHotkey: ShotHotkey?, registered: Bool, onApply: @escaping (ShotHotkey?) -> String?) {
        self.currentHotkey = currentHotkey
        self.registered = registered
        self.onApply = onApply
        self.window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 292),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = "截图快捷键设置"
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = false
        window.level = .statusBar
        window.center()
        window.backgroundColor = .windowBackgroundColor
        buildContent()
        updateUI()
    }

    func showWindow() {
        recording = false
        recorder.recording = false
        updateUI()
        if currentHotkey != nil, !registered {
            setStatus("当前快捷键未能注册（可能已被其他程序占用），请重新录制一组。", kind: .error)
        } else {
            setStatus("提示：需包含 ⌘、⌥ 或 ⌃ 修饰键。", kind: .info)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func buildContent() {
        let content = FlippedView(frame: NSRect(x: 0, y: 0, width: 440, height: 292))
        window.contentView = content

        let title = NSTextField(labelWithString: "截图快捷键")
        title.font = NSFont.systemFont(ofSize: 17, weight: .semibold)
        title.frame = NSRect(x: 22, y: 18, width: 396, height: 24)
        content.addSubview(title)

        let desc = NSTextField(wrappingLabelWithString: "点击下方录制框，按下想使用的新组合键即可立即生效；修改后自动保存。")
        desc.font = NSFont.systemFont(ofSize: 12)
        desc.textColor = .secondaryLabelColor
        desc.frame = NSRect(x: 22, y: 44, width: 396, height: 34)
        content.addSubview(desc)

        recorder.frame = NSRect(x: 22, y: 88, width: 396, height: 62)
        recorder.onActivate = { [weak self] in self?.startRecording() }
        recorder.onCandidate = { [weak self] keyCode, modifiers in
            self?.handleCandidate(keyCode: keyCode, modifiers: modifiers)
        }
        recorder.onCancel = { [weak self] in self?.cancelRecording() }
        content.addSubview(recorder)

        statusLabel.font = NSFont.systemFont(ofSize: 12)
        statusLabel.lineBreakMode = .byWordWrapping
        statusLabel.maximumNumberOfLines = 2
        statusLabel.frame = NSRect(x: 22, y: 158, width: 396, height: 36)
        content.addSubview(statusLabel)

        let rowY: CGFloat = 204
        for (button, action) in [
            (resetButton, #selector(resetHotkey)),
            (toggleButton, #selector(toggleHotkey)),
        ] {
            button.bezelStyle = .rounded
            button.font = NSFont.systemFont(ofSize: 12)
            button.target = self
            button.action = action
            button.sizeToFit()
            button.frame.origin.y = rowY
            content.addSubview(button)
        }
        resetButton.frame.origin.x = 22
        toggleButton.frame.origin.x = resetButton.frame.maxX + 8

        closeButton.bezelStyle = .rounded
        closeButton.font = NSFont.systemFont(ofSize: 12)
        closeButton.target = self
        closeButton.action = #selector(closeSettings)
        closeButton.sizeToFit()
        closeButton.frame.origin = NSPoint(x: 440 - 22 - closeButton.frame.width, y: rowY)
        content.addSubview(closeButton)

        let footnote = NSTextField(labelWithString: "关闭窗口后仍可随时从宠物右键菜单或菜单栏菜单进入本设置。")
        footnote.font = NSFont.systemFont(ofSize: 11)
        footnote.textColor = .secondaryLabelColor
        footnote.frame = NSRect(x: 22, y: 246, width: 396, height: 24)
        content.addSubview(footnote)
    }

    private func updateUI() {
        recorder.recording = recording
        recorder.text = currentHotkey == nil ? "已禁用（点击重新设置）" : (currentHotkey?.label ?? "")
        toggleButton.title = currentHotkey == nil ? "启用默认快捷键" : "禁用快捷键"
        resetButton.title = "恢复默认（\(defaultHotkey.label)）"
        toggleButton.sizeToFit()
        resetButton.sizeToFit()
        resizedButtonFrames()
    }

    private func resizedButtonFrames() {
        resetButton.frame.origin.x = 22
        toggleButton.frame.origin.x = resetButton.frame.maxX + 8
        closeButton.frame.origin.x = 440 - 22 - closeButton.frame.width
    }

    private func startRecording() {
        guard !recording else { return }
        recording = true
        recorder.recording = true
        window.makeFirstResponder(recorder)
        updateUI()
        setStatus("正在录制：请按下组合键（Esc 取消录制，单独按修饰键不会保存）", kind: .info)
    }

    private func stopRecording() {
        recording = false
        recorder.recording = false
        window.makeFirstResponder(nil)
        updateUI()
    }

    private func cancelRecording() {
        guard recording else { return }
        stopRecording()
        setStatus("已取消本次录制，保留原快捷键。", kind: .info)
    }

    private func handleCandidate(keyCode: UInt32, modifiers: UInt32) {
        guard recording else { return }
        if let reason = ShotHotkey.validate(keyCode: keyCode, modifiers: modifiers) {
            setStatus(reason, kind: .error)
            recorder.recording = false
            recorder.recording = true
            return
        }
        apply(ShotHotkey(keyCode: keyCode, modifiers: modifiers))
    }

    private func apply(_ hotkey: ShotHotkey?) {
        setStatus("正在注册快捷键…", kind: .info)
        if let reason = onApply(hotkey) {
            setStatus("无法使用：\(reason)", kind: .error)
            if recording {
                recorder.recording = false
                recorder.recording = true
            }
            return
        }
        currentHotkey = hotkey
        registered = hotkey != nil
        recording = false
        recorder.recording = false
        window.makeFirstResponder(nil)
        updateUI()
        if let hotkey {
            setStatus("已保存并生效：\(hotkey.label)", kind: .ok)
        } else {
            setStatus("已禁用全局截图快捷键。仍可从右键菜单点击「截图」。", kind: .ok)
        }
    }

    @objc private func resetHotkey() {
        recording = false
        recorder.recording = false
        apply(defaultHotkey)
    }

    @objc private func toggleHotkey() {
        recording = false
        recorder.recording = false
        apply(currentHotkey == nil ? defaultHotkey : nil)
    }

    @objc private func closeSettings() {
        window.close()
    }

    private enum StatusKind {
        case info, ok, error
    }

    private func setStatus(_ text: String, kind: StatusKind) {
        statusLabel.stringValue = text
        switch kind {
        case .info: statusLabel.textColor = .secondaryLabelColor
        case .ok: statusLabel.textColor = .systemGreen
        case .error: statusLabel.textColor = .systemRed
        }
    }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

// MARK: - Offscreen self-test rendering

func makeSyntheticShotImage(size: NSSize) -> NSImage {
    NSImage(size: size, flipped: true) { rect in
        shotColorFromHex(0x33608f).setFill()
        rect.fill()

        shotColorFromHex(0xf6f7fa).setFill()
        NSBezierPath(roundedRect: NSRect(x: 70, y: 60, width: 760, height: 480), xRadius: 8, yRadius: 8).fill()
        shotColorFromHex(0xdee2ea).setFill()
        NSBezierPath(roundedRect: NSRect(x: 70, y: 60, width: 760, height: 34), xRadius: 8, yRadius: 8).fill()
        shotColorFromHex(0xe8ecf4).setFill()
        NSRect(x: 86, y: 110, width: 150, height: 410).fill()
        shotColorFromHex(0xaab6cc).setFill()
        for index in 0..<8 {
            NSRect(x: 100, y: 130 + index * 46, width: 110, height: 12).fill()
        }
        for index in 0..<10 {
            shotColorFromHex(0xbfcaDe).setFill()
            NSRect(x: 272, y: 124 + index * 42, width: 200 + (index * 37) % 110, height: 14).fill()
        }
        shotColorFromHex(0x242830).setFill()
        NSBezierPath(roundedRect: NSRect(x: 470, y: 42, width: 390, height: 300), xRadius: 6, yRadius: 6).fill()
        shotColorFromHex(0x3a404c).setFill()
        NSRect(x: 470, y: 42, width: 390, height: 28).fill()
        let codeColors: [UInt32] = [0x82c8ff, 0xffb478, 0x96dc96, 0xdcaaff]
        for index in 0..<8 {
            shotColorFromHex(codeColors[index % codeColors.count]).setFill()
            NSRect(x: 496 + (index % 3) * 26, y: 92 + index * 28, width: 140 + (index * 53) % 160, height: 11).fill()
        }
        return true
    }
}

func renderShotSelfTest(to path: String) -> Bool {
    let size = NSSize(width: 900, height: 600)
    let image = makeSyntheticShotImage(size: size)
    let view = ShotView(
        frame: NSRect(origin: .zero, size: size),
        baseImage: image,
        pixelScale: 1,
        hotkeyLabel: ShotHotkey.defaultHotkey.label
    )
    view.selection = CGRect(x: 90, y: 70, width: 720, height: 440)
    view.tool = .rect
    view.colorIndex = 0
    view.widthIndex = 1

    var shapes: [ShotShape] = []
    var rect = ShotShape(kind: .rect)
    rect.rect = CGRect(x: 40, y: 40, width: 180, height: 90)
    rect.colorIndex = 0
    rect.lineWidth = 4
    shapes.append(rect)

    var ellipse = ShotShape(kind: .ellipse)
    ellipse.rect = CGRect(x: 260, y: 44, width: 160, height: 84)
    ellipse.colorIndex = 3
    ellipse.lineWidth = 4
    shapes.append(ellipse)

    var arrow = ShotShape(kind: .arrow)
    arrow.start = CGPoint(x: 460, y: 60)
    arrow.end = CGPoint(x: 610, y: 140)
    arrow.colorIndex = 2
    arrow.lineWidth = 4
    shapes.append(arrow)

    var pen = ShotShape(kind: .pen)
    pen.points = [
        CGPoint(x: 40, y: 180), CGPoint(x: 90, y: 150), CGPoint(x: 140, y: 200),
        CGPoint(x: 200, y: 160), CGPoint(x: 260, y: 210),
    ]
    pen.colorIndex = 4
    pen.lineWidth = 4
    shapes.append(pen)

    var text = ShotShape(kind: .text)
    text.rect = CGRect(x: 300, y: 178, width: 0, height: 0)
    text.text = "标注示例标注示例"
    text.colorIndex = 0
    text.fontSize = 24
    shapes.append(text)

    var mosaic = ShotShape(kind: .mosaic)
    mosaic.rect = CGRect(x: 40, y: 280, width: 240, height: 120)
    mosaic.colorIndex = 6
    mosaic.lineWidth = 4
    mosaic.blockSize = 12
    shapes.append(mosaic)

    view.shapes = shapes
    view.layoutSubtreeIfNeeded()
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return false }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else { return false }
    do {
        try data.write(to: URL(fileURLWithPath: path))
    } catch {
        return false
    }
    print("rendered \(path)")
    return true
}
