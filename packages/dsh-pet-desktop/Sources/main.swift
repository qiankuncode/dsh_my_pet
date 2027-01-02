import Cocoa
import Carbon
import Foundation
import ScreenCaptureKit

let debugEnabled = ProcessInfo.processInfo.environment["DSH_PET_DEBUG"] == "1"

func debugLog(_ message: String) {
    guard debugEnabled else { return }
    let line = "[\(Date().timeIntervalSince1970)] \(message)\n"
    let path = "/tmp/dsh-pet-debug.log"
    if let handle = FileHandle(forWritingAtPath: path) {
        handle.seekToEndOfFile()
        handle.write(Data(line.utf8))
        handle.closeFile()
    } else {
        try? line.write(toFile: path, atomically: true, encoding: .utf8)
    }
}

// MARK: - Models

struct PetTask: Codable {
    let id: String
    let title: String
    let state: String
    let waiting: String?
    let since: Double?
    let finishedAt: Double?
}

struct PetStatus: Decodable {
    let version: Double?
    let updatedAt: Double
    let offline: Bool?
    let tasks: [PetTask]
}

enum PetState: String {
    case idle, working, waiting, done, offline
}

struct DiskInfo {
    let total: Int64
    let free: Int64
}

enum DiskProbe {
    static func read() -> DiskInfo? {
        let url = URL(fileURLWithPath: "/")
        if let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ]) {
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let plain = Int64(values.volumeAvailableCapacity ?? 0)
            let important = values.volumeAvailableCapacityForImportantUsage ?? 0
            let free = plain > 0 ? plain : important
            if total > 0, free > 0 { return DiskInfo(total: total, free: free) }
        }
        if let attributes = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
           let total = (attributes[.systemSize] as? NSNumber)?.int64Value,
           let free = (attributes[.systemFreeSize] as? NSNumber)?.int64Value,
           total > 0 {
            return DiskInfo(total: total, free: free)
        }
        return nil
    }
}

struct MemoryInfo {
    let total: Int64
    let used: Int64
}

enum MemoryProbe {
    static func read() -> MemoryInfo? {
        let total = Int64(ProcessInfo.processInfo.physicalMemory)
        let host = mach_host_self()
        var pageSize: vm_size_t = 0
        guard total > 0,
              host_page_size(host, &pageSize) == KERN_SUCCESS,
              pageSize > 0 else { return nil }

        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        // Same accounting as Activity Monitor's "Memory Used":
        // anonymous (internal minus purgeable) + wired + compressed.
        let page = Int64(pageSize)
        let anonymous = max(0, Int64(stats.internal_page_count) - Int64(stats.purgeable_count))
        let used = (anonymous + Int64(stats.wire_count) + Int64(stats.compressor_page_count)) * page
        return MemoryInfo(total: total, used: min(used, total))
    }
}

struct CPUInfo {
    let usagePercent: Int
    let cores: Int
}

final class CPUProbe {
    private var previous: [UInt32] = []

    func read() -> CPUInfo? {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        let host = mach_host_self()
        let result = host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpuCount, &info, &infoCount)
        guard result == KERN_SUCCESS, let info else { return nil }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: info),
                vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.size)
            )
        }

        let stride = Int(CPU_STATE_MAX)
        let cores = Int(cpuCount)
        guard cores > 0, stride > 0, Int(infoCount) >= cores * stride else { return nil }

        let current = (0..<(cores * stride)).map { UInt32(bitPattern: info[$0]) }
        defer { previous = current }
        guard previous.count == current.count else { return nil }

        var busy: UInt64 = 0
        var total: UInt64 = 0
        for index in current.indices {
            let delta = current[index] >= previous[index] ? UInt64(current[index] - previous[index]) : 0
            total += delta
            if index % stride != Int(CPU_STATE_IDLE) { busy += delta }
        }
        guard total > 0 else { return nil }
        return CPUInfo(
            usagePercent: Int((Double(busy) / Double(total) * 100).rounded()),
            cores: cores
        )
    }
}

let petCatalog: [(id: String, name: String)] = [
    ("pikachu", "皮卡丘"),
    ("bulbasaur", "妙蛙种子"),
    ("charmander", "小火龙"),
    ("squirtle", "杰尼龟"),
    ("jigglypuff", "胖丁"),
    ("snorlax", "卡比兽"),
]

// MARK: - Sprites

struct PixelRun {
    let x: Int
    let y: Int
    let width: Int
    let color: NSColor
}

struct Sprite {
    let runs: [PixelRun]
}

func colorFromHex(_ hex: String) -> NSColor {
    var value = hex
    if value.hasPrefix("#") { value.removeFirst() }
    guard value.count == 6, let number = UInt32(value, radix: 16) else { return .clear }
    return NSColor(
        srgbRed: CGFloat((number >> 16) & 0xFF) / 255.0,
        green: CGFloat((number >> 8) & 0xFF) / 255.0,
        blue: CGFloat(number & 0xFF) / 255.0,
        alpha: 1.0
    )
}

func buildSprite(rows: [String], palette: [Character: NSColor]) -> Sprite {
    var runs: [PixelRun] = []
    for (y, row) in rows.enumerated() {
        let cells = Array(row)
        var x = 0
        while x < cells.count {
            let key = cells[x]
            guard key != ".", let color = palette[key] else {
                x += 1
                continue
            }
            var end = x + 1
            while end < cells.count, cells[end] == key { end += 1 }
            runs.append(PixelRun(x: x, y: y, width: end - x, color: color))
            x = end
        }
    }
    return Sprite(runs: runs)
}

final class SpriteBook {
    private(set) var idle: [String: Sprite] = [:]
    private(set) var working: [String: Sprite] = [:]

    static func load() -> SpriteBook {
        let book = SpriteBook()
        guard
            let url = Bundle.main.url(forResource: "sprites", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return book
        }

        let palettesRaw = root["palettes"] as? [String: [String: String]] ?? [:]
        var palettes: [String: [Character: NSColor]] = [:]
        for (name, colors) in palettesRaw {
            var palette: [Character: NSColor] = [:]
            for (key, hex) in colors {
                if let character = key.first { palette[character] = colorFromHex(hex) }
            }
            palettes[name] = palette
        }

        for (group, key) in [("idle", "idle"), ("working", "working")] {
            guard let grids = root[key] as? [String: [String]] else { continue }
            for (name, rows) in grids {
                guard let palette = palettes[name] else { continue }
                let sprite = buildSprite(rows: rows, palette: palette)
                if group == "idle" { book.idle[name] = sprite } else { book.working[name] = sprite }
            }
        }
        return book
    }
}

