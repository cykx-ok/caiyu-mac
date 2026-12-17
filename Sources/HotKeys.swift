import AppKit
import Carbon
import SwiftUI

// MARK: - 快捷键模型

enum HotKeyAction: String, CaseIterable {
    case windowSwitcher
    case windowSwitcherApp
    case windowSwitcherSpace
    case commandCenter
    case commandPalette
    case regionCapture
    case menuBarOrganizer
    case menuBarPin1
    case menuBarPin2
    case menuBarPin3

    var title: String {
        switch self {
        case .windowSwitcher: return "快速切换窗口（全部）"
        case .windowSwitcherApp: return "切换当前应用的窗口"
        case .windowSwitcherSpace: return "切换当前桌面的窗口"
        case .commandCenter: return "全景调度台"
        case .commandPalette: return "全局命令面板"
        case .regionCapture: return "区域截图并钉到桌面"
        case .menuBarOrganizer: return "收起 / 展开菜单栏隐藏区"
        case .menuBarPin1: return "单项热键 · 槽位 1"
        case .menuBarPin2: return "单项热键 · 槽位 2"
        case .menuBarPin3: return "单项热键 · 槽位 3"
        }
    }

    var detail: String {
        switch self {
        case .windowSwitcher: return "呼出窗口切换面板，按住再加 ⇧ 反向"
        case .windowSwitcherApp: return "只列当前前台应用的窗口，默认 ⌥⌘Tab"
        case .windowSwitcherSpace: return "只列当前桌面的窗口，默认 ⌥`"
        case .commandCenter: return "全屏查看窗口与 CPU / 内存排行，回车跳转"
        case .commandPalette: return "搜索页面、菜单栏图标、剪贴板与命令"
        case .regionCapture: return "全局可用，截完自动钉在桌面"
        case .menuBarOrganizer: return "隐藏或显示选中的菜单栏图标；需先启用整理"
        case .menuBarPin1, .menuBarPin2, .menuBarPin3: return "在菜单栏整理页把应用固定到槽位后生效"
        }
    }

    var storageKey: String { "caiyu.hotkey.\(rawValue)" }

    var defaultShortcut: HotKeyShortcut? {
        switch self {
        case .windowSwitcher:
            return HotKeyShortcut(keyCode: UInt32(kVK_Tab), modifiers: UInt32(optionKey))
        case .windowSwitcherApp:
            return HotKeyShortcut(keyCode: UInt32(kVK_Tab), modifiers: UInt32(optionKey | cmdKey))
        case .windowSwitcherSpace:
            return HotKeyShortcut(keyCode: UInt32(kVK_ANSI_Grave), modifiers: UInt32(optionKey))
        case .commandCenter:
            return HotKeyShortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey))
        case .commandPalette:
            return HotKeyShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(optionKey | cmdKey))
        case .regionCapture:
            return HotKeyShortcut(keyCode: UInt32(kVK_ANSI_4), modifiers: UInt32(optionKey | cmdKey))
        case .menuBarOrganizer:
            return HotKeyShortcut(keyCode: UInt32(kVK_ANSI_M), modifiers: UInt32(optionKey | cmdKey))
        case .menuBarPin1, .menuBarPin2, .menuBarPin3:
            return nil
        }
    }
}

struct HotKeyShortcut: Codable, Equatable {
    var keyCode: UInt32
    /// Carbon 修饰键掩码（cmdKey / optionKey / controlKey / shiftKey）。
    var modifiers: UInt32

    static func from(event: NSEvent) -> HotKeyShortcut? {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard !flags.isEmpty else { return nil }
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        guard HotKeyShortcut.keyName(UInt32(event.keyCode)) != nil else { return nil }
        return HotKeyShortcut(keyCode: UInt32(event.keyCode), modifiers: carbon)
    }

