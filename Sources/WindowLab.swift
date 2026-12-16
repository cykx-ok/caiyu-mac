import AppKit
import ApplicationServices
import SwiftUI

struct WindowSnapshot {
    let element: AXUIElement
    let pid: pid_t
    let appName: String
    let title: String
    let frame: CGRect
    let minimized: Bool
    let frontmostApp: Bool
    let order: Int
}

protocol WindowDriver: AnyObject {
    var isTrusted: Bool { get }
    func readWindows() -> [WindowSnapshot]
    func frame(of element: AXUIElement, pid: pid_t) -> CGRect?
    func minimized(of element: AXUIElement, pid: pid_t) -> Bool?
    func setFrame(_ frame: CGRect, of element: AXUIElement, pid: pid_t) -> Bool
    func setMinimized(_ value: Bool, of element: AXUIElement, pid: pid_t) -> Bool
    func close(_ element: AXUIElement, pid: pid_t) -> Bool
    func activate(pid: pid_t)
    func raise(_ element: AXUIElement, pid: pid_t)
    func visibleFrames() -> [CGRect]
}

struct ManagedWindow: Identifiable {
    let id = UUID()
    let restoreKey = UUID()
    let element: AXUIElement
    let pid: pid_t
    let appName: String
    var title: String
    var frame: CGRect
    var minimized: Bool
    let frontmostApp: Bool
    let order: Int
}

private struct WindowRestoreEntry {
    let restoreKey: UUID
    let element: AXUIElement
    let pid: pid_t
    let originalFrame: CGRect
    let originalMinimized: Bool
}

enum WindowSort: String, CaseIterable {
    case front = "前台顺序"
    case app = "按应用"
}

/// 单窗口贴靠，类似 Rectangle 的基础四档；不需要全局快捷键，先在窗口页显式选择。
enum WindowSnap: String, CaseIterable {
    case left = "左半屏"
    case right = "右半屏"
    case maximize = "最大化"
    case center = "居中"

    var icon: String {
        switch self {
        case .left: return "rectangle.lefthalf.inset.filled"
        case .right: return "rectangle.righthalf.inset.filled"
        case .maximize: return "rectangle.inset.filled"
        case .center: return "rectangle.center.inset.filled"
        }
    }
}

/// Screen geometry in Accessibility coordinates (origin at the primary display's
/// top-left, y grows downward). Pure helpers keep multi-display rollback testable.
enum WindowLayout {
    static let gap: CGFloat = 8
    static let minimumWindowWidth: CGFloat = 72
    static let minimumWindowHeight: CGFloat = 48

    static func primaryHeight(_ screens: [NSScreen]) -> CGFloat {
        (screens.first { $0.frame.origin == .zero } ?? screens.first)?.frame.height ?? 0
    }

    static func axFrame(from nsFrame: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: nsFrame.minX, y: primaryHeight - nsFrame.maxY, width: nsFrame.width, height: nsFrame.height)
    }

    static func visibleFrames(for screens: [NSScreen]) -> [CGRect] {
        let primary = primaryHeight(screens)
        return screens.map { axFrame(from: $0.visibleFrame, primaryHeight: primary) }
    }

    static func targetVisibleFrame(for frame: CGRect, in screens: [CGRect]) -> CGRect? {
        guard !screens.isEmpty else { return nil }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        if let containing = screens.first(where: { $0.contains(center) }) { return containing }
        let ranked = screens.map { screen -> (CGRect, CGFloat) in
            let intersection = frame.intersection(screen)
            let area = intersection.isNull ? 0 : intersection.width * intersection.height
            let dx = max(screen.minX - frame.midX, 0, frame.midX - screen.maxX)
            let dy = max(screen.minY - frame.midY, 0, frame.midY - screen.maxY)
            return (screen, area > 0 ? 1_000_000_000 + area : -sqrt(dx * dx + dy * dy))
        }
        return ranked.max { $0.1 < $1.1 }?.0
    }

    static func snap(_ action: WindowSnap, current: CGRect, visible: CGRect, gap: CGFloat = gap) -> CGRect {
        let inner = visible.insetBy(dx: gap, dy: gap)
        switch action {
        case .left:
            let width = floor((inner.width - gap) / 2)
            return CGRect(x: inner.minX, y: inner.minY, width: max(minimumWindowWidth, width), height: inner.height)
        case .right:
            let width = floor((inner.width - gap) / 2)
            return CGRect(x: inner.maxX - width, y: inner.minY, width: max(minimumWindowWidth, width), height: inner.height)
        case .maximize:
            return inner
        case .center:
            let width = min(max(minimumWindowWidth, current.width), inner.width * 0.72)
            let height = min(max(minimumWindowHeight, current.height), inner.height * 0.8)
            return CGRect(x: inner.midX - width / 2, y: inner.midY - height / 2, width: width, height: height)
        }
    }

    static func sideBySide(in visible: CGRect, gap: CGFloat = gap) -> (left: CGRect, right: CGRect) {
        let innerWidth = max(120, visible.width - gap * 3)
        let innerHeight = max(120, visible.height - gap * 2)
        let half = floor(innerWidth / 2)
        let left = CGRect(x: visible.minX + gap, y: visible.minY + gap, width: half, height: innerHeight)
        let right = CGRect(x: left.maxX + gap, y: visible.minY + gap, width: innerWidth - half, height: innerHeight)
        return (left, right)
    }

    /// Keeps an original frame untouched while its display exists. When a display
    /// was removed, the window is brought back onto the nearest surviving screen.
    static func clamp(_ frame: CGRect, into screens: [CGRect]) -> CGRect {
        guard !screens.isEmpty else { return frame }
        if screens.contains(where: { !$0.intersection(frame).isNull && !$0.intersection(frame).isEmpty }) { return frame }
        guard let screen = targetVisibleFrame(for: frame, in: screens) else { return frame }
        let width = min(max(minimumWindowWidth, frame.width), screen.width)
        let height = min(max(minimumWindowHeight, frame.height), screen.height)
        let x = min(max(frame.minX, screen.minX), max(screen.minX, screen.maxX - width))
        let y = min(max(frame.minY, screen.minY), max(screen.minY, screen.maxY - height))
        return CGRect(x: x, y: y, width: width, height: height)
    }

    static func screenName(for frame: CGRect, screens: [NSScreen]) -> String? {
        let main = primaryHeight(screens)
        let nsCenterY = main - frame.midY
        let center = CGPoint(x: frame.midX, y: nsCenterY)
        let ordered = screens.sorted { a, b in
            let areaA = a.frame.intersection(frame).isNull ? 0 : a.frame.intersection(frame).width * a.frame.intersection(frame).height
            let areaB = b.frame.intersection(frame).isNull ? 0 : b.frame.intersection(frame).width * b.frame.intersection(frame).height
            return areaA > areaB
        }
        guard let matched = screens.first(where: { $0.frame.contains(center) }) ?? ordered.first else { return nil }
        let name = matched.localizedName
        if name.localizedCaseInsensitiveContains("Built-in") { return "内置屏" }
        return name.isEmpty ? "屏幕" : name
    }
}