// MARK: - Labels

func truncate(_ value: String, _ limit: Int) -> String {
    value.count > limit ? String(value.prefix(limit)) + "…" : value
}

func formatElapsed(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}

func stateText(for task: PetTask?, state: PetState) -> String {
    switch state {
    case .offline: return "DSH 未运行"
    case .idle: return "待机中"
    case .working:
        if let since = task?.since {
            let seconds = max(0, Int((Date().timeIntervalSince1970 * 1000 - since) / 1000))
            return "进行中 " + formatElapsed(seconds)
        }
        return "进行中"
    case .done: return "已完成"
    case .waiting:
        switch task?.waiting {
        case "question": return "等你回答"
        case "approval": return "等你批准"
        default: return "等你处理"
        }
    }
}

func markFor(_ state: PetState) -> String {
    switch state {
    case .done: return "✓"
    case .waiting: return "!"
    case .working: return "●"
    default: return "·"
    }
}

func markColor(_ state: PetState) -> NSColor {
    switch state {
    case .done: return .systemGreen
    case .waiting: return .systemOrange
    case .working: return .controlAccentColor
    case .offline: return .tertiaryLabelColor
    default: return .secondaryLabelColor
    }
}

func taskKey(_ task: PetTask) -> String {
    "\(task.id)|\(task.finishedAt ?? 0)"
}

func taskRank(_ task: PetTask) -> Int {
    switch task.state {
    case "waiting": return 0
    case "running": return 1
    case "done": return 2
    default: return 3
    }
}

func petState(for task: PetTask) -> PetState {
    // The bridge publishes "running"; the view enum calls the same state "working".
    if task.state == "running" { return .working }
    return PetState(rawValue: task.state) ?? .idle
}

// MARK: - Pet view

final class PetView: NSView {
    var book: SpriteBook?
    var state: PetState = .offline
    var petId: String = "pikachu"
    var phase: Double = 0
    var celebrateStart: TimeInterval = 0
    var diskAlertStart: TimeInterval = 0
    var memoryAlertStart: TimeInterval = 0
    var cpuAlertStart: TimeInterval = 0

    var onActivate: ((NSEvent) -> Void)?
    var onMoved: (() -> Void)?

    static let side: CGFloat = 108
    private let petPadding: CGFloat = 4
    private var dragStart: NSPoint = .zero
    private var dragOrigin: NSPoint = .zero
    private var dragged = false

    var petRect: NSRect {
        NSRect(x: petPadding, y: petPadding, width: 100, height: 100)
    }

    override var acceptsFirstResponder: Bool { false }

    override func mouseDown(with event: NSEvent) {
        dragStart = NSEvent.mouseLocation
        dragOrigin = window?.frame.origin ?? .zero
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - dragStart.x
        let dy = current.y - dragStart.y
        if abs(dx) > 2 || abs(dy) > 2 { dragged = true }
        var frame = window.frame
        frame.origin = NSPoint(x: dragOrigin.x + dx, y: dragOrigin.y + dy)
        window.setFrame(frame, display: false)
    }

    override func mouseUp(with event: NSEvent) {
        if dragged { onMoved?() } else { onActivate?(event) }
    }

    override func rightMouseDown(with event: NSEvent) { onActivate?(event) }

    override func draw(_ dirtyRect: NSRect) {
        drawPet()
    }

    private func drawPet() {
        let sprite = (state == .working ? book?.working[petId] : book?.idle[petId]) ?? book?.idle[petId]
        guard let sprite else { return }
        let scale = petRect.width / 20

        var offsetX: CGFloat = 0
        var offsetY: CGFloat = 0
        switch state {
        case .working:
            offsetY = CGFloat(sin(phase * 4.0)) * 4
        case .waiting:
            offsetX = CGFloat(sin(phase * 6.0)) * 2
        case .idle, .offline:
            offsetY = CGFloat(sin(phase * 1.6)) * 1.2
        case .done:
            break
        }

        let now = Date().timeIntervalSince1970
        let taskElapsed = celebrateStart > 0 ? now - celebrateStart : Double.infinity
        let diskElapsed = diskAlertStart > 0 ? now - diskAlertStart : Double.infinity
        let memoryElapsed = memoryAlertStart > 0 ? now - memoryAlertStart : Double.infinity
        let cpuElapsed = cpuAlertStart > 0 ? now - cpuAlertStart : Double.infinity
        let hopElapsed = min(taskElapsed, min(diskElapsed, min(memoryElapsed, cpuElapsed)))
        let taskCelebrating = taskElapsed >= 0 && taskElapsed < 1.8
        if hopElapsed >= 0, hopElapsed < 1.8 {
            let damping = max(0.25, 1.0 - hopElapsed / 2.0)
            offsetY += -abs(CGFloat(sin(hopElapsed * Double.pi * 2.4))) * 30 * damping
        }

        let origin = NSPoint(x: petRect.minX + offsetX, y: petRect.minY + offsetY)
        NSColor.black.withAlphaComponent(0.13).setFill()
        NSBezierPath(ovalIn: NSRect(x: petRect.midX - 25, y: petRect.minY - 1, width: 50, height: 8)).fill()

        for run in sprite.runs {
            let y = origin.y + (20 - 1 - CGFloat(run.y)) * scale
            let rect = NSRect(
                x: origin.x + CGFloat(run.x) * scale,
                y: y,
                width: CGFloat(run.width) * scale,
                height: scale
            )
            run.color.setFill()
            rect.fill()
        }

        if taskCelebrating || state == .done {
            let alpha = 0.5 + 0.4 * sin(phase * 5.0)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .bold),
                .foregroundColor: NSColor.systemGreen.withAlphaComponent(alpha),
            ]
            ("✦" as NSString).draw(at: NSPoint(x: petRect.minX - 2, y: petRect.maxY - 18), withAttributes: attributes)
            ("✦" as NSString).draw(at: NSPoint(x: petRect.maxX - 8, y: petRect.maxY - 8), withAttributes: attributes)
            ("✦" as NSString).draw(at: NSPoint(x: petRect.minX + 10, y: petRect.maxY + 2), withAttributes: attributes)
        }
    }
}

// MARK: - Task list view