    var display: String {
        var text = ""
        if modifiers & UInt32(controlKey) != 0 { text += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { text += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { text += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { text += "⌘" }
        return text + HotKeyShortcut.keyName(keyCode)!
    }

    var hasShift: Bool { modifiers & UInt32(shiftKey) != 0 }

    static func keyName(_ code: UInt32) -> String? {
        names[Int(code)] ?? shortcutNames[Int(code)]
    }

    private static let shortcutNames: [Int: String] = [
        kVK_Tab: "Tab", kVK_Space: "空格", kVK_Return: "↩", kVK_ANSI_KeypadEnter: "↩",
        kVK_Escape: "⎋", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_ANSI_Grave: "`", kVK_ANSI_Minus: "-", kVK_ANSI_Equal: "=",
        kVK_ANSI_LeftBracket: "[", kVK_ANSI_RightBracket: "]", kVK_ANSI_Backslash: "\\",
        kVK_ANSI_Semicolon: ";", kVK_ANSI_Quote: "'", kVK_ANSI_Comma: ",",
        kVK_ANSI_Period: ".", kVK_ANSI_Slash: "/",
    ]

    private static let names: [Int: String] = [
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E",
        kVK_ANSI_F: "F", kVK_ANSI_G: "G", kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J",
        kVK_ANSI_K: "K", kVK_ANSI_L: "L", kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O",
        kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R", kVK_ANSI_S: "S", kVK_ANSI_T: "T",
        kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X", kVK_ANSI_Y: "Y",
        kVK_ANSI_Z: "Z",
        kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3", kVK_ANSI_4: "4",
        kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9",
    ]
}

enum HotKeyStore {
    /// 未设置过 → 用默认值；显式清空 → 返回 nil。
    static func shortcut(for action: HotKeyAction, defaults: UserDefaults = .standard) -> HotKeyShortcut? {
        guard let stored = defaults.object(forKey: action.storageKey) else { return action.defaultShortcut }
        guard let data = stored as? Data, !data.isEmpty,
              let value = try? JSONDecoder().decode(HotKeyShortcut.self, from: data) else { return nil }
        return value
    }

    static func set(_ shortcut: HotKeyShortcut?, for action: HotKeyAction, defaults: UserDefaults = .standard) {
        if let shortcut, let data = try? JSONEncoder().encode(shortcut) {
            defaults.set(data, forKey: action.storageKey)
        } else {
            defaults.set(Data(), forKey: action.storageKey)
        }
        NotificationCenter.default.post(name: .caiyuHotKeysChanged, object: nil)
    }
}

extension Notification.Name {
    static let caiyuHotKeysChanged = Notification.Name("caiyu.hotkeys.changed")
}

// MARK: - 全局快捷键注册

final class HotKeyManager {
    static let shared = HotKeyManager()
    var onWindowSwitcher: ((Bool) -> Void)?
    var onWindowSwitcherApp: ((Bool) -> Void)?
    var onWindowSwitcherSpace: ((Bool) -> Void)?
    var onCommandCenter: (() -> Void)?
    var onCommandPalette: (() -> Void)?
    var onRegionCapture: (() -> Void)?
    var onMenuBarOrganizer: (() -> Void)?
    var onMenuBarPin: ((Int) -> Void)?

    private var eventHandler: EventHandlerRef?
    private var nextID: UInt32 = 1
    private var registered: [UInt32: (action: HotKeyAction, backward: Bool)] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var observer: NSObjectProtocol?
    private var running = false

    private init() {}

    func start() {
        guard !running else { return }
        running = true
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData -> OSStatus in
            guard let userData, let event else { return noErr }
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            var identifier = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            manager.fire(identifier.id)
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
        observer = NotificationCenter.default.addObserver(forName: .caiyuHotKeysChanged, object: nil, queue: .main) { [weak self] _ in
            self?.registerAll()
        }
        registerAll()
    }

    func stop() {
        guard running else { return }
        running = false
        if let observer { NotificationCenter.default.removeObserver(observer); self.observer = nil }
        if let eventHandler { RemoveEventHandler(eventHandler); self.eventHandler = nil }
        unregisterAll()
    }

    func registerAll() {
        unregisterAll()
        if let switcher = HotKeyStore.shortcut(for: .windowSwitcher) {
            register(.windowSwitcher, shortcut: switcher, backward: false)
            if !switcher.hasShift {
                let reverse = HotKeyShortcut(keyCode: switcher.keyCode, modifiers: switcher.modifiers | UInt32(shiftKey))
                register(.windowSwitcher, shortcut: reverse, backward: true)
            }
        }
        for (action, binding) in [(HotKeyAction.windowSwitcherApp, onWindowSwitcherApp != nil),
                                  (.windowSwitcherSpace, onWindowSwitcherSpace != nil)] where binding {
            if let shortcut = HotKeyStore.shortcut(for: action) {
                register(action, shortcut: shortcut, backward: false)
                if !shortcut.hasShift {
                    let reverse = HotKeyShortcut(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers | UInt32(shiftKey))
                    register(action, shortcut: reverse, backward: true)
                }
            }
        }
        if let commandCenter = HotKeyStore.shortcut(for: .commandCenter) {
            register(.commandCenter, shortcut: commandCenter, backward: false)
        }
        if let palette = HotKeyStore.shortcut(for: .commandPalette) {
            register(.commandPalette, shortcut: palette, backward: false)
        }
        for action in [HotKeyAction.menuBarPin1, .menuBarPin2, .menuBarPin3] {
            if let shortcut = HotKeyStore.shortcut(for: action) {
                register(action, shortcut: shortcut, backward: false)
            }
        }
        if let capture = HotKeyStore.shortcut(for: .regionCapture) {
            register(.regionCapture, shortcut: capture, backward: false)
        }
        if let organizer = HotKeyStore.shortcut(for: .menuBarOrganizer) {
            register(.menuBarOrganizer, shortcut: organizer, backward: false)
        }
    }

    private func unregisterAll() {
        for (_, ref) in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        registered.removeAll()
    }

    private func register(_ action: HotKeyAction, shortcut: HotKeyShortcut, backward: Bool) {
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x43594B55), id: id) // 'CYKU'
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return }
        refs[id] = ref
        registered[id] = (action, backward)
    }