/// Search grammar adapted from tab managers: quoted phrases, `app:`, `title:`,
/// `-exclude`, and `/regular expression/`. It only ever matches in-memory titles.
struct WindowQuery: Equatable {
    enum Kind: Equatable { case any, app, title, exclude }
    struct Term: Equatable {
        let kind: Kind
        let text: String
    }
    var terms: [Term] = []
    var regularExpressions: [NSRegularExpression] = []

    init() {}
    init(_ raw: String) {
        let source = String(raw.prefix(120))
        var tokens: [String] = []
        var current = ""
        var quoted = false
        var escaped = false
        for character in source {
            if escaped {
                current.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "\"" {
                quoted.toggle()
            } else if character.isWhitespace && !quoted {
                if !current.isEmpty { tokens.append(current); current = "" }
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        for token in tokens {
            if token == "-" { continue }
            if token.count > 2, token.hasPrefix("/"), token.hasSuffix("/") {
                let pattern = String(token.dropFirst().dropLast())
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                    regularExpressions.append(regex)
                    continue
                }
            }
            var value = token
            var kind: Kind = .any
            if value.hasPrefix("-"), value.count > 1 {
                kind = .exclude
                value.removeFirst()
            } else if value.lowercased().hasPrefix("app:"), value.count > 4 {
                kind = .app
                value = String(value.dropFirst(4))
            } else if value.lowercased().hasPrefix("title:"), value.count > 6 {
                kind = .title
                value = String(value.dropFirst(6))
            }
            if !value.isEmpty { terms.append(Term(kind: kind, text: value)) }
        }
    }

    func matches(app: String, title: String) -> Bool {
        for term in terms {
            let inApp = app.localizedCaseInsensitiveContains(term.text)
            let inTitle = title.localizedCaseInsensitiveContains(term.text)
            switch term.kind {
            case .any, .app, .title:
                let haystack = term.kind == .app ? app : term.kind == .title ? title : "\(app)\n\(title)"
                if !haystack.localizedCaseInsensitiveContains(term.text) { return false }
                _ = inApp; _ = inTitle
            case .exclude:
                if inApp || inTitle { return false }
            }
        }
        if !regularExpressions.isEmpty {
            let text = "\(app)\n\(title)"
            let range = NSRange(location: 0, length: (text as NSString).length)
            if !regularExpressions.allSatisfy({ $0.firstMatch(in: text, options: [], range: range) != nil }) { return false }
        }
        return true
    }
}

final class AXWindowDriver: WindowDriver {
    var isTrusted: Bool { AXIsProcessTrusted() }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    func frame(of element: AXUIElement, pid: pid_t) -> CGRect? {
        guard let position = attribute(element, kAXPositionAttribute),
              let size = attribute(element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &point),
              AXValueGetValue(size as! AXValue, .cgSize, &extent), extent.width > 0, extent.height > 0 else { return nil }
        return CGRect(origin: point, size: extent)
    }

    func minimized(of element: AXUIElement, pid: pid_t) -> Bool? {
        attribute(element, kAXMinimizedAttribute) as? Bool
    }

    func readWindows() -> [WindowSnapshot] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        var apps = NSWorkspace.shared.runningApplications.filter {
            $0.processIdentifier != ownPID && !$0.isTerminated && $0.activationPolicy == .regular
        }
        // 最近激活过的应用排在前面（AltTab 风格的 MRU 顺序），前台应用永远第一。
        let recency = AppRecency.shared.snapshot()
        apps.sort { a, b in
            let aFront = a.processIdentifier == frontPID
            let bFront = b.processIdentifier == frontPID
            if aFront != bFront { return aFront }
            let aRank = recency.firstIndex(of: a.processIdentifier) ?? Int.max
            let bRank = recency.firstIndex(of: b.processIdentifier) ?? Int.max
            if aRank != bRank { return aRank < bRank }
            return (a.localizedName ?? "").localizedCaseInsensitiveCompare(b.localizedName ?? "") == .orderedAscending
        }
        var result: [WindowSnapshot] = []
        var order = 0
        for app in apps {
            let pid = app.processIdentifier
            let axApp = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(axApp, 0.15)
            guard let raw = attribute(axApp, kAXWindowsAttribute), let windows = raw as? [AXUIElement] else { continue }
            for window in windows.prefix(80) {
                guard let extent = frame(of: window, pid: pid),
                      extent.width >= 60, extent.height >= 40 else { continue }
                let title = ((attribute(window, kAXTitleAttribute) as? String) ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let cleaned = title.count > 160 ? String(title.prefix(160)) : title
                let isMinimized = (attribute(window, kAXMinimizedAttribute) as? Bool) ?? false
                result.append(WindowSnapshot(element: window, pid: pid, appName: app.localizedName ?? "应用",
                                             title: cleaned.isEmpty ? "（无标题窗口）" : cleaned, frame: extent,
                                             minimized: isMinimized, frontmostApp: pid == frontPID, order: order))
                order += 1
                if result.count >= 80 { return result }
            }
        }
        return result
    }

    func setFrame(_ frame: CGRect, of element: AXUIElement, pid: pid_t) -> Bool {
        var size = frame.size
        var origin = frame.origin
        guard let sizeValue = AXValueCreate(.cgSize, &size), let originValue = AXValueCreate(.cgPoint, &origin) else { return false }
        let sizeResult = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
        let originResult = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, originValue)
        guard sizeResult == .success, originResult == .success, let actual = self.frame(of: element, pid: pid) else { return false }
        let tolerance: CGFloat = 18
        return abs(actual.minX - frame.minX) <= tolerance && abs(actual.minY - frame.minY) <= tolerance
            && abs(actual.width - frame.width) <= tolerance && abs(actual.height - frame.height) <= tolerance
    }

    func setMinimized(_ value: Bool, of element: AXUIElement, pid: pid_t) -> Bool {
        AXUIElementSetAttributeValue(element, kAXMinimizedAttribute as CFString, value ? kCFBooleanTrue : kCFBooleanFalse) == .success
    }

    func close(_ element: AXUIElement, pid: pid_t) -> Bool {
        guard let raw = attribute(element, kAXCloseButtonAttribute), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return false }
        return AXUIElementPerformAction((raw as! AXUIElement), kAXPressAction as CFString) == .success
    }

    func activate(pid: pid_t) {
        NSRunningApplication(processIdentifier: pid)?.activate(options: [.activateIgnoringOtherApps])
    }

    func raise(_ element: AXUIElement, pid: pid_t) {
        _ = AXUIElementPerformAction(element, kAXRaiseAction as CFString)
    }

    func visibleFrames() -> [CGRect] {
        WindowLayout.visibleFrames(for: NSScreen.screens)
    }
}