final class TaskListView: NSView {
    var tasks: [PetTask] = []
    var placeholder: String?
    var diskLine: String?
    var diskTone: Int = 0
    var memoryLine: String?
    var memoryTone: Int = 0
    var cpuLine: String?
    var cpuTone: Int = 0
    var onDismiss: ((PetTask) -> Void)?
    var onContextMenu: ((NSEvent) -> Void)?

    static let rowHeight: CGFloat = 22
    static let verticalPadding: CGFloat = 8
    static let footerRowHeight: CGFloat = 20
    static let titleFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
    static let stateFont = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
    static let markFont = NSFont.systemFont(ofSize: 11, weight: .bold)

    static func contentHeight(rowCount: Int, footerLines: Int) -> CGFloat {
        verticalPadding * 2
            + CGFloat(max(1, rowCount)) * rowHeight
            + CGFloat(footerLines) * footerRowHeight
    }

    static func preferredWidth(
        tasks: [PetTask],
        placeholder: String?,
        diskLine: String?,
        memoryLine: String?,
        cpuLine: String?
    ) -> CGFloat {
        var measurements: [CGFloat] = tasks.map { task in
            let state = petState(for: task)
            let title = (truncate(task.title, 20) as NSString).size(withAttributes: [.font: titleFont]).width
            let label = (stateText(for: task, state: state) as NSString).size(withAttributes: [.font: stateFont]).width
            return 24 + title + 14 + label + 22
        }
        if let placeholder {
            measurements.append((placeholder as NSString).size(withAttributes: [.font: titleFont]).width + 32)
        }
        for line in [diskLine, memoryLine, cpuLine].compactMap({ $0 }) {
            measurements.append((line as NSString).size(withAttributes: [.font: stateFont]).width + 40)
        }
        return min(360, max(150, measurements.max() ?? 150))
    }

    override func draw(_ dirtyRect: NSRect) {
        let card = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 12, yRadius: 12)
        NSColor.windowBackgroundColor.withAlphaComponent(0.95).setFill()
        card.fill()
        NSColor.separatorColor.withAlphaComponent(0.8).setStroke()
        card.lineWidth = 1
        card.stroke()

        if tasks.isEmpty {
            let text = placeholder ?? "· 待机中"
            let rowsBottom = bounds.height - Self.verticalPadding - Self.rowHeight
            (text as NSString).draw(
                at: NSPoint(x: 12, y: rowsBottom + (Self.rowHeight - 14) / 2),
                withAttributes: [.font: Self.titleFont, .foregroundColor: NSColor.secondaryLabelColor]
            )
        } else {
            for (index, task) in tasks.enumerated() {
                drawRow(task, index: index)
            }
        }

        drawFooter()
    }

    private func drawFooter() {
        var lines: [(text: String, tone: Int)] = []
        if let cpuLine { lines.append((cpuLine, cpuTone)) }
        if let memoryLine { lines.append((memoryLine, memoryTone)) }
        if let diskLine { lines.append((diskLine, diskTone)) }
        guard !lines.isEmpty else { return }

        let rowsBottom = bounds.height - Self.verticalPadding - CGFloat(max(1, tasks.count)) * Self.rowHeight
        let divider = NSBezierPath()
        divider.move(to: NSPoint(x: 10, y: rowsBottom - 0.5))
        divider.line(to: NSPoint(x: bounds.width - 10, y: rowsBottom - 0.5))
        NSColor.separatorColor.withAlphaComponent(0.45).setStroke()
        divider.lineWidth = 1
        divider.stroke()

        for (index, line) in lines.enumerated() {
            let y = Self.verticalPadding + CGFloat(index) * Self.footerRowHeight
            let toneColor: NSColor = line.tone == 2 ? .systemRed : line.tone == 1 ? .systemOrange : .secondaryLabelColor
            let mark = line.tone > 0 ? "!" : "·"
            (mark as NSString).draw(
                at: NSPoint(x: 10, y: y),
                withAttributes: [.font: Self.markFont, .foregroundColor: toneColor]
            )
            (line.text as NSString).draw(
                at: NSPoint(x: 24, y: y),
                withAttributes: [.font: Self.stateFont, .foregroundColor: toneColor]
            )
        }
    }

    private func drawRow(_ task: PetTask, index: Int) {
        let state = petState(for: task)
        let rowBottom = bounds.height - Self.verticalPadding - CGFloat(index + 1) * Self.rowHeight

        if state == .done {
            let highlight = NSBezierPath(
                roundedRect: NSRect(x: 4, y: rowBottom + 1, width: bounds.width - 8, height: Self.rowHeight - 2),
                xRadius: 7,
                yRadius: 7
            )
            NSColor.systemGreen.withAlphaComponent(0.10).setFill()
            highlight.fill()
        }

        (markFor(state) as NSString).draw(
            at: NSPoint(x: 10, y: rowBottom + 5),
            withAttributes: [.font: Self.markFont, .foregroundColor: markColor(state)]
        )

        let label = state == .done ? "已完成 ✕" : stateText(for: task, state: state)
        let labelWidth = (label as NSString).size(withAttributes: [.font: Self.stateFont]).width
        let labelX = bounds.width - 10 - labelWidth
        let titleX: CGFloat = 24
        let available = max(24, labelX - titleX - 10)

        var title = task.title
        var titleWidth = (title as NSString).size(withAttributes: [.font: Self.titleFont]).width
        while titleWidth > available, title.count > 1 {
            title = String(title.dropLast())
            titleWidth = ((title + "…") as NSString).size(withAttributes: [.font: Self.titleFont]).width
        }
        if title != task.title { title += "…" }

        (title as NSString).draw(
            at: NSPoint(x: titleX, y: rowBottom + 5),
            withAttributes: [.font: Self.titleFont, .foregroundColor: NSColor.labelColor]
        )
        (label as NSString).draw(
            at: NSPoint(x: labelX, y: rowBottom + 6),
            withAttributes: [.font: Self.stateFont, .foregroundColor: NSColor.secondaryLabelColor]
        )
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let index = Int((bounds.height - Self.verticalPadding - point.y) / Self.rowHeight)
        guard index >= 0, index < tasks.count else { return }
        let task = tasks[index]
        guard task.state == "done" else { return }
        onDismiss?(task)
    }

    override func rightMouseDown(with event: NSEvent) {
        onContextMenu?(event)
    }
}

// MARK: - Controller