    private func fire(_ id: UInt32) {
        guard let entry = registered[id] else { return }
        switch entry.action {
        case .windowSwitcher: onWindowSwitcher?(!entry.backward)
        case .windowSwitcherApp: onWindowSwitcherApp?(!entry.backward)
        case .windowSwitcherSpace: onWindowSwitcherSpace?(!entry.backward)
        case .commandCenter: onCommandCenter?()
        case .commandPalette: onCommandPalette?()
        case .regionCapture: onRegionCapture?()
        case .menuBarOrganizer: onMenuBarOrganizer?()
        case .menuBarPin1: onMenuBarPin?(0)
        case .menuBarPin2: onMenuBarPin?(1)
        case .menuBarPin3: onMenuBarPin?(2)
        }
    }

    /// 仅用于自检：确认存储往返与默认值。
    static func selfCheck() {
        let suite = "caiyu.hotkey.check.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(HotKeyStore.shortcut(for: .windowSwitcher, defaults: defaults)?.keyCode == UInt32(kVK_Tab))
        precondition(HotKeyStore.shortcut(for: .commandCenter, defaults: defaults)?.display == "⌥空格")
        precondition(HotKeyStore.shortcut(for: .regionCapture, defaults: defaults)?.display == "⌥⌘4")
        precondition(HotKeyStore.shortcut(for: .menuBarOrganizer, defaults: defaults)?.display == "⌥⌘M")
        let custom = HotKeyShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(controlKey | optionKey))
        HotKeyStore.set(custom, for: .regionCapture, defaults: defaults)
        precondition(HotKeyStore.shortcut(for: .regionCapture, defaults: defaults) == custom)
        precondition(custom.display == "⌃⌥K")
        HotKeyStore.set(nil, for: .regionCapture, defaults: defaults)
        precondition(HotKeyStore.shortcut(for: .regionCapture, defaults: defaults) == nil)
        precondition(HotKeyShortcut(keyCode: UInt32(kVK_Tab), modifiers: UInt32(optionKey | shiftKey)).display == "⌥⇧Tab")
        print("Hotkey checks passed: defaults ⌥Tab / ⌥Space / ⌥⌘4 / ⌥⌘M, roundtrip and reverse")
    }
}

// MARK: - 快捷键录制控件