/// Owns the in-memory window list. Titles are cleared when leaving the page;
/// only AX references and original frames stay available for explicit restore.
final class WindowWorkspace: ObservableObject {
    @Published private(set) var windows: [ManagedWindow] = []
    @Published private(set) var selection: [UUID] = []
    @Published private(set) var message = ""
    @Published private(set) var trusted = false
    @Published var query = "" {
        didSet { cursor = 0 }
    }
    @Published var sortMode: WindowSort = .front
    @Published var cursor = 0
    @Published private(set) var restoreCount = 0
    @Published private(set) var loading = false
    @Published private(set) var usageSnapshot: ProcessSnapshot = .empty
    let preview: Bool
    private(set) var autoActive = false

    static let shared = WindowWorkspace(driver: AXWindowDriver())
    static let previewWorkspace: WindowWorkspace = {
        let workspace = WindowWorkspace(driver: PreviewWindowDriver(), preview: true)
        workspace.trusted = true
        workspace.sample()
        return workspace
    }()

    private let driver: WindowDriver
    private let sampler = ProcessSampler()
    private var restoreEntries: [WindowRestoreEntry] = []
    private var autoTimer: Timer?
    private var autoTicks = 0

    init(driver: WindowDriver, preview: Bool = false) {
        self.driver = driver
        self.preview = preview
        self.trusted = preview || driver.isTrusted
        if preview { usageSnapshot = ProcessPreview.snapshot }
    }

    private func makeWindows(_ snapshots: [WindowSnapshot]) -> [ManagedWindow] {
        snapshots.map { item in
            ManagedWindow(element: item.element, pid: item.pid, appName: item.appName, title: item.title,
                          frame: item.frame, minimized: item.minimized, frontmostApp: item.frontmostApp, order: item.order)
        }
    }

    /// 窗口行显示的 CPU / 内存来自所属应用的实时进程快照。
    func usage(for window: ManagedWindow) -> AppUsage? {
        if let direct = usageSnapshot.app(forPID: window.pid) { return direct }
        return usageSnapshot.app(named: window.appName)
    }

    private func sample() {
        let snapshots = driver.readWindows()
        windows = snapshots.map { item in
            ManagedWindow(element: item.element, pid: item.pid, appName: item.appName, title: item.title,
                          frame: item.frame, minimized: item.minimized, frontmostApp: item.frontmostApp, order: item.order)
        }
        restoreEntries = windows.map {
            WindowRestoreEntry(restoreKey: $0.restoreKey, element: $0.element, pid: $0.pid,
                               originalFrame: $0.frame, originalMinimized: $0.minimized)
        }
        restoreCount = restoreEntries.count
        message = preview ? "示例窗口 · 不访问辅助功能，不读取真实窗口。" : ""
    }

    var filtered: [ManagedWindow] {
        let parser = WindowQuery(query)
        let list = windows.filter { parser.matches(app: $0.appName, title: $0.title) }
        switch sortMode {
        case .front:
            return list.sorted { $0.order == $1.order ? $0.id.uuidString < $1.id.uuidString : $0.order < $1.order }
        case .app:
            return list.sorted { a, b in
                let compared = a.appName.localizedCaseInsensitiveCompare(b.appName)
                if compared != .orderedSame { return compared == .orderedAscending }
                if a.order != b.order { return a.order < b.order }
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
        }
    }

    var duplicateIDs: Set<UUID> {
        var grouped: [String: [UUID]] = [:]
        for window in windows {
            let title = window.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, title != "（无标题窗口）" else { continue }
            grouped["\(window.pid)\u{0}\(title)", default: []].append(window.id)
        }
        return Set(grouped.values.filter { $0.count > 1 }.flatMap { $0 })
    }

    func refreshPermission() {
        trusted = preview || driver.isTrusted
    }

    func read(auto: Bool = false) {
        message = ""
        refreshPermission()
        guard trusted else {
            clearTitles()
            message = "需要辅助功能权限才能读取窗口标题与位置。点击上方按钮到系统设置开启后返回。"
            return
        }
        loading = true
        let snapshots = driver.readWindows()
        loading = false
        guard !snapshots.isEmpty else {
            clearTitles()
            message = "没有读取到其他应用的常规窗口。"
            return
        }
        windows = makeWindows(snapshots)
        restoreEntries = windows.map {
            WindowRestoreEntry(restoreKey: $0.restoreKey, element: $0.element, pid: $0.pid,
                               originalFrame: $0.frame, originalMinimized: $0.minimized)
        }
        restoreCount = restoreEntries.count
        selection = []
        query = ""
        cursor = 0
        usageSnapshot = preview ? ProcessPreview.snapshot : sampler.sample()
        message = auto
            ? "已自动显示 \(windows.count) 个窗口 · CPU / 内存每 2 秒刷新"
            : "已刷新 \(windows.count) 个窗口 · CPU / 内存每 2 秒刷新"
    }

    /// 进入窗口页即自动读取窗口与资源；停留期间每 2 秒刷新 CPU / 内存，
    /// 每 6 秒检查一次窗口列表是否有变化。离开页面立即停止并清空。
    func beginAutoRefresh() {
        if preview {
            usageSnapshot = ProcessPreview.snapshot
            return
        }
        guard !autoActive else { return }
        autoActive = true
        autoTicks = 0
        refreshPermission()
        if trusted {
            read(auto: true)
        } else {
            clearTitles()
            message = "需要辅助功能权限才能自动显示窗口名称、CPU 与内存。开启后会自动读取，无需再点按钮。"
        }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.autoTick() }
        RunLoop.main.add(timer, forMode: .common)
        autoTimer = timer
    }

    func endAutoRefresh() {
        autoActive = false
        autoTimer?.invalidate()
        autoTimer = nil
        autoTicks = 0
        if !preview {
            usageSnapshot = .empty
            sampler.reset()
        }
    }

    private func autoTick() {
        guard autoActive, !preview else { return }
        if !trusted {
            refreshPermission()
            if trusted { read(auto: true) }
            return
        }
        usageSnapshot = sampler.sample()
        autoTicks += 1
        guard autoTicks % 3 == 0 else { return }
        let snapshots = driver.readWindows()
        guard !snapshots.isEmpty else {
            if !windows.isEmpty { clearTitles(); message = "没有读取到其他应用的常规窗口。" }
            return
        }
        func signature(_ pid: pid_t, _ title: String, _ minimized: Bool, _ frame: CGRect) -> String {
            "\(pid)\u{1f}\(title)\u{1f}\(minimized)\u{1f}\(Int(frame.width))x\(Int(frame.height))"
        }
        let oldKeys = windows.map { signature($0.pid, $0.title, $0.minimized, $0.frame) }
        let newKeys = snapshots.map { signature($0.pid, $0.title, $0.minimized, $0.frame) }
        guard newKeys != oldKeys else { return }
        let selectedKeys = selection.compactMap { id in
            windows.first { $0.id == id }.map { "\($0.pid)\u{1f}\($0.title)" }
        }
        windows = makeWindows(snapshots)
        selection = selectedKeys.compactMap { key in
            windows.first { "\($0.pid)\u{1f}\($0.title)" == key }?.id
        }
        cursor = filtered.isEmpty ? 0 : min(cursor, filtered.count - 1)
    }