final class PetController: NSObject {
    private var panel: NSPanel!
    private var petView: PetView!
    private var taskPanel: NSPanel!
    private var taskList: TaskListView!
    private var statusItem: NSStatusItem!
    private var animationTimer: Timer?
    private var pollTimer: Timer?
    private var phase: Double = 0
    private var status: PetStatus?
    private var state: PetState = .offline
    private var visibleTasks: [PetTask] = []
    private var retained: [String: PetTask] = [:]
    private var dismissed: Set<String> = []
    private var previousStates: [String: String] = [:]
    private var hasPolled = false
    private var celebrateStart: TimeInterval = 0
    private var petId: String = "pikachu"
    private var hidden = false
    private var panelHidden = false
    private var stateDirty = false
    private var diskText: String = ""
    private var diskTone: Int = 0
    private var diskAlertStart: TimeInterval = 0
    private var diskTimer: Timer?
    private var memoryText: String = ""
    private var memoryTone: Int = 0
    private var memoryAlertStart: TimeInterval = 0
    private var memoryTimer: Timer?
    private var cpuText: String = ""
    private var cpuTone: Int = 0
    private var cpuAlertStart: TimeInterval = 0
    private var cpuTimer: Timer?
    private let cpuProbe = CPUProbe()
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var shotHotKeyRef: EventHotKeyRef?
    private var screenshotHotkey = ShotHotkey.defaultHotkey
    private var screenshotHotkeyEnabled = true
    private var shotHotkeyRegistered = false
    private var screenshotActive = false
    private var shotCapturing = false
    private var shotSession: ScreenshotSession?
    private var shotSettingsController: ScreenshotSettingsController?

    private let book = SpriteBook.load()
    private let defaults = UserDefaults.standard
    private let statusPath: String = {
        if let override = ProcessInfo.processInfo.environment["DSH_PET_STATUS"] { return override }
        if let home = ProcessInfo.processInfo.environment["DSH_HOME"] {
            return home + "/pet/status.json"
        }
        return NSHomeDirectory() + "/.dsh/pet/status.json"
    }()

    func start() {
        petId = defaults.string(forKey: "petId") ?? "pikachu"
        panelHidden = defaults.bool(forKey: "taskPanelHidden")
        loadScreenshotHotkey()
        loadState()
        buildPanel()
        buildTaskPanel()
        buildStatusItem()
        restorePosition()
        refreshDisk()
        refreshMemory()
        refreshCPU()
        poll()
        startTimers()
        installHotKey()
        registerScreenshotHotKey()
    }

    private func loadState() {
        dismissed = Set(defaults.stringArray(forKey: "dismissedTasks") ?? [])
        if let data = defaults.data(forKey: "retainedTasks"),
           let list = try? JSONDecoder().decode([PetTask].self, from: data) {
            retained = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        }
    }

    private func persistState(force: Bool = false) {
        guard stateDirty || force else { return }
        stateDirty = false
        defaults.set(Array(Array(dismissed).suffix(200)), forKey: "dismissedTasks")
        if let data = try? JSONEncoder().encode(Array(retained.values.prefix(20))) {
            defaults.set(data, forKey: "retainedTasks")
        }
    }

    private func buildPanel() {
        let size = NSSize(width: PetView.side, height: PetView.side)
        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        panel.sharingType = .readOnly

        petView = PetView(frame: NSRect(origin: .zero, size: size))
        petView.book = book
        petView.onActivate = { [weak self] event in self?.showMenu(event: event) }
        petView.onMoved = { [weak self] in self?.positionChanged() }
        panel.contentView = petView
        debugLog("pet panel ready side=\(size.width) sprites=\(book.idle.count)")
    }