struct ShortcutRecorderRow: View {
    @ObservedObject var model: Monitor
    let action: HotKeyAction
    @State private var shortcut: HotKeyShortcut?
    @State private var recording = false
    @State private var hint = ""
    @State private var monitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(action.title).font(.system(size: 12, weight: .semibold))
                    Text(recording ? "请按下新的组合键（Esc 取消）" : action.detail)
                        .font(.system(size: 10)).foregroundColor(recording ? model.apricot : model.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 4)
                Button {
                    guard !model.pond.isPreview else { return }
                    if recording { stopRecording() } else { startRecording() }
                } label: {
                    Text(recording ? "按键中…" : shortcut?.display ?? "未设置")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .frame(minWidth: 62)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .foregroundColor(recording ? model.apricot : shortcut == nil ? model.muted : model.mint)
                        .background((recording ? model.apricot : model.mint).opacity(recording || shortcut != nil ? 0.14 : 0.06),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(recording ? model.apricot.opacity(0.55) : shortcut == nil ? model.hairline : model.mint.opacity(0.32), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(action.title)快捷键，当前 \(shortcut?.display ?? "未设置")")
                if (shortcut != nil || recording) && !model.pond.isPreview {
                    Button {
                        clear()
                    } label: {
                        Image(systemName: "xmark.circle").font(.system(size: 12)).foregroundColor(model.muted)
                    }
                    .buttonStyle(.plain)
                    .help("清除快捷键")
                    .accessibilityLabel("清除\(action.title)快捷键")
                }
            }
            if !hint.isEmpty {
                Text(hint).font(.system(size: 10)).foregroundColor(model.pondWarmInk)
            }
        }
        .onAppear { shortcut = model.pond.isPreview ? action.defaultShortcut : HotKeyStore.shortcut(for: action) }
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        stopRecording()
        hint = ""
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                self.stopRecording()
                return nil
            }
            guard let candidate = HotKeyShortcut.from(event: event) else {
                self.hint = "快捷键至少需要 ⌘、⌥ 或 ⌃ 之一。"
                return nil
            }
            self.shortcut = candidate
            self.hint = ""
            HotKeyStore.set(candidate, for: self.action)
            self.stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        recording = false
    }

    private func clear() {
        stopRecording()
        shortcut = nil
        hint = ""
        HotKeyStore.set(nil, for: action)
    }
}

// MARK: - 应用最近使用顺序（窗口切换的 MRU 依据）

final class AppRecency {
    static let shared = AppRecency()
    private let lock = NSLock()
    private var order: [pid_t] = []
    private var observer: NSObjectProtocol?

    private init() {
        if let app = NSWorkspace.shared.frontmostApplication { note(app.processIdentifier) }
        observer = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                                     object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            self?.note(app.processIdentifier)
        }
    }

    private func note(_ pid: pid_t) {
        lock.lock()
        order.removeAll { $0 == pid }
        order.insert(pid, at: 0)
        if order.count > 40 { order.removeLast(order.count - 40) }
        lock.unlock()
    }

    func snapshot() -> [pid_t] {
        lock.lock(); defer { lock.unlock() }
        return order
    }

    func rank(of pid: pid_t, in snapshot: [pid_t]) -> Int {
        snapshot.firstIndex(of: pid) ?? Int.max
    }
}

// MARK: - 快速切换窗口（AltTab 风格面板）

enum SwitcherScope: Equatable {
    case all, currentApp, currentSpace

    var title: String {
        switch self {
        case .all: return "全部窗口"
        case .currentApp: return "当前应用"
        case .currentSpace: return "当前桌面"
        }
    }
}

final class WindowSwitcherModel: ObservableObject {
    @Published private(set) var windows: [WindowSnapshot] = []
    @Published private(set) var trusted = true
    @Published var query = "" { didSet { cursor = 0 } }
    @Published var currentAppOnly = false { didSet { cursor = 0 } }
    @Published var scope: SwitcherScope = .all { didSet { cursor = 0 } }
    @Published var style = 0
    @Published var cursor = 0
    let driver = AXWindowDriver()

    var frontmostAppName: String? {
        windows.first { $0.frontmostApp }?.appName
    }