    /// Leaves no titles, search text or window rows behind. Restore coordinates
    /// are kept only in memory so multi-screen layouts can still be undone.
    func clearTitles() {
        windows = []
        selection = []
        query = ""
        cursor = 0
        message = restoreCount > 0 ? "窗口标题已清空；上次读取的 \(restoreCount) 个窗口位置仍可恢复。" : ""
    }

    func toggleSelection(_ window: ManagedWindow) {
        if let index = selection.firstIndex(of: window.id) {
            selection.remove(at: index)
            return
        }
        guard selection.count < 2 else {
            message = "并排最多选择两个窗口，先取消一个。"
            return
        }
        selection.append(window.id)
        message = selection.count == 2 ? "已选两个窗口，可并排比较。" : "已选第 1 个窗口，再选一个并排。"
    }

    func switchTo(_ window: ManagedWindow) {
        guard trusted || preview else {
            message = "需要辅助功能权限才能切换窗口。"
            return
        }
        if window.minimized, let index = windows.firstIndex(where: { $0.id == window.id }) {
            if driver.setMinimized(false, of: window.element, pid: window.pid) {
                windows[index].minimized = false
            }
        }
        driver.activate(pid: window.pid)
        driver.raise(window.element, pid: window.pid)
    }

    func hide(_ window: ManagedWindow) {
        guard trusted || preview else {
            message = "需要辅助功能权限才能临时收起窗口。"
            return
        }
        guard driver.setMinimized(true, of: window.element, pid: window.pid) else {
            message = "这个窗口不接受最小化，未改动其他窗口。"
            return
        }
        if let index = windows.firstIndex(where: { $0.id == window.id }) {
            windows[index].minimized = true
        }
        message = "已临时收起「\(window.appName) · \(window.title)」，可用「恢复原始位置」还原。"
    }

    func tileSelected() {
        message = ""
        guard trusted || preview else {
            message = "需要辅助功能权限才能排列窗口。"
            return
        }
        guard selection.count == 2,
              let first = windows.first(where: { $0.id == selection[0] }),
              let second = windows.first(where: { $0.id == selection[1] }) else {
            message = "请选择两个窗口再并排比较。"
            return
        }
        guard let firstFrame = driver.frame(of: first.element, pid: first.pid),
              let secondFrame = driver.frame(of: second.element, pid: second.pid) else {
            message = "其中一个窗口已关闭或无响应。"
            return
        }
        let screens = driver.visibleFrames()
        guard let screen = WindowLayout.targetVisibleFrame(for: firstFrame, in: screens) else {
            message = "没有可用的屏幕可见区域。"
            return
        }
        let targets = WindowLayout.sideBySide(in: screen)
        let firstWasMinimized = driver.minimized(of: first.element, pid: first.pid) ?? first.minimized
        let secondWasMinimized = driver.minimized(of: second.element, pid: second.pid) ?? second.minimized

        var firstTouched = false
        var secondTouched = false
        func rollback(firstFrame: CGRect, secondFrame: CGRect, firstMinimized: Bool, secondMinimized: Bool) -> Bool {
            var complete = true
            if secondTouched {
                _ = driver.setMinimized(false, of: second.element, pid: second.pid)
                if !driver.setFrame(secondFrame, of: second.element, pid: second.pid) { complete = false }
                if secondMinimized { complete = driver.setMinimized(true, of: second.element, pid: second.pid) && complete }
            }
            if firstTouched {
                _ = driver.setMinimized(false, of: first.element, pid: first.pid)
                if !driver.setFrame(firstFrame, of: first.element, pid: first.pid) { complete = false }
                if firstMinimized { complete = driver.setMinimized(true, of: first.element, pid: first.pid) && complete }
            }
            return complete
        }

        if firstWasMinimized {
            guard driver.setMinimized(false, of: first.element, pid: first.pid) else {
                message = "第一个窗口无法从最小化恢复，未改动布局。"
                return
            }
            firstTouched = true
        }
        firstTouched = true
        guard driver.setFrame(targets.left, of: first.element, pid: first.pid) else {
            let rolledBack = rollback(firstFrame: firstFrame, secondFrame: secondFrame, firstMinimized: firstWasMinimized, secondMinimized: secondWasMinimized)
            message = rolledBack ? "第一个窗口拒绝并排调整，已回滚。" : "第一个窗口拒绝调整，回滚未完全成功。"
            return
        }
        if secondWasMinimized {
            guard driver.setMinimized(false, of: second.element, pid: second.pid) else {
                let rolledBack = rollback(firstFrame: firstFrame, secondFrame: secondFrame, firstMinimized: firstWasMinimized, secondMinimized: secondWasMinimized)
                message = rolledBack ? "第二个窗口无法恢复显示，已回滚第一个窗口。" : "第二个窗口无法恢复，回滚未完全成功。"
                return
            }
            secondTouched = true
        }
        secondTouched = true
        guard driver.setFrame(targets.right, of: second.element, pid: second.pid) else {
            let rolledBack = rollback(firstFrame: firstFrame, secondFrame: secondFrame, firstMinimized: firstWasMinimized, secondMinimized: secondWasMinimized)
            message = rolledBack ? "第二个窗口拒绝并排调整，已回滚两个窗口。" : "第二个窗口拒绝调整，回滚未完全成功。"
            return
        }
        if let index = windows.firstIndex(where: { $0.id == first.id }) {
            windows[index].frame = targets.left; windows[index].minimized = false
        }
        if let index = windows.firstIndex(where: { $0.id == second.id }) {
            windows[index].frame = targets.right; windows[index].minimized = false
        }
        message = "已并排：「\(first.appName)」在左，「\(second.appName)」在右。可一键恢复原始位置。"
    }

    func snapSelected(_ action: WindowSnap) {
        message = ""
        guard trusted || preview else {
            message = "需要辅助功能权限才能贴靠窗口。"
            return
        }
        guard selection.count == 1, let window = window(for: selection[0]) else {
            message = "先在窗口左侧点「＋」选中 1 个窗口，再选择贴靠方式。"
            return
        }
        guard let current = driver.frame(of: window.element, pid: window.pid) else {
            message = "这个窗口已关闭或无响应。"
            return
        }
        let screens = driver.visibleFrames()
        guard let screen = WindowLayout.targetVisibleFrame(for: current, in: screens) else {
            message = "没有可用的屏幕可见区域。"
            return
        }
        let target = WindowLayout.snap(action, current: current, visible: screen)
        if window.minimized {
            _ = driver.setMinimized(false, of: window.element, pid: window.pid)
        }
        guard driver.setFrame(target, of: window.element, pid: window.pid) else {
            message = "这个窗口拒绝贴靠调整。"
            return
        }
        if let index = windows.firstIndex(where: { $0.id == window.id }) {
            windows[index].frame = target
            windows[index].minimized = false
        }
        message = "已把「\(window.appName)」贴到\(action.rawValue)。可用「恢复原始位置」还原。"
    }