    private func buildTaskPanel() {
        let size = NSSize(width: 200, height: TaskListView.contentHeight(rowCount: 1, footerLines: 3))
        taskPanel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        taskPanel.isFloatingPanel = true
        taskPanel.level = .statusBar
        taskPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        taskPanel.isOpaque = false
        taskPanel.backgroundColor = .clear
        taskPanel.hasShadow = false
        taskPanel.hidesOnDeactivate = false
        taskPanel.sharingType = .readOnly
        taskList = TaskListView(frame: NSRect(origin: .zero, size: size))
        taskList.onDismiss = { [weak self] task in self?.dismiss(task) }
        taskList.onContextMenu = { [weak self] event in self?.showPanelMenu(event: event) }
        taskPanel.contentView = taskList
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "DSH Pet")
            button.image?.isTemplate = true
        }
        updateStatusMenu()
    }

    private func updateStatusMenu() {
        guard statusItem != nil else { return }
        let menu = NSMenu()
        menu.addItem(actionItem("显示宠物 (⌥⌘P)", #selector(showPet)))
        menu.addItem(actionItem("隐藏宠物 (⌥⌘P)", #selector(hidePet)))
        menu.addItem(actionItem(panelHidden ? "显示浮窗" : "隐藏浮窗", #selector(togglePanel)))
        menu.addItem(actionItem(shotMenuTitle(), #selector(startScreenshotAction)))
        menu.addItem(.separator())
        menu.addItem(actionItem("清除已完成", #selector(dismissCompleted)))
        menu.addItem(actionItem("回到右下角", #selector(resetPositionAction)))
        menu.addItem(actionItem("截图快捷键…", #selector(openShotSettingsAction)))
        menu.addItem(.separator())
        menu.addItem(actionItem("退出桌面宠物", #selector(quit)))
        statusItem.menu = menu
    }

    private func actionItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func restorePosition() {
        let size = panel.frame.size
        var origin = defaultOrigin(for: size)
        if let saved = defaults.string(forKey: "windowOrigin") {
            let parts = saved.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 { origin = NSPoint(x: parts[0], y: parts[1]) }
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: false)
        panel.setFrame(clamp(panel.frame), display: false)
        panel.orderFront(nil)
        debugLog("restored origin=\(panel.frame.origin)")
    }

    private func defaultOrigin(for size: NSSize) -> NSPoint {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: screen.maxX - size.width - 24, y: screen.minY + 80)
    }

    private func clamp(_ frame: NSRect) -> NSRect {
        let screen = NSScreen.screens.first { $0.visibleFrame.intersects(frame) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return frame }
        var result = frame
        result.origin.x = min(max(result.origin.x, visible.minX + 4), visible.maxX - frame.width - 4)
        result.origin.y = min(max(result.origin.y, visible.minY + 4), visible.maxY - frame.height - 4)
        return result
    }

    private func positionChanged() {
        panel.setFrame(clamp(panel.frame), display: false)
        defaults.set("\(Int(panel.frame.origin.x)),\(Int(panel.frame.origin.y))", forKey: "windowOrigin")
        layoutTaskPanel()
    }

    private func refreshDisk() {
        if let info = DiskProbe.read() {
            let gib = 1_073_741_824.0
            let freeGB = Double(info.free) / gib
            let tone = freeGB < 8 ? 2 : (freeGB < 20 ? 1 : 0)
            let usedPercent = info.total > 0
                ? Int(((Double(info.total - info.free) / Double(info.total)) * 100).rounded())
                : 0
            let freeText = ByteCountFormatter.string(fromByteCount: info.free, countStyle: .file)
            let totalText = ByteCountFormatter.string(fromByteCount: info.total, countStyle: .file)
            switch tone {
            case 2:
                diskText = "空间严重不足 · 剩 \(freeText) / \(totalText)"
            case 1:
                diskText = "空间不足 · 剩 \(freeText) / \(totalText)"
            default:
                diskText = "磁盘 \(usedPercent)% 已用 · 剩 \(freeText) / \(totalText)"
            }
            if tone > diskTone {
                diskAlertStart = Date().timeIntervalSince1970
                debugLog("disk alert tone=\(tone) free=\(freeText)")
            }
            diskTone = tone
            debugLog("disk free=\(info.free) total=\(info.total) tone=\(tone)")
        }
        refresh()
    }

    private func refreshMemory() {
        if let info = MemoryProbe.read() {
            let usedBytes = max(0, info.used)
            let totalBytes = max(1, info.total)
            let usedPercent = Int((Double(usedBytes) / Double(totalBytes) * 100).rounded())
            let usedText = ByteCountFormatter.string(fromByteCount: usedBytes, countStyle: .memory)
            let totalText = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .memory)
            let tone = usedPercent >= 90 ? 2 : (usedPercent >= 80 ? 1 : 0)
            switch tone {
            case 2:
                memoryText = "内存紧张 · 已用 \(usedText) / \(totalText)"
            case 1:
                memoryText = "内存偏高 · 已用 \(usedText) / \(totalText)"
            default:
                memoryText = "内存 \(usedPercent)% 已用 · \(usedText) / \(totalText)"
            }
            if tone > memoryTone {
                memoryAlertStart = Date().timeIntervalSince1970
                debugLog("memory alert tone=\(tone) used=\(usedText)")
            }
            memoryTone = tone
            debugLog("memory used=\(usedBytes) total=\(totalBytes) percent=\(usedPercent) tone=\(tone)")
        }
        refresh()
    }

    private func refreshCPU() {
        if let info = cpuProbe.read() {
            let tone = info.usagePercent >= 90 ? 2 : (info.usagePercent >= 80 ? 1 : 0)
            switch tone {
            case 2:
                cpuText = "CPU 紧张 · \(info.usagePercent)% · \(info.cores) 核"
            case 1:
                cpuText = "CPU 偏高 · \(info.usagePercent)% · \(info.cores) 核"
            default:
                cpuText = "CPU \(info.usagePercent)% 使用 · \(info.cores) 核"
            }
            if tone > cpuTone {
                cpuAlertStart = Date().timeIntervalSince1970
                debugLog("cpu alert tone=\(tone) usage=\(info.usagePercent)%")
            }
            cpuTone = tone
            debugLog("cpu usage=\(info.usagePercent)% cores=\(info.cores) tone=\(tone)")
        }
        refresh()
    }

    private func installHotKey() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let event, let userData else { return noErr }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr, hotKeyID.signature == OSType(0x44534850) else { return noErr }
                let controller = Unmanaged<PetController>.fromOpaque(userData).takeUnretainedValue()
                switch hotKeyID.id {
                case 1:
                    controller.toggleVisible()
                case 2:
                    controller.startScreenshot()
                default:
                    break
                }
                return noErr
            },
            1,
            &eventType,
            userData,
            &hotKeyHandler
        )
        let hotKeyID = EventHotKeyID(signature: OSType(0x44534850), id: 1)
        let hotKeyStatus = RegisterEventHotKey(
            UInt32(kVK_ANSI_P),
            UInt32(cmdKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        debugLog("hotkey handler=\(handlerStatus) register=\(hotKeyStatus)")
    }

    @objc private func toggleVisible() {
        if screenshotActive { return }
        if hidden || !panel.isVisible {
            showPet()
        } else {
            hidePet()
        }
    }

    private func startTimers() {
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.phase += 1.0 / 30.0
            self.petView.phase = self.phase
            self.petView.needsDisplay = true
        }
        RunLoop.main.add(animationTimer!, forMode: .common)

        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.poll()
        }
        RunLoop.main.add(pollTimer!, forMode: .common)

        diskTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshDisk()
        }
        RunLoop.main.add(diskTimer!, forMode: .common)

        memoryTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.refreshMemory()
        }
        RunLoop.main.add(memoryTimer!, forMode: .common)

        cpuTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refreshCPU()
        }
        RunLoop.main.add(cpuTimer!, forMode: .common)
    }

    private func poll() {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: statusPath)),
              let decoded = try? JSONDecoder().decode(PetStatus.self, from: data) else {
            acceptOffline()
            return
        }
        let age = Date().timeIntervalSince1970 * 1000 - decoded.updatedAt
        if decoded.offline == true || age > 6000 {
            acceptOffline()
            return
        }
        status = decoded
        accept(decoded)
    }

    private func acceptOffline() {
        status = nil
        if !retained.isEmpty {
            retained.removeAll()
            stateDirty = true
            persistState()
        }
        previousStates.removeAll()
        hasPolled = false
        visibleTasks = []
        refresh()
        debugLog("poll offline")
    }

    private func accept(_ decoded: PetStatus) {
        let now = Date().timeIntervalSince1970
        for task in decoded.tasks {
            switch task.state {
            case "running", "waiting":
                if retained.removeValue(forKey: task.id) != nil { stateDirty = true }
            case "done":
                if retained[task.id] == nil { stateDirty = true }
                retained[task.id] = task
            default:
                break
            }
        }

        var merged = decoded.tasks.filter { $0.state != "idle" }
        for (_, task) in retained where !merged.contains(where: { $0.id == task.id }) {
            merged.append(task)
        }
        merged = merged.filter { !dismissed.contains(taskKey($0)) }
        if merged.count > 5 {
            let active = merged.filter { $0.state == "waiting" || $0.state == "running" }
            let recentDone = merged
                .filter { $0.state == "done" }
                .sorted { ($0.finishedAt ?? 0) > ($1.finishedAt ?? 0) }
                .prefix(4)
            merged = active + recentDone
        }
        if merged.isEmpty, let idle = decoded.tasks.first(where: { $0.state == "idle" }) {
            merged = [idle]
        }
        merged.sort { left, right in
            let leftRank = taskRank(left)
            let rightRank = taskRank(right)
            if leftRank != rightRank { return leftRank < rightRank }
            return (right.finishedAt ?? right.since ?? 0) > (left.finishedAt ?? left.since ?? 0)
        }

        let states = Dictionary(uniqueKeysWithValues: merged.map { ($0.id, $0.state) })
        if !hasPolled {
            hasPolled = true
        } else {
            for task in merged where task.state == "done" {
                if previousStates[task.id] != "done" {
                    celebrateStart = now
                    debugLog("celebrate task=\(task.title)")
                }
            }
        }
        previousStates = states
        visibleTasks = merged
        persistState()
        refresh()
    }

    private func computeState() -> PetState {
        if status == nil { return .offline }
        if visibleTasks.contains(where: { $0.state == "waiting" }) { return .waiting }
        if visibleTasks.contains(where: { $0.state == "running" }) { return .working }
        if Date().timeIntervalSince1970 < celebrateStart + 1.8 { return .done }
        return .idle
    }

    private func refresh() {
        state = computeState()
        petView.state = state
        petView.petId = petId
        petView.celebrateStart = celebrateStart
        petView.diskAlertStart = diskAlertStart
        petView.memoryAlertStart = memoryAlertStart
        petView.cpuAlertStart = cpuAlertStart
        petView.needsDisplay = true

        let placeholder: String? = status == nil ? "· DSH 未运行" : (visibleTasks.isEmpty ? "· 待机中" : nil)
        let rows = visibleTasks.count
        let diskLine = diskText.isEmpty ? nil : diskText
        let memoryLine = memoryText.isEmpty ? nil : memoryText
        let cpuLine = cpuText.isEmpty ? nil : cpuText
        let footerLines = (diskLine == nil ? 0 : 1) + (memoryLine == nil ? 0 : 1) + (cpuLine == nil ? 0 : 1)
        let width = TaskListView.preferredWidth(
            tasks: visibleTasks,
            placeholder: placeholder,
            diskLine: diskLine,
            memoryLine: memoryLine,
            cpuLine: cpuLine
        )
        let height = TaskListView.contentHeight(rowCount: rows, footerLines: footerLines)
        taskList.tasks = visibleTasks
        taskList.placeholder = placeholder
        taskList.diskLine = diskLine
        taskList.diskTone = diskTone
        taskList.memoryLine = memoryLine
        taskList.memoryTone = memoryTone
        taskList.cpuLine = cpuLine
        taskList.cpuTone = cpuTone
        taskList.frame = NSRect(origin: .zero, size: NSSize(width: width, height: height))
        taskList.needsDisplay = true
        if abs(taskPanel.frame.width - width) > 0.5 || abs(taskPanel.frame.height - height) > 0.5 {
            taskPanel.setContentSize(NSSize(width: width, height: height))
        }
        if !hidden && !panelHidden && !screenshotActive { taskPanel.orderFront(nil) }
        layoutTaskPanel()
    }

    private func layoutTaskPanel() {
        guard panel != nil, taskPanel != nil else { return }
        let petFrame = panel.frame
        let size = taskPanel.frame.size
        let screen = NSScreen.screens.first { $0.visibleFrame.intersects(petFrame) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var origin = NSPoint(x: petFrame.maxX - size.width, y: petFrame.maxY + 6)
        if origin.y + size.height > visible.maxY {
            origin.y = petFrame.minY - size.height - 6
        }
        origin.x = min(max(origin.x, visible.minX + 4), visible.maxX - size.width - 4)
        origin.y = max(origin.y, visible.minY + 4)
        taskPanel.setFrameOrigin(origin)
    }

    private func dismiss(_ task: PetTask) {
        dismissed.insert(taskKey(task))
        retained.removeValue(forKey: task.id)
        stateDirty = true
        persistState()
        poll()
        debugLog("dismissed task=\(task.title)")
    }

    @objc private func dismissCompleted() {
        for task in visibleTasks where task.state == "done" {
            dismissed.insert(taskKey(task))
            retained.removeValue(forKey: task.id)
        }
        stateDirty = true
        persistState()
        poll()
    }

    private func showMenu(event: NSEvent) {
        let menu = NSMenu()
        let avatars = NSMenu()
        for pet in petCatalog {
            let item = actionItem(pet.name, #selector(selectPet(_:)))
            item.representedObject = pet.id
            item.state = pet.id == petId ? .on : .off
            avatars.addItem(item)
        }
        let avatarItem = NSMenuItem(title: "宠物形象", action: nil, keyEquivalent: "")
        avatarItem.submenu = avatars
        menu.addItem(avatarItem)
        if visibleTasks.contains(where: { $0.state == "done" }) {
            menu.addItem(actionItem("清除已完成", #selector(dismissCompleted)))
        }
        menu.addItem(actionItem(shotMenuTitle(), #selector(startScreenshotAction)))
        menu.addItem(actionItem("截图快捷键…", #selector(openShotSettingsAction)))
        menu.addItem(actionItem("回到右下角", #selector(resetPositionAction)))
        menu.addItem(actionItem(panelHidden ? "显示浮窗" : "隐藏浮窗", #selector(togglePanel)))
        menu.addItem(actionItem("隐藏宠物", #selector(hidePet)))
        menu.addItem(.separator())
        menu.addItem(actionItem("退出桌面宠物", #selector(quit)))
        NSMenu.popUpContextMenu(menu, with: event, for: petView)
    }

    private func showPanelMenu(event: NSEvent) {
        let menu = NSMenu()
        menu.addItem(actionItem("隐藏浮窗", #selector(hidePanel)))
        NSMenu.popUpContextMenu(menu, with: event, for: taskList)
    }

    private func shotMenuTitle() -> String {
        if screenshotHotkeyEnabled, shotHotkeyRegistered {
            return "截图 (\(screenshotHotkey.label))"
        }
        return "截图"
    }

    @objc private func selectPet(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        petId = id
        defaults.set(id, forKey: "petId")
        petView.petId = petId
        petView.needsDisplay = true
        refresh()
    }

    @objc private func resetPositionAction() {
        let origin = defaultOrigin(for: panel.frame.size)
        panel.setFrame(NSRect(origin: origin, size: panel.frame.size), display: true)
        panel.setFrame(clamp(panel.frame), display: true)
        defaults.set("\(Int(panel.frame.origin.x)),\(Int(panel.frame.origin.y))", forKey: "windowOrigin")
        if hidden { showPet() } else { layoutTaskPanel() }
    }

    @objc private func togglePanel() {
        if panelHidden {
            showPanel()
        } else {
            hidePanel()
        }
    }

    @objc private func hidePanel() {
        panelHidden = true
        taskPanel.orderOut(nil)
        defaults.set(true, forKey: "taskPanelHidden")
        updateStatusMenu()
        debugLog("panel hidden")
    }

    private func showPanel() {
        panelHidden = false
        defaults.set(false, forKey: "taskPanelHidden")
        if !hidden, !screenshotActive {
            taskPanel.orderFront(nil)
            refresh()
        }
        updateStatusMenu()
        debugLog("panel shown")
    }

    @objc private func hidePet() {
        hidden = true
        taskPanel.orderOut(nil)
        panel.orderOut(nil)
    }

    @objc private func showPet() {
        hidden = false
        panel.orderFront(nil)
        refresh()
        updateStatusMenu()
    }

    // MARK: - Screenshot

    private func loadScreenshotHotkey() {
        if defaults.object(forKey: "screenshotHotkeyEnabled") != nil {
            screenshotHotkeyEnabled = defaults.bool(forKey: "screenshotHotkeyEnabled")
        }
        if let code = defaults.object(forKey: "screenshotHotkeyKeyCode") as? NSNumber,
           let modifiers = defaults.object(forKey: "screenshotHotkeyModifiers") as? NSNumber {
            let candidate = ShotHotkey(
                keyCode: code.uint32Value,
                modifiers: modifiers.uint32Value
            )
            if ShotHotkey.validate(candidate) == nil {
                screenshotHotkey = candidate
            }
        }
    }

    private func registerShotEventHotKey(_ hotkey: ShotHotkey) -> EventHotKeyRef? {
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x44534850), id: 2)
        let status = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        return status == noErr ? ref : nil
    }

    @discardableResult
    private func registerScreenshotHotKey() -> Bool {
        if let ref = shotHotKeyRef {
            UnregisterEventHotKey(ref)
            shotHotKeyRef = nil
        }
        shotHotkeyRegistered = false
        if screenshotHotkeyEnabled, let ref = registerShotEventHotKey(screenshotHotkey) {
            shotHotKeyRef = ref
            shotHotkeyRegistered = true
        }
        debugLog(
            "screenshot hotkey enabled=\(screenshotHotkeyEnabled) registered=\(shotHotkeyRegistered) key=\(screenshotHotkey.label)"
        )
        updateStatusMenu()
        return shotHotkeyRegistered
    }

    func applyScreenshotHotkey(_ hotkey: ShotHotkey?) -> String? {
        guard let hotkey else {
            screenshotHotkeyEnabled = false
            if let ref = shotHotKeyRef {
                UnregisterEventHotKey(ref)
                shotHotKeyRef = nil
            }
            shotHotkeyRegistered = false
            defaults.set(false, forKey: "screenshotHotkeyEnabled")
            updateStatusMenu()
            debugLog("screenshot hotkey disabled")
            return nil
        }
        if let reason = ShotHotkey.validate(hotkey) {
            return reason
        }
        if screenshotHotkeyEnabled, shotHotkeyRegistered, screenshotHotkey == hotkey {
            return nil
        }
        if let ref = shotHotKeyRef {
            UnregisterEventHotKey(ref)
            shotHotKeyRef = nil
        }
        shotHotkeyRegistered = false
        if let ref = registerShotEventHotKey(hotkey) {
            shotHotKeyRef = ref
            shotHotkeyRegistered = true
            screenshotHotkey = hotkey
            screenshotHotkeyEnabled = true
            defaults.set(true, forKey: "screenshotHotkeyEnabled")
            defaults.set(Int(hotkey.keyCode), forKey: "screenshotHotkeyKeyCode")
            defaults.set(Int(hotkey.modifiers), forKey: "screenshotHotkeyModifiers")
            updateStatusMenu()
            debugLog("screenshot hotkey set to \(hotkey.label)")
            return nil
        }
        if screenshotHotkeyEnabled, let ref = registerShotEventHotKey(screenshotHotkey) {
            shotHotKeyRef = ref
            shotHotkeyRegistered = true
        }
        updateStatusMenu()
        return "快捷键注册失败，可能已被其他软件占用"
    }

    @objc private func openShotSettingsAction() {
        if let existing = shotSettingsController {
            existing.showWindow()
            return
        }
        let controller = ScreenshotSettingsController(
            currentHotkey: screenshotHotkeyEnabled ? screenshotHotkey : nil,
            registered: shotHotkeyRegistered,
            onApply: { [weak self] hotkey in
                self?.applyScreenshotHotkey(hotkey) ?? "设置窗口无效"
            }
        )
        shotSettingsController = controller
        controller.showWindow()
    }

    @objc private func startScreenshotAction() {
        startScreenshot()
    }

    func startScreenshot() {
        if let session = shotSession, session.isOpen {
            session.show()
            return
        }
        if shotCapturing || screenshotActive { return }
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            showScreenRecordingAlert()
            return
        }
        screenshotActive = true
        shotCapturing = true
        panel.orderOut(nil)
        taskPanel.orderOut(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            self?.captureScreenshot()
        }
    }

    private func captureScreenshot() {
        defer { shotCapturing = false }
        guard let screen = screenUnderCursor() ?? NSScreen.main else {
            screenshotEnded()
            return
        }
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            screenshotEnded()
            return
        }
        let displayID = CGDirectDisplayID(number.uint32Value)
        captureDisplayImage(displayID: displayID, pixelScale: screen.backingScaleFactor) { [weak self] image in
            guard let self else { return }
            guard let image else {
                self.screenshotEnded()
                self.showScreenshotFailedAlert()
                return
            }
            debugLog(
                "screenshot captured pixels=\(image.width)x\(image.height) screenPoints=\(screen.frame.width)x\(screen.frame.height)"
            )
            let scale = CGFloat(image.width) / max(1, screen.frame.width)
            let nsImage = NSImage(cgImage: image, size: screen.frame.size)
            let label = self.screenshotHotkeyEnabled && self.shotHotkeyRegistered ? self.screenshotHotkey.label : ""
            let session = ScreenshotSession(
                screen: screen,
                image: nsImage,
                pixelScale: scale,
                hotkeyLabel: label,
                onEnd: { [weak self] in self?.screenshotEnded() }
            )
            self.shotSession = session
            session.show()
        }
    }

    private func captureDisplayImage(
        displayID: CGDirectDisplayID,
        pixelScale: CGFloat,
        completion: @escaping (CGImage?) -> Void
    ) {
        if #available(macOS 14.0, *) {
            Task {
                do {
                    let content = try await SCShareableContent.excludingDesktopWindows(
                        false,
                        onScreenWindowsOnly: true
                    )
                    guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
                        await MainActor.run { completion(nil) }
                        return
                    }
                    let filter = SCContentFilter(display: display, excludingWindows: [])
                    let configuration = SCStreamConfiguration()
                    // SCDisplay reports its size in points. Capture at the display's
                    // physical pixel resolution so Retina screens are not upscaled
                    // (2x points would otherwise produce a blurry 1x image).
                    configuration.width = Int((CGFloat(display.width) * pixelScale).rounded())
                    configuration.height = Int((CGFloat(display.height) * pixelScale).rounded())
                    configuration.showsCursor = false
                    let image = try await SCScreenshotManager.captureImage(
                        contentFilter: filter,
                        configuration: configuration
                    )
                    await MainActor.run { completion(image) }
                } catch {
                    debugLog("screenshot capture failed: \(error.localizedDescription)")
                    await MainActor.run { completion(nil) }
                }
            }
        } else {
            // macOS 13 fallback. The legacy symbol is resolved dynamically so the
            // project still compiles against SDKs that mark it unavailable.
            typealias LegacyDisplayCapture = @convention(c) (CGDirectDisplayID) -> Unmanaged<CGImage>?
            if let handle = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_LAZY),
               let symbol = dlsym(handle, "CGDisplayCreateImage") {
                let capture = unsafeBitCast(symbol, to: LegacyDisplayCapture.self)
                completion(capture(displayID)?.takeRetainedValue())
            } else {
                completion(nil)
            }
        }
    }

    private func screenUnderCursor() -> NSScreen? {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(point) }
    }

    private func screenshotEnded() {
        shotSession = nil
        screenshotActive = false
        if !hidden {
            panel.orderFront(nil)
            refresh()
        }
        debugLog("screenshot session ended")
    }

    private func showScreenRecordingAlert() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "需要屏幕录制权限"
        alert.informativeText = "请在「系统设置 → 隐私与安全性 → 屏幕录制」中允许 DSH Pet，然后重新截图。授权后可能需要重启 DSH Pet。"
        alert.addButton(withTitle: "知道了")
        alert.runModal()
    }

    private func showScreenshotFailedAlert() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "截图失败"
        alert.informativeText = "未能获取屏幕画面。请确认 DSH Pet 拥有「屏幕录制」权限，或稍后重试。"
        alert.addButton(withTitle: "知道了")
        alert.runModal()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

// MARK: - App delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: PetController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = PetController()
        self.controller = controller
        controller.start()
    }
}

func renderSelfTest(to path: String) {
    let size = NSSize(width: PetView.side, height: PetView.side)
    let view = PetView(frame: NSRect(origin: .zero, size: size))
    view.book = SpriteBook.load()
    view.state = .working
    view.petId = "pikachu"
    view.layoutSubtreeIfNeeded()
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(2) }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else { exit(3) }
    try? data.write(to: URL(fileURLWithPath: path))
    print("rendered \(path)")
}

func renderListSelfTest(to path: String) {
    let tasks = [
        PetTask(
            id: "render-running",
            title: "在磁盘占用下添加内存占用监控",
            state: "running",
            waiting: nil,
            since: nil,
            finishedAt: nil
        ),
        PetTask(
            id: "render-done",
            title: "检查内存告警样式",
            state: "done",
            waiting: nil,
            since: nil,
            finishedAt: 0
        ),
    ]
    let diskLine = "磁盘 87% 已用 · 剩 62.7 GB / 494 GB"
    let memoryLine = "内存 62% 已用 · 9.97 GB / 16 GB"
    let cpuLine = "CPU 23% 使用 · 8 核"
    let width = TaskListView.preferredWidth(
        tasks: tasks,
        placeholder: nil,
        diskLine: diskLine,
        memoryLine: memoryLine,
        cpuLine: cpuLine
    )
    let height = TaskListView.contentHeight(rowCount: tasks.count, footerLines: 3)
    let view = TaskListView(frame: NSRect(origin: .zero, size: NSSize(width: width, height: height)))
    let tone = Int(ProcessInfo.processInfo.environment["DSH_PET_RENDER_TONE"] ?? "") ?? 0
    view.tasks = tasks
    view.diskLine = diskLine
    view.diskTone = tone
    view.memoryLine = memoryLine
    view.memoryTone = tone
    view.cpuLine = cpuLine
    view.cpuTone = tone
    view.layoutSubtreeIfNeeded()
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(2) }
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else { exit(3) }
    try? data.write(to: URL(fileURLWithPath: path))
    print("rendered \(path)")
}

if CommandLine.arguments.contains("--disk-probe") {
    if let info = DiskProbe.read() {
        print("total=\(info.total) free=\(info.free)")
    } else {
        print("unavailable")
    }
    exit(0)
}

if CommandLine.arguments.contains("--memory-probe") {
    if let info = MemoryProbe.read() {
        print("total=\(info.total) used=\(info.used)")
    } else {
        print("unavailable")
    }
    exit(0)
}

if CommandLine.arguments.contains("--cpu-probe") {
    let probe = CPUProbe()
    _ = probe.read()
    usleep(500_000)
    if let info = probe.read() {
        print("usage=\(info.usagePercent) cores=\(info.cores)")
    } else {
        print("unavailable")
    }
    exit(0)
}

if let renderIndex = CommandLine.arguments.firstIndex(of: "--render"), renderIndex + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    renderSelfTest(to: CommandLine.arguments[renderIndex + 1])
    exit(0)
}

if let renderIndex = CommandLine.arguments.firstIndex(of: "--render-list"), renderIndex + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    renderListSelfTest(to: CommandLine.arguments[renderIndex + 1])
    exit(0)
}

if let renderIndex = CommandLine.arguments.firstIndex(of: "--render-shot"), renderIndex + 1 < CommandLine.arguments.count {
    _ = NSApplication.shared
    if !renderShotSelfTest(to: CommandLine.arguments[renderIndex + 1]) {
        exit(4)
    }
    exit(0)
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