    private func onscreenKeys() -> [(pid: pid_t, frame: CGRect)] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        return list.compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? Int,
                  let dict = info[kCGWindowBounds as String] as? [String: Any],
                  let x = dict["X"] as? Double, let y = dict["Y"] as? Double,
                  let w = dict["Width"] as? Double, let h = dict["H"] as? Double else { return nil }
            return (pid_t(pid), CGRect(x: x, y: y, width: w, height: h))
        }
    }

    private func isOnCurrentSpace(_ window: WindowSnapshot, keys: [(pid: pid_t, frame: CGRect)]) -> Bool {
        keys.contains { key in
            guard key.pid == window.pid else { return false }
            let inter = key.frame.intersection(window.frame)
            return !inter.isNull && inter.width * inter.height > min(300, window.frame.width * window.frame.height * 0.2)
        }
    }

    var filtered: [WindowSnapshot] {
        var list = windows
        if currentAppOnly || scope == .currentApp, let front = frontmostAppName {
            list = list.filter { $0.appName == front }
        }
        if scope == .currentSpace && !currentAppOnly {
            let keys = onscreenKeys()
            list = list.filter { isOnCurrentSpace($0, keys: keys) }
        }
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return list }
        let matcher = WindowQuery(query)
        return list.filter { matcher.matches(app: $0.appName, title: $0.title) }
    }

    func refresh() {
        trusted = driver.isTrusted
        guard trusted else {
            windows = []
            cursor = 0
            return
        }
        windows = driver.readWindows()
        if cursor >= filtered.count { cursor = max(0, filtered.count - 1) }
    }

    func move(_ delta: Int) {
        let count = filtered.count
        guard count > 0 else { cursor = 0; return }
        cursor = ((cursor + delta) % count + count) % count
    }

    @discardableResult
    func closeCursor() -> Bool {
        let items = filtered
        guard cursor >= 0, cursor < items.count else { return false }
        let target = items[cursor]
        guard driver.close(target.element, pid: target.pid) else { return false }
        windows = driver.readWindows()
        cursor = filtered.isEmpty ? 0 : min(cursor, filtered.count - 1)
        return true
    }

    @discardableResult
    func activateCursor() -> Bool {
        let items = filtered
        guard cursor >= 0, cursor < items.count else { return false }
        let target = items[cursor]
        if target.minimized { _ = driver.setMinimized(false, of: target.element, pid: target.pid) }
        driver.activate(pid: target.pid)
        driver.raise(target.element, pid: target.pid)
        return true
    }

    func clear() {
        windows = []
        query = ""
        currentAppOnly = false
        cursor = 0
    }
}

final class SwitcherPanel: NSPanel {
    var onKey: ((NSEvent) -> Bool)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func keyDown(with event: NSEvent) {
        if onKey?(event) == true { return }
        super.keyDown(with: event)
    }
}

final class WindowSwitcherController: NSObject, NSWindowDelegate {
    static let shared = WindowSwitcherController()
    let model = WindowSwitcherModel()
    private var panel: SwitcherPanel?
    private var previousPID: pid_t?

    func trigger(forward: Bool, scope: SwitcherScope = .all) {
        if let panel, panel.isVisible {
            if model.scope != scope {
                model.scope = scope
                model.cursor = 0
            }
            model.move(forward ? 1 : -1)
            return
        }
        show(forward: forward, scope: scope)
    }

    private func show(forward: Bool, scope: SwitcherScope = .all) {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        previousPID = front == ProcessInfo.processInfo.processIdentifier ? nil : front
        model.clear()
        model.scope = scope
        model.style = UserDefaults.standard.integer(forKey: "caiyu.switcher.style")
        model.refresh()
        let count = model.filtered.count
        model.cursor = forward ? (count > 1 ? 1 : 0) : max(0, count - 1)
        let panel = makePanelIfNeeded()
        position(panel)
        panel.onKey = { [weak self] event in self?.handle(event) ?? false }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func makePanelIfNeeded() -> SwitcherPanel {
        if let panel { return panel }
        let panel = SwitcherPanel(contentRect: NSRect(x: 0, y: 0, width: 440, height: 396),
                                  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.hidesOnDeactivate = false
        let root = WindowSwitcherView(model: model,
                                      onOpenSettings: { [weak self] in self?.openAccessibilitySettings() },
                                      onPick: { [weak self] in
                                          guard let self else { return }
                                          if self.model.activateCursor() { self.close(refocus: false) }
                                      })
        panel.contentView = NSHostingView(rootView: root)
        self.panel = panel
        return panel
    }

    private func position(_ panel: NSPanel) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height - 64))
    }

    private func handle(_ event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) {
            switch Int(event.keyCode) {
            case kVK_ANSI_A:
                model.currentAppOnly.toggle()
                return true
            case kVK_ANSI_W:
                _ = model.closeCursor()
                return true
            default:
                break
            }
        }
        switch Int(event.keyCode) {
        case kVK_Escape:
            close(refocus: true)
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if model.activateCursor() { close(refocus: false) }
            return true
        case kVK_DownArrow, kVK_RightArrow, kVK_Tab:
            model.move(1)
            return true
        case kVK_UpArrow, kVK_LeftArrow:
            model.move(-1)
            return true
        case kVK_Delete:
            if !model.query.isEmpty { model.query.removeLast() }
            return true
        default:
            break
        }
        if let characters = event.characters, !characters.isEmpty,
           event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            let printable = characters.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
            if !printable.isEmpty {
                model.query.append(String(String.UnicodeScalarView(printable)))
                return true
            }
        }
        return event.keyCode == UInt16(kVK_Space)
    }

    func close(refocus: Bool) {
        guard let panel else { return }
        panel.orderOut(nil)
        panel.onKey = nil
        model.clear()
        if refocus, let previousPID {
            NSRunningApplication(processIdentifier: previousPID)?.activate(options: [.activateIgnoringOtherApps])
        }
        previousPID = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        close(refocus: false)
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        close(refocus: false)
    }
}