    func restoreOriginalPositions() {
        guard !restoreEntries.isEmpty else {
            message = "还没有可恢复的原始位置，请先读取窗口。"
            return
        }
        guard trusted || preview else {
            message = "需要辅助功能权限才能恢复窗口位置。"
            return
        }
        let screens = driver.visibleFrames()
        var restored = 0
        var failed = 0
        for entry in restoreEntries {
            guard driver.frame(of: entry.element, pid: entry.pid) != nil else { failed += 1; continue }
            let target = WindowLayout.clamp(entry.originalFrame, into: screens)
            _ = driver.setMinimized(false, of: entry.element, pid: entry.pid)
            let moved = driver.setFrame(target, of: entry.element, pid: entry.pid)
            if entry.originalMinimized { _ = driver.setMinimized(true, of: entry.element, pid: entry.pid) }
            if moved { restored += 1 } else { failed += 1 }
            if let index = windows.firstIndex(where: { $0.restoreKey == entry.restoreKey }) {
                windows[index].frame = target
                windows[index].minimized = entry.originalMinimized
            }
        }
        message = failed == 0 ? "已恢复 \(restored) 个窗口的原始位置。"
            : "已恢复 \(restored) 个窗口；\(failed) 个已关闭或无响应。"
    }

    func window(for id: UUID) -> ManagedWindow? { windows.first { $0.id == id } }

    func selectionPosition(_ id: UUID) -> Int? { selection.firstIndex(of: id) }

    func clearSelection() { selection = [] }

    func setMessage(_ text: String) { message = text }
}

/// Synthetic driver used by isolated previews and rollback tests. It never touches
/// Accessibility, real windows, screen contents or preferences.
final class PreviewWindowDriver: WindowDriver {
    struct Model {
        var element: AXUIElement
        var pid: pid_t
        var appName: String
        var title: String
        var frame: CGRect
        var minimized: Bool
        var rejectNextFrame = false
        var rejectsMinimize = false
    }
    var isTrusted: Bool { true }
    var windows: [Model] = []
    var visible: [CGRect] = [CGRect(x: 0, y: 0, width: 1440, height: 860)]
    var frontPID: pid_t = 101

    init(sample: Bool = true) {
        if sample {
            windows = [
                Model(element: AXUIElementCreateApplication(101), pid: 101, appName: "终端", title: "build — caiyu-mac", frame: CGRect(x: 80, y: 80, width: 900, height: 560), minimized: false),
                Model(element: AXUIElementCreateApplication(102), pid: 102, appName: "Safari", title: "设计规范 · DESIGN.md", frame: CGRect(x: 420, y: 160, width: 980, height: 640), minimized: false),
                Model(element: AXUIElementCreateApplication(103), pid: 103, appName: "备忘录", title: "本周实验记录", frame: CGRect(x: 1100, y: 280, width: 420, height: 330), minimized: false),
                Model(element: AXUIElementCreateApplication(104), pid: 104, appName: "访达", title: "caiyu-mac", frame: CGRect(x: 300, y: 380, width: 720, height: 460), minimized: true),
            ]
        }
    }

    func readWindows() -> [WindowSnapshot] {
        windows.enumerated().map { index, item in
            WindowSnapshot(element: item.element, pid: item.pid, appName: item.appName, title: item.title,
                           frame: item.frame, minimized: item.minimized, frontmostApp: item.pid == frontPID, order: index)
        }
    }

    func frame(of element: AXUIElement, pid: pid_t) -> CGRect? { windows.first { $0.pid == pid }?.frame }
    func minimized(of element: AXUIElement, pid: pid_t) -> Bool? { windows.first { $0.pid == pid }?.minimized }

    func setFrame(_ frame: CGRect, of element: AXUIElement, pid: pid_t) -> Bool {
        guard let index = windows.firstIndex(where: { $0.pid == pid }) else { return false }
        if windows[index].rejectNextFrame {
            windows[index].rejectNextFrame = false
            return false
        }
        windows[index].frame = frame
        return true
    }

    func setMinimized(_ value: Bool, of element: AXUIElement, pid: pid_t) -> Bool {
        guard let index = windows.firstIndex(where: { $0.pid == pid }), !windows[index].rejectsMinimize else { return false }
        windows[index].minimized = value
        return true
    }

    func close(_ element: AXUIElement, pid: pid_t) -> Bool {
        guard let index = windows.firstIndex(where: { $0.pid == pid && CFEqual($0.element, element) })
            ?? windows.firstIndex(where: { $0.pid == pid }) else { return false }
        windows.remove(at: index)
        return true
    }

    func activate(pid: pid_t) { frontPID = pid }
    func raise(_ element: AXUIElement, pid: pid_t) {}
    func visibleFrames() -> [CGRect] { visible }
}

struct WindowLabView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var workspace: WindowWorkspace
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool
    @State private var hoveredID: UUID?

    init(model: Monitor, workspace: WindowWorkspace? = nil) {
        self.model = model
        _workspace = ObservedObject(wrappedValue: workspace ?? (model.pond.isPreview ? WindowWorkspace.previewWorkspace : WindowWorkspace.shared))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerCard
            if !workspace.trusted {
                permissionCard
                quickSwitchCard
            } else {
                actionCard
                if workspace.windows.isEmpty {
                    emptyCard
                } else {
                    searchCard
                    list
                }
                quickSwitchCard
            }
            note
        }
        .onAppear { workspace.beginAutoRefresh() }
        .onDisappear {
            workspace.endAutoRefresh()
            if !workspace.preview { workspace.clearTitles() }
        }
        .onChange(of: model.popoverVisible) { visible in
            if visible {
                workspace.beginAutoRefresh()
            } else {
                workspace.endAutoRefresh()
                if !workspace.preview { workspace.clearTitles() }
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("窗口切换", systemImage: "rectangle.stack").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                if workspace.preview {
                    Text("示例").font(.system(size: 11, weight: .medium)).foregroundColor(model.apricot)
                } else if workspace.restoreCount > 0 {
                    Text("可恢复 \(workspace.restoreCount)").font(.system(size: 11, weight: .medium)).foregroundColor(model.mint)
                }
            }
            Text("点本页即自动读取各窗口的标题、位置与所属应用的 CPU / 内存，每 2 秒刷新；可搜索、切换、并排、临时收起并一键恢复原始位置。离开本页或关闭面板即清空，不读写窗口内容。")
                .font(.system(size: 11.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var quickSwitchCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Label("快速切换", systemImage: "keyboard").font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 4)
                Button {
                    CommandCenterController.shared.show()
                } label: {
                    Label("全景调度台", systemImage: "rectangle.3.group")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .foregroundColor(model.apricot)
                        .background(model.apricot.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(model.pond.isPreview)
                .help("打开全屏全景调度台（⌥Space）")
                Button {
                    WindowSwitcherController.shared.trigger(forward: true)
                } label: {
                    Label("切换面板", systemImage: "rectangle.on.rectangle")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .foregroundColor(model.mint)
                        .background(model.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(model.pond.isPreview)
                .help("打开 AltTab 风格的窗口切换面板")
            }
            ShortcutRecorderRow(model: model, action: .windowSwitcher)
            ShortcutRecorderRow(model: model, action: .commandCenter)
            Text("⌥Tab 呼出切换面板：最近使用排前、可直接输入筛选、↑↓ 选择、回车切换，⌘A 只看当前应用；⌥Space 打开全屏全景调度台，一次看窗口与 CPU / 内存。标题只在面板打开期间留在内存。")
                .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("需要辅助功能权限", systemImage: "lock.shield").font(.system(size: 14, weight: .semibold))
                .foregroundColor(model.pondWarmInk)
            Text("读取或排列其他应用窗口需要 macOS 辅助功能权限。没有权限时，其他页面与键盘记录不受影响；这里不会自动请求权限，也不会读取窗口内容。")
                .font(.system(size: 12)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                } label: { Label("打开系统设置", systemImage: "gearshape").frame(maxWidth: .infinity) }
                .buttonStyle(PondActionStyle(model: model))
                Button {
                    workspace.refreshPermission()
                    if workspace.trusted {
                        workspace.read(auto: true)
                    } else {
                        workspace.setMessage("仍未检测到辅助功能权限；开启后再点「重新检查」。")
                    }
                } label: { Label("重新检查", systemImage: "arrow.clockwise").frame(maxWidth: .infinity) }
                .buttonStyle(PondActionStyle(model: model))
            }
            if !workspace.message.isEmpty { statusText }
        }
        .caiyuCard(model, shadow: false)
    }

    private var actionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    workspace.read()
                    DispatchQueue.main.async { searchFocused = true }
                } label: {
                    Label("刷新窗口", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PondActionStyle(model: model))
                .disabled(workspace.loading)
                .zIndex(1)
                Button {
                    workspace.restoreOriginalPositions()
                } label: {
                    Label("恢复原始位置\(workspace.restoreCount > 0 ? " (\(workspace.restoreCount))" : "")", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PondActionStyle(model: model))
                .disabled(workspace.restoreCount == 0)
            }
            HStack(spacing: 5) {
                Circle().fill(model.mint).frame(width: 6, height: 6)
                Text(workspace.preview ? "示例资源数据 · 不读取真实窗口" : "自动读取已开启 · 每 2 秒刷新 CPU / 内存 · 窗口变化自动更新")
                    .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            if !workspace.message.isEmpty && workspace.windows.isEmpty { statusText }
        }
        .caiyuCard(model, shadow: false)
    }

    private var statusText: some View {
        Text(workspace.message).font(.system(size: 12))
            .foregroundColor(workspace.message.contains("需要") || workspace.message.contains("拒绝") || workspace.message.contains("未") ? model.pondWarmInk : model.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("所有窗口，一处管理").font(.system(size: 13, weight: .semibold))
            Text("点顶部「窗口」后会自动显示各窗口的应用、标题、CPU 与内存；打开应用窗口后会自动出现。支持按应用、标题搜索，例如 app:终端、-Safari、\"设计规范\"、/pdf|md/。")
                .font(.system(size: 12)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            Text(workspace.preview ? "当前为隔离示例，不访问真实窗口。" : "没有辅助功能权限时只显示本说明，不影响其他功能。")
                .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var searchCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundColor(model.muted)
                TextField("搜索窗口  app:终端  -排除  /正则/", text: $workspace.query)
                    .textFieldStyle(.plain).focused($searchFocused)
                    .onSubmit {
                        if let first = workspace.filtered.first { workspace.switchTo(first) }
                    }
                    .accessibilityLabel("搜索窗口")
                if !workspace.query.isEmpty {
                    Button { workspace.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).foregroundColor(model.muted).accessibilityLabel("清空搜索")
                }
            }
            .padding(.horizontal, 9).padding(.vertical, 7)
            .background(model.muted.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(searchFocused ? model.mint.opacity(0.5) : model.hairline, lineWidth: 1))

            HStack(spacing: 6) {
                Text("\(workspace.filtered.count) / \(workspace.windows.count) 个窗口")
                    .font(.system(size: 11, weight: .medium)).foregroundColor(model.muted).monospacedDigit()
                Spacer(minLength: 3)
                CaiyuSegmented(model: model, options: WindowSort.allCases.map { ($0.rawValue, $0) },
                               selection: $workspace.sortMode, compact: true, labelSize: 11)
                    .frame(width: 150)
            }
            if workspace.selection.count == 2 {
                HStack(spacing: 8) {
                    let labels = workspace.selection.compactMap { workspace.window(for: $0) }.map(\.appName).joined(separator: " ↔ ")
                    Text("并排：\(labels)").font(.system(size: 11, weight: .medium)).lineLimit(1).foregroundColor(model.mint)
                    Spacer(minLength: 2)
                    Button("取消") { workspace.clearSelection() }
                        .buttonStyle(.plain).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
                    Button {
                        workspace.tileSelected()
                    } label: { Label("左右并排", systemImage: "rectangle.split.2x1") }
                        .buttonStyle(PondActionStyle(model: model, prominent: true))
                        .accessibilityHint("把第一个窗口放左边，第二个放右边；第二个拒绝时回滚")
                }
            } else if workspace.selection.count == 1, let selected = workspace.window(for: workspace.selection[0]) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Text("贴靠「\(selected.appName)」").font(.system(size: 11, weight: .semibold)).foregroundColor(model.mint).lineLimit(1)
                        Spacer(minLength: 2)
                        Text("或再选一个并排").font(.system(size: 10)).foregroundColor(model.muted)
                    }
                    HStack(spacing: 5) {
                        ForEach(WindowSnap.allCases, id: \.self) { snap in
                            Button {
                                workspace.snapSelected(snap)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: snap.icon).font(.system(size: 10, weight: .semibold))
                                    Text(snap.rawValue).font(.system(size: 10.5, weight: .medium))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .foregroundColor(model.ink.opacity(0.88))
                                .background(model.surface.opacity(0.8), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(model.hairline, lineWidth: 1))
                            }
                            .buttonStyle(CaiyuPressStyle(scale: 0.97))
                            .help("把「\(selected.appName)」\(snap.rawValue)")
                            .accessibilityLabel("把 \(selected.appName) \(snap.rawValue)")
                        }
                    }
                }
            }
            if !workspace.message.isEmpty && !workspace.message.hasPrefix("已自动显示") && !workspace.message.hasPrefix("已刷新") { statusText }
        }
        .caiyuCard(model, shadow: false)
    }

    private var list: some View {
        let items = workspace.filtered
        let duplicates = workspace.duplicateIDs
        return VStack(alignment: .leading, spacing: 6) {
            if items.isEmpty {
                Text("没有匹配的窗口，试试其他关键词。").font(.system(size: 12)).foregroundColor(model.muted)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                    .caiyuCard(model, radius: 12, padding: 4, shadow: false)
            } else {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, window in
                    windowRow(window, index: index, duplicate: duplicates.contains(window.id))
                }
            }
            Text("键盘：搜索框回车切换第一个结果；Tab 到列表后用 ↑↓ 选择，回车切换。").font(.system(size: 10.5))
                .foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .focusable()
        .focused($listFocused)
        .onMoveCommand { direction in
            guard !items.isEmpty else { return }
            switch direction {
            case .up: workspace.cursor = max(0, min(items.count - 1, workspace.cursor - 1))
            case .down: workspace.cursor = min(items.count - 1, workspace.cursor + 1)
            default: break
            }
        }
        .onSubmit {
            guard workspace.cursor >= 0, workspace.cursor < items.count else { return }
            workspace.switchTo(items[workspace.cursor])
        }
        .onChange(of: workspace.query) { _ in workspace.cursor = 0; listFocused = false }
        .onChange(of: workspace.sortMode) { _ in workspace.cursor = 0 }
        .onChange(of: workspace.filtered.count) { count in
            if count == 0 { workspace.cursor = 0 } else { workspace.cursor = min(workspace.cursor, count - 1) }
        }
    }

    private func windowRow(_ window: ManagedWindow, index: Int, duplicate: Bool) -> some View {
        let position = workspace.selectionPosition(window.id)
        let isCursor = workspace.cursor == index && listFocused
        let screen = WindowLayout.screenName(for: window.frame, screens: NSScreen.screens)
        let usage = workspace.usage(for: window)
        return HStack(alignment: .top, spacing: 7) {
            Button {
                workspace.toggleSelection(window)
            } label: {
                Text(position.map { $0 == 0 ? "A" : "B" } ?? "＋")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .frame(width: 25, height: 25)
                    .foregroundColor(position == nil ? model.muted : model.mint)
                    .background(position == nil ? model.muted.opacity(0.08) : model.mint.opacity(0.16), in: RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(position == nil ? model.hairline : model.mint.opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help(position == nil ? "选入并排比较" : "取消选择")
            .accessibilityLabel(position == nil ? "把 \(window.appName) 选入并排比较" : "取消选择 \(window.appName)")

            Button {
                workspace.switchTo(window)
            } label: {
                HStack(alignment: .top, spacing: 7) {
                Image(nsImage: appIcon(window.pid))
                    .resizable().interpolation(.high).frame(width: 22, height: 22).padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(window.appName).font(.system(size: 11, weight: .semibold)).foregroundColor(model.mint).lineLimit(1)
                        if window.frontmostApp {
                            badge("前台", color: model.mint)
                        }
                        if window.minimized {
                            badge("已收起", color: model.apricot)
                        }
                        if duplicate {
                            badge("同名", color: model.sky)
                        }
                        Spacer(minLength: 2)
                    }
                    Text(window.title).font(.system(size: 12.5, weight: .medium)).lineLimit(2)
                        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 4) {
                        Text("\(screen ?? "未知屏幕") · \(Int(window.frame.width))×\(Int(window.frame.height))")
                            .font(.system(size: 9.5).monospacedDigit()).foregroundColor(model.muted).lineLimit(1)
                        Spacer(minLength: 2)
                        resourceChip(icon: "cpu", text: usage?.cpuText ?? "—", tint: model.mint, help: usage == nil ? "尚未采样到所属应用 CPU" : "所属应用实时 CPU（同应用多窗口共用）")
                        resourceChip(icon: "memorychip", text: usage?.memoryText ?? "—", tint: model.sky, help: usage == nil ? "尚未采样到所属应用内存" : "所属应用实时内存（同应用多窗口共用）")
                    }
                }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("切换到 \(window.appName)，\(window.title)，CPU \(usage?.cpuText ?? "未知")，内存 \(usage?.memoryText ?? "未知")")
            .help("切换到 \(window.appName) · \(window.title)\nCPU \(usage?.cpuText ?? "—") · 内存 \(usage?.memoryText ?? "—")（所属应用）")

            Button {
                workspace.hide(window)
            } label: {
                Image(systemName: window.minimized ? "minus.circle.fill" : "minus.circle")
                    .font(.system(size: 12)).foregroundColor(window.minimized ? model.apricot : model.muted)
                    .frame(width: 24, height: 26)
            }
            .buttonStyle(.plain)
            .help(window.minimized ? "已收起；用上方恢复原位置" : "临时收起窗口")
            .accessibilityLabel("临时收起 \(window.appName)")
        }
        .padding(.horizontal, 8).padding(.vertical, 7)
        .background(model.surface.opacity(isCursor || hoveredID == window.id ? 0.96 : 0.78), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(isCursor || position != nil ? model.mint.opacity(0.4) : model.hairline, lineWidth: 1))
        .onHover { inside in hoveredID = inside ? window.id : (hoveredID == window.id ? nil : hoveredID) }
    }

    private func appIcon(_ pid: pid_t) -> NSImage {
        if !workspace.preview, let app = NSRunningApplication(processIdentifier: pid), let icon = app.icon { return icon }
        return NSImage(systemSymbolName: "macwindow", accessibilityDescription: nil) ?? NSImage()
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 9, weight: .semibold))
            .padding(.horizontal, 4).padding(.vertical, 1)
            .foregroundColor(color)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func resourceChip(icon: String, text: String, tint: Color, help: String) -> some View {
        HStack(spacing: 2.5) {
            Image(systemName: icon).font(.system(size: 8, weight: .semibold)).foregroundColor(tint)
            Text(text).font(.system(size: 9.5, weight: .semibold)).foregroundColor(model.ink.opacity(0.86)).monospacedDigit().lineLimit(1)
        }
        .padding(.horizontal, 4).padding(.vertical, 1.5)
        .background(model.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(model.hairline, lineWidth: 0.8))
        .help(help)
        .accessibilityLabel(help + "：" + text)
    }

    private var note: some View {
        Text("切换会前置对应应用；单窗口贴靠与双窗口并排都在目标窗口所在的屏幕内完成，可随时恢复原始位置。窗口标题与 CPU / 内存只在停留本页期间保留，离开即清空；最小化、贴靠与切窗只作用于你点选的窗口，不读写窗口内容。")
            .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
    }
}