private enum SwitcherTheme {
    static let card = Color(hex: 0x0F252D)
    static let mint = Color(hex: 0x5FD6B6)
    static let apricot = Color(hex: 0xF3B27A)
    static let ink = Color(hex: 0xF1F7F5)
    static let muted = Color(hex: 0x8FA9AD)
    static let hairline = Color.white.opacity(0.10)
}

struct WindowSwitcherView: View {
    @ObservedObject var model: WindowSwitcherModel
    var onOpenSettings: () -> Void
    var onPick: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var items: [WindowSnapshot] { model.filtered }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)).foregroundColor(SwitcherTheme.muted)
                Text(model.query.isEmpty ? "输入以筛选窗口，支持 app:终端  -排除  /正则/" : model.query)
                    .font(.system(size: 12.5, weight: model.query.isEmpty ? .regular : .semibold))
                    .foregroundColor(model.query.isEmpty ? SwitcherTheme.muted : SwitcherTheme.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if !model.query.isEmpty {
                    Button("清空") { model.query = "" }
                        .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundColor(SwitcherTheme.mint)
                }
                Button {
                    model.currentAppOnly.toggle()
                } label: {
                    Text(model.currentAppOnly ? "仅 \(model.frontmostAppName ?? "当前应用")" : model.scope.title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(model.currentAppOnly || model.scope != .all ? Color(hex: 0x0E2C34) : SwitcherTheme.muted)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(model.currentAppOnly || model.scope != .all ? SwitcherTheme.mint : Color.white.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .help("只显示当前前台应用的窗口（⌘A）")
                Text("窗口切换").font(.system(size: 10, weight: .semibold)).foregroundColor(SwitcherTheme.muted)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color.white.opacity(0.06), in: Capsule())
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(SwitcherTheme.hairline, lineWidth: 1))

            if !model.trusted {
                permission
            } else if items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "rectangle.on.rectangle.slash").font(.system(size: 26)).foregroundColor(SwitcherTheme.muted)
                    Text(model.windows.isEmpty ? "没有可切换的窗口" : "没有匹配的窗口").font(.system(size: 12.5, weight: .medium)).foregroundColor(SwitcherTheme.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        if model.style == 2 {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)], spacing: 5) {
                                ForEach(Array(items.enumerated()), id: \.offset) { index, window in
                                    gridCell(window, index: index).id(index)
                                }
                            }
                            .padding(.vertical, 1)
                        } else {
                            VStack(spacing: model.style == 1 ? 2 : 4) {
                                ForEach(Array(items.enumerated()), id: \.offset) { index, window in
                                    row(window, index: index).id(index)
                                }
                            }
                            .padding(.vertical, 1)
                        }
                    }
                    .scrollIndicators(.visible)
                    .onChange(of: model.cursor) { value in
                        withAnimation(reduced ? nil : .easeOut(duration: 0.12)) { proxy.scrollTo(value, anchor: .center) }
                    }
                }
            }

            HStack(spacing: 8) {
                Text("↑↓ 选择 · 回车切换 · ⌘W 关闭 · ⌘A 当前应用 · esc 取消 · 输入筛选")
                    .font(.system(size: 10)).foregroundColor(SwitcherTheme.muted).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 2)
                Text("\(items.count) / \(model.windows.count)")
                    .font(.system(size: 10, weight: .medium)).foregroundColor(SwitcherTheme.muted).monospacedDigit()
            }
        }
        .padding(12)
        .frame(width: 440, height: 396, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(SwitcherTheme.card.opacity(0.98))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(SwitcherTheme.mint.opacity(0.22), lineWidth: 1))
        )
        .environment(\.colorScheme, .dark)
    }

    private var permission: some View {
        VStack(spacing: 9) {
            Image(systemName: "lock.shield").font(.system(size: 26)).foregroundColor(SwitcherTheme.apricot)
            Text("读取窗口列表需要辅助功能权限").font(.system(size: 13, weight: .semibold)).foregroundColor(SwitcherTheme.ink)
            Text("没有权限时不会读取任何窗口；可在系统设置中允许后重新按快捷键。")
                .font(.system(size: 11)).foregroundColor(SwitcherTheme.muted).multilineTextAlignment(.center)
            Button("打开系统设置") { onOpenSettings() }
                .buttonStyle(.plain).font(.system(size: 11.5, weight: .semibold)).foregroundColor(Color(hex: 0x0E2C34))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(SwitcherTheme.mint, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ window: WindowSnapshot, index: Int) -> some View {
        let selected = index == model.cursor
        return Button {
            model.cursor = index
            onPick()
        } label: {
            HStack(spacing: 10) {
                Image(nsImage: appIcon(window.pid))
                    .resizable().interpolation(.high).frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(window.appName).font(.system(size: 11, weight: .semibold)).foregroundColor(SwitcherTheme.mint).lineLimit(1)
                        if window.minimized { tag("已收起", color: SwitcherTheme.apricot) }
                        if window.frontmostApp { tag("前台", color: SwitcherTheme.mint) }
                        Spacer(minLength: 2)
                    }
                    Text(window.title).font(.system(size: 12.5, weight: .medium)).foregroundColor(SwitcherTheme.ink)
                        .lineLimit(1).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    if model.style != 1 {
                        Text("\(WindowLayout.screenName(for: window.frame, screens: NSScreen.screens) ?? "屏幕") · \(Int(window.frame.width))×\(Int(window.frame.height))")
                            .font(.system(size: 9.5)).foregroundColor(SwitcherTheme.muted).monospacedDigit().lineLimit(1)
                    }
                }
                if selected {
                    Image(systemName: "return").font(.system(size: 10, weight: .semibold)).foregroundColor(SwitcherTheme.mint)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, model.style == 1 ? 5 : 8)
            .background(selected ? SwitcherTheme.mint.opacity(0.18) : Color.white.opacity(0.035),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(selected ? SwitcherTheme.mint.opacity(0.5) : SwitcherTheme.hairline, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in if inside { model.cursor = index } }
        .accessibilityLabel("切换到 \(window.appName)，\(window.title)")
    }

    private func gridCell(_ window: WindowSnapshot, index: Int) -> some View {
        let selected = index == model.cursor
        return Button {
            model.cursor = index
            onPick()
        } label: {
            HStack(spacing: 7) {
                Image(nsImage: appIcon(window.pid)).resizable().interpolation(.high).frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text(window.appName).font(.system(size: 9.5, weight: .semibold)).foregroundColor(SwitcherTheme.mint).lineLimit(1)
                    Text(window.title).font(.system(size: 11, weight: .medium)).foregroundColor(SwitcherTheme.ink).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).padding(.vertical, 7)
            .background(selected ? SwitcherTheme.mint.opacity(0.18) : Color.white.opacity(0.035),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(selected ? SwitcherTheme.mint.opacity(0.5) : SwitcherTheme.hairline, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in if inside { model.cursor = index } }
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 9, weight: .semibold))
            .padding(.horizontal, 4).padding(.vertical, 1)
            .foregroundColor(color)
            .background(color.opacity(0.14), in: Capsule())
    }

    private func appIcon(_ pid: pid_t) -> NSImage {
        if let app = NSRunningApplication(processIdentifier: pid), let icon = app.icon { return icon }
        return NSWorkspace.shared.icon(forFile: "/System/Applications")
    }
}