enum WindowLabCheck {
    static func run() {
        // Search grammar
        let query = WindowQuery("app:终端 -Safari")
        precondition(query.matches(app: "终端", title: "build") && !query.matches(app: "终端", title: "Safari 文档"))
        precondition(!query.matches(app: "访达", title: "build"))
        precondition(WindowQuery("\"设计规范\"").matches(app: "Safari", title: "设计规范 · DESIGN.md"))
        precondition(WindowQuery("title:12.5").matches(app: "终端", title: "版本 12.5"))
        precondition(WindowQuery("/pdf|md/").matches(app: "预览", title: "README.md"))
        precondition(!WindowQuery("/pdf|md/").matches(app: "备忘录", title: "记录"))
        precondition(WindowQuery("/[/").regularExpressions.isEmpty && WindowQuery("/[/").terms.count == 1)
        precondition(WindowQuery("-").terms.isEmpty && WindowQuery("  ").terms.isEmpty)
        let long = String(repeating: "a", count: 130)
        precondition(WindowQuery("x " + long).terms.first?.text.count == 1)
        let quoted = WindowQuery("app:\"Visual Studio\"")
        precondition(quoted.matches(app: "Visual Studio Code", title: "main.swift"))

        // Layout math and multi-screen restore
        let primary = CGRect(x: 0, y: 0, width: 1440, height: 860)
        let secondary = CGRect(x: 1440, y: -80, width: 1920, height: 1080)
        let tiles = WindowLayout.sideBySide(in: primary)
        precondition(abs(tiles.left.width - tiles.right.width) <= 1 && tiles.left.maxX + 8 == tiles.right.minX)
        precondition(tiles.left.minX == 8 && tiles.right.maxX == primary.maxX - 8 && tiles.left.minY == 8)
        precondition(WindowLayout.targetVisibleFrame(for: CGRect(x: 300, y: 200, width: 500, height: 400), in: [primary, secondary]) == primary)
        precondition(WindowLayout.targetVisibleFrame(for: CGRect(x: 1800, y: 200, width: 500, height: 400), in: [primary, secondary]) == secondary)
        let onSecondary = CGRect(x: 1700, y: 100, width: 800, height: 600)
        precondition(WindowLayout.clamp(onSecondary, into: [primary, secondary]) == onSecondary)
        let afterRemoval = WindowLayout.clamp(onSecondary, into: [primary])
        precondition(primary.contains(afterRemoval) || afterRemoval.maxX <= primary.maxX)
        precondition(afterRemoval.width <= primary.width && afterRemoval.minX >= primary.minX)
        precondition(WindowLayout.axFrame(from: CGRect(x: 10, y: 20, width: 100, height: 50), primaryHeight: 900) == CGRect(x: 10, y: 830, width: 100, height: 50))

        // Transactional tile + rollback on fake windows
        let driver = PreviewWindowDriver()
        let workspace = WindowWorkspace(driver: driver)
        workspace.read()
        precondition(workspace.windows.count == 4 && workspace.restoreCount == 4)
        let first = workspace.windows[0]
        let second = workspace.windows[1]
        let firstOriginal = driver.frame(of: first.element, pid: first.pid)!
        let secondOriginal = driver.frame(of: second.element, pid: second.pid)!
        workspace.toggleSelection(first)
        workspace.toggleSelection(second)
        workspace.tileSelected()
        precondition(driver.frame(of: first.element, pid: first.pid)!.minX < driver.frame(of: second.element, pid: second.pid)!.minX)
        workspace.restoreOriginalPositions()
        precondition(driver.frame(of: first.element, pid: first.pid)! == firstOriginal)
        precondition(driver.frame(of: second.element, pid: second.pid)! == secondOriginal)

        workspace.clearSelection()
        workspace.toggleSelection(first)
        workspace.toggleSelection(second)
        driver.windows[1].rejectNextFrame = true
        workspace.tileSelected()
        precondition(driver.frame(of: first.element, pid: first.pid)! == firstOriginal, "Second-window rejection must roll back the first window")
        precondition(driver.frame(of: second.element, pid: second.pid)! == secondOriginal)
        precondition(workspace.message.contains("已回滚两个窗口"))

        workspace.hide(first)
        precondition(driver.minimized(of: first.element, pid: first.pid) == true)
        workspace.restoreOriginalPositions()
        precondition(driver.minimized(of: first.element, pid: first.pid) == false)

        workspace.clearSelection()
        workspace.toggleSelection(first)
        workspace.snapSelected(.left)
        let leftTarget = WindowLayout.snap(.left, current: firstOriginal, visible: primary)
        precondition(driver.frame(of: first.element, pid: first.pid)! == leftTarget)
        workspace.snapSelected(.right)
        let rightTarget = WindowLayout.snap(.right, current: leftTarget, visible: primary)
        precondition(driver.frame(of: first.element, pid: first.pid)! == rightTarget)
        workspace.snapSelected(.maximize)
        precondition(driver.frame(of: first.element, pid: first.pid)! == primary.insetBy(dx: WindowLayout.gap, dy: WindowLayout.gap))
        workspace.snapSelected(.center)
        let centered = driver.frame(of: first.element, pid: first.pid)!
        precondition(abs(centered.midX - primary.midX) <= 1 && abs(centered.midY - primary.midY) <= 1)
        precondition(centered.width <= primary.width * 0.72 + 1)
        workspace.restoreOriginalPositions()
        precondition(driver.frame(of: first.element, pid: first.pid)! == firstOriginal)

        workspace.clearSelection()
        workspace.toggleSelection(first)
        workspace.toggleSelection(second)
        precondition(workspace.selection.count == 2)
        workspace.toggleSelection(workspace.windows[2])
        precondition(workspace.selection.count == 2, "At most two windows for comparison")
        workspace.clearTitles()
        precondition(workspace.windows.isEmpty && workspace.query.isEmpty && workspace.selection.isEmpty)
        precondition(workspace.restoreCount == 4)
        workspace.restoreOriginalPositions()
        precondition(driver.frame(of: first.element, pid: first.pid)! == firstOriginal)
        workspace.switchTo(second)
        precondition(driver.frontPID == second.pid)

        // 进入页面自动读取 + 资源快照 + 离开清理
        let autoDriver = PreviewWindowDriver()
        let autoWorkspace = WindowWorkspace(driver: autoDriver)
        autoWorkspace.beginAutoRefresh()
        precondition(autoWorkspace.autoActive && autoWorkspace.windows.count == 4, "beginAutoRefresh must load windows without a manual click")
        precondition(autoWorkspace.message.contains("已自动显示"), "auto-read message must explain automatic loading")
        precondition(!autoWorkspace.usageSnapshot.processes.isEmpty, "auto-read must sample process resources")
        autoWorkspace.endAutoRefresh()
        precondition(!autoWorkspace.autoActive && autoWorkspace.usageSnapshot == .empty, "leaving must stop timer and clear resources")
        autoWorkspace.clearTitles()
        let previewWindow = WindowWorkspace.previewWorkspace.windows[0]
        precondition(WindowWorkspace.previewWorkspace.usage(for: previewWindow)?.cpu == 6.2, "window rows must resolve app CPU/memory")
        print("Window lab checks passed: auto-read resources, search grammar, multi-screen geometry, snap/tile/rollback, hide/restore, clear titles")
    }
}
