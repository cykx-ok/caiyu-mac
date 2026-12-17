import AppKit
import Carbon
import Combine
import SwiftUI

// MARK: - 模型

enum OverviewSort: String, CaseIterable {
    case recent = "最近"
    case app = "应用"
    case cpu = "CPU"
    case memory = "内存"
}

enum SidebarMetric: String, CaseIterable {
    case cpu = "CPU"
    case memory = "内存"
}

enum SidebarTab: String, CaseIterable {
    case apps = "应用"
    case processes = "进程"
}

enum OverviewLayoutMode: String, CaseIterable {
    case grid = "网格"
    case list = "列表"
}

private enum OverviewPreferenceKey {
    static let spaceOnly = "overview.spaceOnly"
    static let sort = "caiyu.overview.sort"
    static let sidebar = "caiyu.overview.sidebar"
    static let metric = "caiyu.overview.metric"
    static let layout = "caiyu.overview.layout"
}

enum CommandCenterLayout {
    static let horizontalPadding: CGFloat = 32
    static let sidebarWidth: CGFloat = 340
    static let columnSpacing: CGFloat = 16

    static func columns(forGridWidth width: CGFloat) -> Int {
        if width >= 980 { return 4 }
        if width >= 700 { return 3 }
        if width >= 460 { return 2 }
        return 1
    }
}

final class CommandCenterModel: ObservableObject {
    @Published private(set) var windows: [WindowSnapshot] = []
    @Published private(set) var snapshot: ProcessSnapshot = .empty
    @Published private(set) var trusted = true
    @Published private(set) var actionMessage = ""
    @Published var query = "" { didSet { cursor = 0 } }
    @Published var cursor = 0
    @Published var columns = 4
    @Published var sort: OverviewSort = .recent {
        didSet { defaults?.set(sort.rawValue, forKey: OverviewPreferenceKey.sort) }
    }
    @Published var sidebar: SidebarTab = .apps {
        didSet { defaults?.set(sidebar.rawValue, forKey: OverviewPreferenceKey.sidebar) }
    }
    @Published var metric: SidebarMetric = .cpu {
        didSet { defaults?.set(metric.rawValue, forKey: OverviewPreferenceKey.metric) }
    }
    @Published var layoutMode: OverviewLayoutMode = .grid {
        didSet { defaults?.set(layoutMode.rawValue, forKey: OverviewPreferenceKey.layout) }
    }
    @Published var filterApp: String?
    @Published var frontAppOnly = false
    @Published var currentSpaceOnly = false {
        didSet { defaults?.set(currentSpaceOnly, forKey: OverviewPreferenceKey.spaceOnly); cursor = 0 }
    }
    @Published private(set) var frontAppName: String?
    @Published private(set) var workspaces: [SavedWindowLayout] = []
    @Published private(set) var thumbRevision = 0

    let preview: Bool
    private let driver: WindowDriver
    private let sampler: ProcessSampler
    private let previewWindows: [WindowSnapshot]?
    private let fixedSnapshot: ProcessSnapshot?
    private let defaults: UserDefaults?

    init(driver: WindowDriver = AXWindowDriver(),
         sampler: ProcessSampler = ProcessSampler(),
         preview: Bool = false,
         previewWindows: [WindowSnapshot]? = nil,
         fixedSnapshot: ProcessSnapshot? = nil,
         defaults: UserDefaults? = nil) {
        self.driver = driver
        self.sampler = sampler
        self.preview = preview
        self.previewWindows = previewWindows
        self.fixedSnapshot = fixedSnapshot
        self.defaults = defaults
        trusted = preview || driver.isTrusted
        if let defaults {
            if let raw = defaults.string(forKey: OverviewPreferenceKey.sort), let value = OverviewSort(rawValue: raw) { sort = value }
            if let raw = defaults.string(forKey: OverviewPreferenceKey.sidebar), let value = SidebarTab(rawValue: raw) { sidebar = value }
            if let raw = defaults.string(forKey: OverviewPreferenceKey.metric), let value = SidebarMetric(rawValue: raw) { metric = value }
            if let raw = defaults.string(forKey: OverviewPreferenceKey.layout), let value = OverviewLayoutMode(rawValue: raw) { layoutMode = value }
            currentSpaceOnly = defaults.bool(forKey: OverviewPreferenceKey.spaceOnly)
            if let data = defaults.data(forKey: "caiyu.workspace.list"),
               let decoded = try? JSONDecoder().decode([SavedWindowLayout].self, from: data) {
                workspaces = decoded
            }
        }
    }

    static func previewModel() -> CommandCenterModel {
        let model = CommandCenterModel(driver: PreviewWindowDriver(), sampler: ProcessSampler(),
                                       preview: true, previewWindows: ProcessPreview.windows,
                                       fixedSnapshot: ProcessPreview.snapshot)
        model.refresh()
        return model
    }

    // MARK: 读取

    func refresh() {
        trusted = preview || driver.isTrusted
        if trusted {
            windows = preview ? (previewWindows ?? []) : driver.readWindows()
            if let front = windows.first(where: { $0.frontmostApp })?.appName { frontAppName = front }
        } else {
            windows = []
        }
        refreshProcesses()
        clampCursor()
        thumbRevision &+= 1
    }

    /// 定时刷新只更新资源与窗口列表，不重置搜索、排序或当前选择。
    func refreshProcesses() {
        if let fixedSnapshot {
            snapshot = fixedSnapshot
        } else if preview {
            snapshot = ProcessPreview.snapshot
        } else {
            snapshot = sampler.sample()
        }
    }

    func refreshWindows() {
        trusted = preview || driver.isTrusted
        if trusted {
            windows = preview ? (previewWindows ?? []) : driver.readWindows()
            if let front = windows.first(where: { $0.frontmostApp })?.appName { frontAppName = front }
        } else {
            windows = []
        }
        clampCursor()
        thumbRevision &+= 1
    }

    func clear() {
        windows = []
        snapshot = .empty
        query = ""
        cursor = 0
        filterApp = nil
        frontAppOnly = false
        frontAppName = nil
        actionMessage = ""
        if fixedSnapshot == nil { sampler.reset() }
    }

    private func clampCursor() {
        let count = filteredWindows.count
        cursor = count == 0 ? 0 : min(max(0, cursor), count - 1)
    }

    // MARK: 过滤与排序

    var filteredWindows: [WindowSnapshot] {
        let parser = WindowQuery(query)
        var list = windows.filter { parser.matches(app: $0.appName, title: $0.title) }
        if let filterApp {
            list = list.filter { $0.appName.localizedCaseInsensitiveCompare(filterApp) == .orderedSame }
        }
        if frontAppOnly, let frontAppName {
            list = list.filter { $0.appName.localizedCaseInsensitiveCompare(frontAppName) == .orderedSame }
        }
        if currentSpaceOnly, !preview {
            list = list.filter { WindowSpaceProbe.isOnscreen($0) }
        }
        switch sort {
        case .recent:
            return list.sorted { $0.order < $1.order }
        case .app:
            return list.sorted { a, b in
                let compared = a.appName.localizedCaseInsensitiveCompare(b.appName)
                if compared != .orderedSame { return compared == .orderedAscending }
                return a.order < b.order
            }
        case .cpu:
            return list.sorted { a, b in
                let ca = snapshot.app(forWindow: a)?.cpu ?? 0
                let cb = snapshot.app(forWindow: b)?.cpu ?? 0
                if abs(ca - cb) > 0.05 { return ca > cb }
                return a.order < b.order
            }
        case .memory:
            return list.sorted { a, b in
                let ma = snapshot.app(forWindow: a)?.memoryBytes ?? 0
                let mb = snapshot.app(forWindow: b)?.memoryBytes ?? 0
                if ma != mb { return ma > mb }
                return a.order < b.order
            }
        }
    }

    var filteredApps: [AppUsage] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let parser = WindowQuery(trimmed)
        let list = snapshot.apps.filter { trimmed.isEmpty || parser.matches(app: $0.name, title: $0.name) }
        return sortedApps(list)
    }

    var filteredProcesses: [ProcessUsage] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let parser = WindowQuery(trimmed)
        let list = snapshot.processes.filter { item in
            trimmed.isEmpty || parser.matches(app: item.appName ?? item.name, title: item.name)
        }
        return sortedProcesses(list)
    }

    private func sortedApps(_ list: [AppUsage]) -> [AppUsage] {
        list.sorted { a, b in
            switch metric {
            case .cpu:
                if abs(a.cpu - b.cpu) > 0.05 { return a.cpu > b.cpu }
                if a.memoryBytes != b.memoryBytes { return a.memoryBytes > b.memoryBytes }
            case .memory:
                if a.memoryBytes != b.memoryBytes { return a.memoryBytes > b.memoryBytes }
                if abs(a.cpu - b.cpu) > 0.05 { return a.cpu > b.cpu }
            }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    private func sortedProcesses(_ list: [ProcessUsage]) -> [ProcessUsage] {
        list.sorted { a, b in
            switch metric {
            case .cpu:
                if abs(a.cpu - b.cpu) > 0.05 { return a.cpu > b.cpu }
                if a.memoryBytes != b.memoryBytes { return a.memoryBytes > b.memoryBytes }
            case .memory:
                if a.memoryBytes != b.memoryBytes { return a.memoryBytes > b.memoryBytes }
                if abs(a.cpu - b.cpu) > 0.05 { return a.cpu > b.cpu }
            }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    var maxAppMetric: Double {
        let values = filteredApps.prefix(12).map { metric == .cpu ? $0.cpu : Double($0.memoryBytes) }
        return max(1, values.max() ?? 1)
    }

    func fraction(for app: AppUsage) -> Double {
        let value = metric == .cpu ? app.cpu : Double(app.memoryBytes)
        return min(1, max(0.035, value / maxAppMetric))
    }

    func toggleFilterApp(_ name: String) {
        if filterApp?.localizedCaseInsensitiveCompare(name) == .orderedSame {
            filterApp = nil
        } else {
            filterApp = name
        }
        cursor = 0
    }

    func toggleFrontAppOnly() {
        guard let frontAppName else {
            actionMessage = "当前没有可筛选的前台应用窗口。"
            return
        }
        frontAppOnly.toggle()
        cursor = 0
        actionMessage = frontAppOnly ? "只看当前应用「\(frontAppName)」的窗口；按 ⌘A 取消。" : ""
    }

    // MARK: 选择与动作

    func toggleCurrentSpaceOnly() {
        currentSpaceOnly.toggle()
        clampCursor()
        actionMessage = currentSpaceOnly ? "只显示当前桌面与全屏空间的可见窗口（Space 切回）。" : "已显示所有桌面空间的窗口。"
    }

    @discardableResult
    func activateIndex(_ index: Int) -> Bool {
        let items = filteredWindows
        guard index >= 0, index < items.count else { return false }
        cursor = index
        return activate(items[index])
    }

    // MARK: 窗口布局工作区

    private func persistWorkspaces() {
        if let data = try? JSONEncoder().encode(workspaces) {
            defaults?.set(data, forKey: "caiyu.workspace.list")
        }
    }

    func saveWorkspace() {
        let items = windows.filter { !$0.minimized }
        guard !items.isEmpty else { actionMessage = "没有可保存的窗口布局。"; return }
        let workspace = SavedWindowLayout(name: "布局 \(workspaces.count + 1)", windows: items.map {
            SavedWindowEntry(app: $0.appName, x: $0.frame.origin.x, y: $0.frame.origin.y,
                            width: $0.frame.width, height: $0.frame.height, minimized: $0.minimized)
        })
        workspaces.append(workspace)
        persistWorkspaces()
        actionMessage = "已保存「\(workspace.name)」：\(items.count) 个窗口、应用与位置尺寸。"
    }

    func applyWorkspace(_ workspace: SavedWindowLayout) {
        guard trusted || preview else { actionMessage = "需要辅助功能权限才能恢复布局。"; return }
        var used = Set<Int>()
        var applied = 0
        for target in workspace.windows {
            guard let index = windows.indices.first(where: { i in
                !used.contains(i) && windows[i].appName.localizedCaseInsensitiveCompare(target.app) == .orderedSame
            }) else { continue }
            used.insert(index)
            let old = windows[index]
            if preview {
                applied += 1
                continue
            }
            if old.minimized {
                _ = driver.setMinimized(false, of: old.element, pid: old.pid)
            }
            guard driver.setFrame(target.frame, of: old.element, pid: old.pid) else { continue }
            applied += 1
            var updated = WindowSnapshot(element: old.element, pid: old.pid, appName: old.appName, title: old.title,
                                         frame: target.frame, minimized: target.minimized, frontmostApp: old.frontmostApp, order: old.order)
            if target.minimized, driver.setMinimized(true, of: old.element, pid: old.pid) { updated = WindowSnapshot(element: old.element, pid: old.pid, appName: old.appName, title: old.title, frame: target.frame, minimized: true, frontmostApp: old.frontmostApp, order: old.order) }
            windows[index] = updated
        }
        actionMessage = applied == workspace.windows.count
            ? "已恢复「\(workspace.name)」的 \(applied) 个窗口。"
            : "已恢复「\(workspace.name)」\(applied) / \(workspace.windows.count) 个窗口；其余应用已关闭或不接受调整。"
        if !preview { refreshWindows() }
    }

    func deleteWorkspace(_ id: UUID) {
        workspaces.removeAll { $0.id == id }
        persistWorkspaces()
        actionMessage = "已删除该窗口布局。"
    }

    func move(_ dx: Int, _ dy: Int) {
        let count = filteredWindows.count
        guard count > 0 else { cursor = 0; return }
        let width = max(1, columns)
        if dx != 0 {
            cursor = ((cursor + dx) % count + count) % count
        }
        if dy != 0 {
            let target = cursor + dy * width
            cursor = min(max(0, target), count - 1)
        }
    }

    @discardableResult
    func activateCursor() -> Bool {
        let items = filteredWindows
        guard cursor >= 0, cursor < items.count else { return false }
        return activate(items[cursor])
    }

    @discardableResult
    func activate(_ window: WindowSnapshot) -> Bool {
        guard trusted || preview else {
            actionMessage = "需要辅助功能权限才能跳转窗口。"
            return false
        }
        if window.minimized {
            _ = driver.setMinimized(false, of: window.element, pid: window.pid)
        }
        driver.activate(pid: window.pid)
        driver.raise(window.element, pid: window.pid)
        return true
    }

    func toggleMinimizeCursor() {
        let items = filteredWindows
        guard cursor >= 0, cursor < items.count else { return }
        toggleMinimize(items[cursor])
    }

    func toggleMinimize(_ window: WindowSnapshot) {
        guard trusted || preview else {
            actionMessage = "需要辅助功能权限才能收起窗口。"
            return
        }
        guard let index = windows.firstIndex(where: { $0.pid == window.pid && $0.order == window.order }) else { return }
        let old = windows[index]
        let target = !old.minimized
        guard driver.setMinimized(target, of: old.element, pid: old.pid) else {
            actionMessage = target ? "这个窗口不接受最小化。" : "这个窗口无法恢复显示。"
            return
        }
        windows[index] = WindowSnapshot(element: old.element, pid: old.pid, appName: old.appName, title: old.title,
                                        frame: old.frame, minimized: target, frontmostApp: old.frontmostApp, order: old.order)
        if target {
            actionMessage = "已收起「\(old.appName)」；按 M 可恢复。"
        } else {
            driver.activate(pid: old.pid)
            driver.raise(old.element, pid: old.pid)
            actionMessage = "已恢复「\(old.appName)」。"
        }
    }

    func snapCursor(_ action: WindowSnap) {
        let items = filteredWindows
        guard cursor >= 0, cursor < items.count else { return }
        snap(items[cursor], action)
    }

    /// 全景调度台内直接贴靠，与窗口页共用同一套屏幕可见区域与几何规则。
    func snap(_ window: WindowSnapshot, _ action: WindowSnap) {
        guard trusted || preview else {
            actionMessage = "需要辅助功能权限才能贴靠窗口。"
            return
        }
        guard let current = driver.frame(of: window.element, pid: window.pid) else {
            actionMessage = "这个窗口已关闭或无响应。"
            return
        }
        let screens = driver.visibleFrames()
        guard let screen = WindowLayout.targetVisibleFrame(for: current, in: screens) else {
            actionMessage = "没有可用的屏幕可见区域。"
            return
        }
        let target = WindowLayout.snap(action, current: current, visible: screen)
        if window.minimized {
            _ = driver.setMinimized(false, of: window.element, pid: window.pid)
        }
        guard driver.setFrame(target, of: window.element, pid: window.pid) else {
            actionMessage = "这个窗口拒绝贴靠调整。"
            return
        }
        if let index = indexFor(window) {
            let old = windows[index]
            windows[index] = WindowSnapshot(element: old.element, pid: old.pid, appName: old.appName, title: old.title,
                                            frame: target, minimized: false, frontmostApp: old.frontmostApp, order: old.order)
        }
        actionMessage = "已把「\(window.appName)」贴到\(action.rawValue)；⌘R 可刷新窗口位置。"
    }

    @discardableResult
    func closeCursor() -> Bool {
        let items = filteredWindows
        guard cursor >= 0, cursor < items.count else { return false }
        return close(items[cursor])
    }

    /// 只关闭你明确选中或点击的单个窗口；未保存的内容由应用自己弹出保存提示。
    @discardableResult
    func close(_ window: WindowSnapshot) -> Bool {
        guard trusted || preview else {
            actionMessage = "需要辅助功能权限才能关闭窗口。"
            return false
        }
        guard let index = indexFor(window) else { return false }
        let old = windows[index]
        guard driver.close(old.element, pid: old.pid) else {
            actionMessage = "这个窗口不接受关闭操作，未改动其他窗口。"
            return false
        }
        windows.remove(at: index)
        clampCursor()
        actionMessage = "已关闭「\(old.appName)」窗口；未保存的内容由应用自己提示。"
        return true
    }

    private func indexFor(_ window: WindowSnapshot) -> Int? {
        windows.firstIndex { $0.pid == window.pid && $0.order == window.order }
    }
}

// MARK: - 窗口空间与缩略图

struct CGWindowHint {
    let id: CGWindowID
    let pid: pid_t
    let bounds: CGRect
    let name: String
}

enum WindowSpaceProbe {
    static func onscreen() -> [CGWindowHint] {
        guard let raw = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        return raw.compactMap { item in
            guard let pid = item[kCGWindowOwnerPID as String] as? pid_t,
                  let id = item[kCGWindowNumber as String] as? CGWindowID,
                  let layer = item[kCGWindowLayer as String] as? Int, layer == 0,
                  let alpha = item[kCGWindowAlpha as String] as? Double, alpha > 0.05,
                  let dict = item[kCGWindowBounds as String] as? [String: Any],
                  let x = dict["X"] as? CGFloat, let y = dict["Y"] as? CGFloat,
                  let w = dict["Width"] as? CGFloat, let h = dict["Height"] as? CGFloat,
                  w > 40, h > 30 else { return nil }
            return CGWindowHint(id: id, pid: pid, bounds: CGRect(x: x, y: y, width: w, height: h),
                                name: (item[kCGWindowName as String] as? String) ?? "")
        }
    }

    static func matches(_ window: WindowSnapshot, in hints: [CGWindowHint]) -> [CGWindowHint] {
        let pool = hints.filter { $0.pid == window.pid && abs($0.bounds.minX - window.frame.minX) <= 10 && abs($0.bounds.minY - window.frame.minY) <= 10 && abs($0.bounds.width - window.frame.width) <= 12 && abs($0.bounds.height - window.frame.height) <= 12 }
        let titled = pool.filter { !$0.name.isEmpty && (window.title.contains($0.name) || $0.name.contains(window.title.prefix(12))) }
        return titled.isEmpty ? pool : titled
    }

    static func isOnscreen(_ window: WindowSnapshot) -> Bool {
        if window.minimized { return true }
        return !matches(window, in: onscreen()).isEmpty
    }
}

final class WindowThumbnailCache {
    static let shared = WindowThumbnailCache()
    private var cache: [String: NSImage] = [:]
    private var lastHints: [CGWindowHint] = []
    private var lastHintTime = Date.distantPast

    private func key(_ window: WindowSnapshot) -> String {
        "\(window.pid)-\(Int(window.frame.origin.x))-\(Int(window.frame.origin.y))-\(Int(window.frame.width))-\(Int(window.frame.height))-\(window.title.prefix(24))"
    }

    func image(for window: WindowSnapshot) -> NSImage? {
        guard !window.minimized else { return nil }
        let key = key(window)
        if let cached = cache[key] { return cached }
        if Date().timeIntervalSince(lastHintTime) > 1.2 {
            lastHints = WindowSpaceProbe.onscreen()
            lastHintTime = Date()
        }
        guard let hint = WindowSpaceProbe.matches(window, in: lastHints).first else {
            return nil
        }
        guard let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, hint.id, [.boundsIgnoreFraming, .bestResolution]),
              cg.width > 8, cg.height > 8 else {
            return nil
        }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        if cache.count > 60 { cache.removeAll() }
        cache[key] = image
        return image
    }
}

// MARK: - 全屏面板

final class CommandCenterPanel: NSPanel {
    var onKey: ((NSEvent) -> Bool)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func keyDown(with event: NSEvent) {
        if onKey?(event) == true { return }
        super.keyDown(with: event)
    }
}

final class CommandCenterController: NSObject, NSWindowDelegate {
    static let shared = CommandCenterController()
    let model = CommandCenterModel(defaults: .standard)
    weak var monitor: Monitor?
    private(set) var didPreviewOpen = false
    private var panel: CommandCenterPanel?
    private var previousPID: pid_t?
    private var refreshTimer: Timer?
    private var delayedRefresh: DispatchWorkItem?
    private var ticks = 0

    var isVisible: Bool { panel?.isVisible == true }

    func toggle() {
        if let panel, panel.isVisible {
            close(refocus: true)
        } else {
            show()
        }
    }

    /// 菜单自检模式下不创建真实全屏窗口，只记录动作。
    func previewOpen() {
        didPreviewOpen = true
    }

    func show() {
        guard let monitor else { didPreviewOpen = true; return }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let front, front != ownPID {
            previousPID = front
        } else {
            previousPID = AppRecency.shared.snapshot().first { $0 != ownPID && NSRunningApplication(processIdentifier: $0)?.isTerminated == false }
        }
        model.clear()
        model.refresh()
        monitor.overviewVisible = true
        let panel = makePanelIfNeeded(monitor: monitor)
        placeFullScreen(panel)
        panel.onKey = { [weak self] event in self?.handle(event) ?? false }
        model.columns = CommandCenterLayout.columns(forGridWidth: max(0, panel.frame.width - CommandCenterLayout.horizontalPadding * 2
            - CommandCenterLayout.sidebarWidth - CommandCenterLayout.columnSpacing))
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        startTimers()
    }

    func close(refocus: Bool) {
        stopTimers()
        guard let panel else { return }
        panel.orderOut(nil)
        panel.onKey = nil
        monitor?.overviewVisible = false
        model.clear()
        if refocus, let previousPID {
            NSRunningApplication(processIdentifier: previousPID)?.activate(options: [.activateIgnoringOtherApps])
        }
        previousPID = nil
    }

    private func makePanelIfNeeded(monitor: Monitor) -> CommandCenterPanel {
        if let panel { return panel }
        let panel = CommandCenterPanel(contentRect: NSRect(x: 0, y: 0, width: 1440, height: 900),
                                       styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .screenSaver
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.delegate = self
        let root = CommandCenterView(model: model, monitor: monitor,
                                     onClose: { [weak self] in self?.close(refocus: true) },
                                     onActivated: { [weak self] in self?.close(refocus: false) },
                                     onOpenSettings: { [weak self] in self?.openAccessibilitySettings() })
        panel.contentView = NSHostingView(rootView: root)
        self.panel = panel
        return panel
    }

    private func placeFullScreen(_ panel: NSPanel) {
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
            ?? NSScreen.main ?? NSScreen.screens.first
        let frame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        panel.setFrame(frame, display: true)
    }

    private func startTimers() {
        stopTimers()
        ticks = 0
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            guard let self, self.panel?.isVisible == true else { return }
            self.ticks += 1
            self.model.refreshProcesses()
            if self.ticks % 4 == 0 { self.model.refreshWindows() }
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.panel?.isVisible == true else { return }
            self.model.refreshProcesses()
        }
        delayedRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private func stopTimers() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        delayedRefresh?.cancel()
        delayedRefresh = nil
    }

    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .control, .option])
        if flags.contains(.command) {
            switch Int(event.keyCode) {
            case kVK_ANSI_R: model.refresh(); return true
            case kVK_ANSI_W: _ = model.closeCursor(); return true
            case kVK_ANSI_A: model.toggleFrontAppOnly(); return true
            case kVK_ANSI_1: model.layoutMode = .grid; return true
            case kVK_ANSI_2: model.layoutMode = .list; return true
            case kVK_LeftArrow: model.snapCursor(.left); return true
            case kVK_RightArrow: model.snapCursor(.right); return true
            case kVK_UpArrow: model.snapCursor(.maximize); return true
            case kVK_DownArrow: model.snapCursor(.center); return true
            default: break
            }
        }
        switch Int(event.keyCode) {
        case kVK_Escape:
            close(refocus: true)
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            if model.activateCursor() { close(refocus: false) }
            return true
        case kVK_LeftArrow:
            model.move(-1, 0)
            return true
        case kVK_RightArrow:
            model.move(1, 0)
            return true
        case kVK_UpArrow:
            model.move(0, -1)
            return true
        case kVK_DownArrow:
            model.move(0, 1)
            return true
        case kVK_Tab:
            model.sidebar = model.sidebar == .apps ? .processes : .apps
            return true
        case kVK_Space:
            if model.query.isEmpty {
                model.toggleCurrentSpaceOnly()
                return true
            }
            model.query.append(" ")
            return true
        case kVK_Delete:
            if !model.query.isEmpty { model.query.removeLast() }
            return true
        default:
            break
        }
        if event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
           model.query.isEmpty,
           let characters = event.characters, characters.count == 1,
           let digit = Int(characters), (1...9).contains(digit) {
            if model.activateIndex(digit - 1) { close(refocus: false) }
            return true
        }
        if event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
           model.query.isEmpty,
           let characters = event.characters, characters.count == 1, characters == "m" || characters == "M" {
            model.toggleMinimizeCursor()
            return true
        }
        if flags.isEmpty, let characters = event.characters, !characters.isEmpty {
            let printable = characters.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
            if !printable.isEmpty {
                model.query.append(String(String.UnicodeScalarView(printable)))
                return true
            }
        }
        return false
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

// MARK: - 视觉组件

private enum OverviewPalette {
    static let symbols: [(symbol: String, color: Int)] = [
        ("sparkles", 0x5FD6B6), ("bolt.fill", 0xF3B27A), ("leaf.fill", 0x62BDD9),
        ("mountain.2.fill", 0x9B8CFF), ("flame.fill", 0xF08C8C), ("drop.fill", 0x6FA8FF),
    ]

    static func tint(for name: String) -> Color {
        // 相同应用名在窗口卡片与侧栏排行里得到同一主题色。
        let lower = name.lowercased()
        if lower.contains("xcode") { return Color(hex: 0x6FA8FF) }
        if lower.contains("safari") { return Color(hex: 0x62BDD9) }
        if lower.contains("终端") || lower.contains("terminal") { return Color(hex: 0x5FD6B6) }
        if lower.contains("微信") || lower.contains("wechat") { return Color(hex: 0x7AD48A) }
        if lower.contains("备忘录") || lower.contains("note") { return Color(hex: 0xF3B27A) }
        if lower.contains("访达") || lower.contains("finder") { return Color(hex: 0x8AB4FF) }
        if lower.contains("预览") || lower.contains("preview") { return Color(hex: 0xC7A1FF) }
        let total = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let hex = [0x5FD6B6, 0x91B6FF, 0xF3B27A, 0xF0A0A0, 0xB3A4FF, 0x62BDD9][total % 6]
        return Color(hex: hex)
    }

    static func symbol(for name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("xcode") { return "hammer.fill" }
        if lower.contains("safari") { return "safari.fill" }
        if lower.contains("终端") || lower.contains("terminal") { return "terminal.fill" }
        if lower.contains("微信") || lower.contains("wechat") { return "bubble.left.and.bubble.right.fill" }
        if lower.contains("备忘录") || lower.contains("note") { return "note.text" }
        if lower.contains("访达") || lower.contains("finder") { return "face.smiling.fill" }
        if lower.contains("预览") || lower.contains("preview") { return "eye.fill" }
        if lower.contains("邮件") || lower.contains("mail") { return "envelope.fill" }
        if lower.contains("日历") || lower.contains("calendar") { return "calendar" }
        if lower.contains("音乐") || lower.contains("music") { return "music.note" }
        if lower.contains("chrome") { return "globe" }
        return "app.fill"
    }
}

struct AppGlyph: View {
    let name: String
    var pid: pid_t? = nil
    var size: CGFloat = 34
    var useRealIcon = false

    var body: some View {
        Group {
            if useRealIcon, let pid, let app = NSRunningApplication(processIdentifier: pid), let icon = app.icon {
                Image(nsImage: icon).resizable().interpolation(.high).frame(width: size, height: size)
            } else {
                let tint = OverviewPalette.tint(for: name)
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(LinearGradient(colors: [tint, tint.opacity(0.58)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: size, height: size)
                    .overlay(
                        Image(systemName: OverviewPalette.symbol(for: name))
                            .font(.system(size: size * 0.46, weight: .semibold))
                            .foregroundColor(.white.opacity(0.94))
                    )
                    .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 0.8))
            }
        }
        .accessibilityHidden(true)
    }
}

private enum OverviewFormat {
    static func diskFree(_ bytes: Int?) -> String {
        guard let bytes else { return "—" }
        let value = Double(max(0, bytes))
        let gb = value / 1_073_741_824
        if gb >= 100 { return String(format: "%.0fG", gb) }
        if gb >= 1 { return String(format: "%.1fG", gb) }
        return MemoryFormat.compact(UInt64(max(0, bytes)))
    }

    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M 月 d 日 EEEE"
        return formatter.string(from: date)
    }
}

struct CommandCenterView: View {
    @ObservedObject var model: CommandCenterModel
    @ObservedObject var monitor: Monitor
    @State private var hoverIndex: Int?
    @Environment(\.accessibilityReduceMotion) private var reduced
    var fixedDate: Date? = nil
    var onClose: () -> Void = {}
    var onActivated: () -> Void = {}
    var onOpenSettings: () -> Void = {}

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 1000
            let available = proxy.size.width - CommandCenterLayout.horizontalPadding * 2
                - (wide ? CommandCenterLayout.sidebarWidth + CommandCenterLayout.columnSpacing : 0)
            let columns = CommandCenterLayout.columns(forGridWidth: available)
            VStack(alignment: .leading, spacing: 14) {
                header
                resourceRail(wide: wide)
                HStack(alignment: .top, spacing: CommandCenterLayout.columnSpacing) {
                    windowSection(columns: columns)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    if wide {
                        sidebar
                            .frame(width: CommandCenterLayout.sidebarWidth)
                            .frame(maxHeight: .infinity, alignment: .top)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                footer
            }
            .padding(.horizontal, CommandCenterLayout.horizontalPadding)
            .padding(.vertical, 22)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .background(background)
            .environment(\.colorScheme, monitor.light ? .light : .dark)
            .onAppear { model.columns = columns }
            .onChange(of: columns) { value in model.columns = value }
        }
        .foregroundColor(monitor.ink)
        .ignoresSafeArea()
    }

    private var background: some View {
        ZStack {
            CanvasBackdrop(model: monitor)
            LinearGradient(colors: [monitor.mint.opacity(monitor.light ? 0.05 : 0.08), .clear, Color.black.opacity(monitor.light ? 0.02 : 0.24)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .contentShape(Rectangle())
    }

    // MARK: 顶栏

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(monitor.mint.opacity(0.16))
                    Image(systemName: "rectangle.3.group.fill").font(.system(size: 19, weight: .semibold)).foregroundColor(monitor.mint)
                }
                .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text("全景调度台").font(.system(size: 23, weight: .bold, design: .rounded))
                        Text(model.preview ? "示例" : "实时")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(model.preview ? monitor.apricot : monitor.mint)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background((model.preview ? monitor.apricot : monitor.mint).opacity(0.14), in: Capsule())
                    }
                    Text("全景 3.0 · 缩略预览 + 当前桌面过滤 + 键盘流 + 工作区；点击卡片或按 ↩ 跳转，数字键 1–9 直达")
                        .font(.system(size: 11.5)).foregroundColor(monitor.muted)
                }
            }
            Spacer(minLength: 12)
            clockBlock
            Button {
                onClose()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "escape").font(.system(size: 10, weight: .semibold))
                    Text("Esc 返回").font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(monitor.ink.opacity(0.86))
                .padding(.horizontal, 11).padding(.vertical, 7)
                .background(monitor.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.97))
            .accessibilityLabel("关闭全景调度台")
        }
    }

    @ViewBuilder private var clockBlock: some View {
        if let fixedDate {
            clockText(fixedDate)
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                clockText(context.date)
            }
        }
    }

    private func clockText(_ date: Date) -> some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(OverviewFormat.time(date))
                .font(.system(size: 25, weight: .bold, design: .rounded)).monospacedDigit()
            Text(OverviewFormat.day(date))
                .font(.system(size: 10.5)).foregroundColor(monitor.muted)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 资源栏

    private func resourceRail(wide: Bool) -> some View {
        let usage = monitor.usage
        let cpuValue = usage.cpu.map { "\($0)%" } ?? "—"
        let memoryValue = usage.memory.map { "\($0)%" } ?? "—"
        let diskValue = usage.disk.map { "\($0)%" } ?? "—"
        let freeText = usage.diskFreeBytes.map { "可用 \(OverviewFormat.diskFree($0))" } ?? "磁盘占用"
        let down = monitor.pathOffline ? "未连接" : usage.hasRate ? Usage.compactRate(usage.networkDown) : "采样中"
        let up = monitor.pathOffline ? "未连接" : usage.hasRate ? Usage.compactRate(usage.networkUp) : "采样中"
        let batteryText = monitor.power.charge == "—" ? "—" : monitor.power.charge
        let fanText = monitor.fan.reading.map { "\($0.actual) RPM" } ?? (monitor.fan.readings.first.map { "\($0.actual) RPM" } ?? "—")
        let tiles: [(icon: String, label: String, value: String, sub: String, tint: Color, spark: [Double])] = [
            ("cpu", "处理器", cpuValue, "实时占用", monitor.mint, usage.cpuHistory),
            ("memorychip", "内存", memoryValue, "已用 \(memoryValue)", monitor.sky, usage.memoryHistory),
            ("arrow.up.arrow.down", "网络", "↓ \(down)", "↑ \(up)", monitor.mint, usage.downHistory),
            ("internaldrive", "磁盘", diskValue, freeText, monitor.apricot, []),
            ("battery.75", "电池 · 风扇", batteryText, fanText, monitor.apricot, []),
            ("macwindow.on.rectangle", "窗口 · 应用", "\(model.windows.count) 窗", model.snapshot.apps.isEmpty ? "— 款应用" : "\(model.snapshot.apps.count) 款应用", monitor.sky, []),
        ]
        return HStack(spacing: 10) {
            ForEach(Array(tiles.enumerated()), id: \.offset) { _, tile in
                resourceTile(tile)
            }
        }
    }

    private func resourceTile(_ tile: (icon: String, label: String, value: String, sub: String, tint: Color, spark: [Double])) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: tile.icon).font(.system(size: 10.5, weight: .semibold)).foregroundColor(tile.tint)
                Text(tile.label).font(.system(size: 10.5, weight: .medium)).foregroundColor(monitor.muted).lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(tile.value).font(.system(size: 18, weight: .bold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
            if tile.spark.count >= 2 {
                CaiyuSparkline(model: monitor, values: tile.spark, color: tile.tint).frame(height: 18)
            } else {
                Text(tile.sub).font(.system(size: 10)).foregroundColor(monitor.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 11).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(monitor.surface.opacity(monitor.light ? 0.78 : 0.68)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    // MARK: 窗口区

    private func windowSection(columns: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            windowToolbar
            if model.filterApp != nil || model.frontAppOnly || model.currentSpaceOnly {
                activeFilterBar
            }
            if !model.trusted {
                permissionCard
            } else if model.filteredWindows.isEmpty {
                emptyCard
            } else if model.layoutMode == .grid {
                windowGrid(columns: columns)
            } else {
                windowList()
            }
        }
    }

    private var activeFilterBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal.decrease.circle.fill").font(.system(size: 11)).foregroundColor(monitor.mint)
            if let filterApp = model.filterApp {
                Text("只看 \(filterApp)").font(.system(size: 11, weight: .semibold)).foregroundColor(monitor.mint).lineLimit(1)
            }
            if model.filterApp != nil && model.frontAppOnly {
                Text("·").font(.system(size: 11, weight: .semibold)).foregroundColor(monitor.muted)
            }
            if model.frontAppOnly {
                Text("仅当前应用 \(model.frontAppName ?? "")").font(.system(size: 11, weight: .semibold)).foregroundColor(monitor.mint).lineLimit(1)
            }
            if model.currentSpaceOnly {
                Text("仅当前桌面").font(.system(size: 11, weight: .semibold)).foregroundColor(monitor.mint).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button("清除筛选") {
                model.filterApp = nil
                model.frontAppOnly = false
                model.currentSpaceOnly = false
                model.cursor = 0
            }
            .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundColor(monitor.muted)
        }
        .padding(.horizontal, 4)
    }

    private var windowToolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)).foregroundColor(monitor.muted)
                Text(model.query.isEmpty ? "直接输入筛选窗口，支持 app:终端  -排除  /正则/" : model.query)
                    .font(.system(size: 12.5, weight: model.query.isEmpty ? .regular : .semibold))
                    .foregroundColor(model.query.isEmpty ? monitor.muted : monitor.ink)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if !model.query.isEmpty {
                    Text("\(model.filteredWindows.count) / \(model.windows.count)")
                        .font(.system(size: 10.5, weight: .semibold)).foregroundColor(monitor.mint).monospacedDigit()
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(monitor.surface.opacity(monitor.light ? 0.76 : 0.62), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(!model.query.isEmpty ? monitor.mint.opacity(0.45) : monitor.hairline, lineWidth: 1))

            CaiyuSegmented(model: monitor, options: OverviewSort.allCases.map { ($0.rawValue, $0) },
                           selection: $model.sort, compact: true, labelSize: 11.5)
                .frame(width: 244)
            Button {
                model.toggleFrontAppOnly()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "macwindow").font(.system(size: 10.5, weight: .semibold))
                    Text(model.frontAppOnly ? "仅 \((model.frontAppName ?? "当前").prefix(8))" : "当前应用")
                        .font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
                }
                .foregroundColor(model.frontAppOnly ? (monitor.light ? Color.white : Color(hex: 0x0E2C34)) : monitor.muted)
                .frame(width: 82, height: 32)
                .background(model.frontAppOnly ? monitor.mint : monitor.surface.opacity(0.64), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.frontAppOnly ? monitor.mint.opacity(0.6) : monitor.hairline, lineWidth: 1))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.96))
            .help("只看当前前台应用的窗口（⌘A）；再按一次取消")
            .accessibilityLabel("只看当前应用的窗口")
            Button {
                model.toggleCurrentSpaceOnly()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: model.currentSpaceOnly ? "square.stack.3d.down.right.fill" : "square.stack.3d.down.right").font(.system(size: 10.5, weight: .semibold))
                    Text("当前桌面").font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
                }
                .foregroundColor(model.currentSpaceOnly ? (monitor.light ? Color.white : Color(hex: 0x0E2C34)) : monitor.muted)
                .frame(width: 78, height: 32)
                .background(model.currentSpaceOnly ? monitor.mint : monitor.surface.opacity(0.64), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.currentSpaceOnly ? monitor.mint.opacity(0.6) : monitor.hairline, lineWidth: 1))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.96))
            .help("只显示当前桌面与全屏空间的可见窗口（Space）；再按一次显示所有桌面")
            .accessibilityLabel("只显示当前桌面的窗口")
            workspaceMenu
            Button {
                model.layoutMode = model.layoutMode == .grid ? .list : .grid
                hoverIndex = nil
            } label: {
                Image(systemName: model.layoutMode == .grid ? "list.bullet" : "square.grid.2x2")
                    .font(.system(size: 12, weight: .semibold)).foregroundColor(monitor.muted)
                    .frame(width: 32, height: 32)
                    .background(monitor.surface.opacity(0.64), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.95))
            .help("切换网格 / 列表视图（⌘1 网格 · ⌘2 列表）")
            .accessibilityLabel(model.layoutMode == .grid ? "切换到列表视图" : "切换到网格视图")
            Button {
                model.refresh()
            } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .semibold)).foregroundColor(monitor.muted)
                    .frame(width: 32, height: 32)
                    .background(monitor.surface.opacity(0.64), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.95))
            .help("重新读取窗口与资源（⌘R）")
            .accessibilityLabel("刷新窗口与资源")
        }
    }

    private var workspaceMenu: some View {
        Menu {
            Button("保存当前窗口布局") { model.saveWorkspace() }
            if model.workspaces.isEmpty {
                Text("还没有保存的布局")
            } else {
                Divider()
                ForEach(model.workspaces) { workspace in
                    Button("\(workspace.name) · \(workspace.windows.count) 个窗口") { model.applyWorkspace(workspace) }
                }
                Divider()
                Menu("删除布局") {
                    ForEach(model.workspaces) { workspace in
                        Button(workspace.name, role: .destructive) { model.deleteWorkspace(workspace.id) }
                    }
                }
            }
        } label: {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 12, weight: .semibold)).foregroundColor(model.workspaces.isEmpty ? monitor.muted : monitor.mint)
                .frame(width: 32, height: 32)
                .background(monitor.surface.opacity(0.64), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.workspaces.isEmpty ? monitor.hairline : monitor.mint.opacity(0.4), lineWidth: 1))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("窗口布局工作区：保存或恢复当前各应用窗口的位置与尺寸")
        .accessibilityLabel("窗口布局工作区")
    }

    private func windowGrid(columns: Int) -> some View {
        let items = model.filteredWindows
        let grid = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: max(1, columns))
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: grid, spacing: 12) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, window in
                        windowCard(window, index: index).id(index)
                    }
                }
                .padding(.bottom, 6)
            }
            .scrollIndicators(.visible)
            .onChange(of: model.cursor) { value in
                withAnimation(reduced ? nil : .easeOut(duration: 0.16)) { proxy.scrollTo(value, anchor: .center) }
            }
        }
    }

    private func windowList() -> some View {
        let items = model.filteredWindows
        let grouped = model.sort == .app
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, window in
                        if grouped && (index == 0 || items[index - 1].appName != window.appName) {
                            appGroupHeader(window.appName, pid: window.pid,
                                           count: items.filter { $0.appName == window.appName }.count)
                        }
                        windowListRow(window, index: index).id(index)
                    }
                }
                .padding(.bottom, 6)
            }
            .scrollIndicators(.visible)
            .onChange(of: model.cursor) { value in
                withAnimation(reduced ? nil : .easeOut(duration: 0.16)) { proxy.scrollTo(value, anchor: .center) }
            }
        }
    }

    private func appGroupHeader(_ appName: String, pid: pid_t, count: Int) -> some View {
        let usage = model.snapshot.app(named: appName)
        let tint = OverviewPalette.tint(for: appName)
        return HStack(spacing: 6) {
            AppGlyph(name: appName, pid: pid, size: 20, useRealIcon: !model.preview)
            Text(appName).font(.system(size: 11.5, weight: .bold)).foregroundColor(tint).lineLimit(1)
            metricPill(icon: "cpu", text: usage?.cpuText ?? "—", tint: monitor.mint)
            metricPill(icon: "memorychip", text: usage?.memoryText ?? "—", tint: monitor.sky)
            Spacer(minLength: 4)
            Text("\(count) 个窗口").font(.system(size: 10, weight: .medium)).foregroundColor(monitor.muted).monospacedDigit()
        }
        .padding(.horizontal, 8)
        .padding(.top, 5)
        .padding(.bottom, 1)
    }

    private func windowListRow(_ window: WindowSnapshot, index: Int) -> some View {
        let selected = model.cursor == index
        let hovered = hoverIndex == index
        let tint = OverviewPalette.tint(for: window.appName)
        let usage = model.snapshot.app(forWindow: window)
        let screen = WindowLayout.screenName(for: window.frame, screens: NSScreen.screens) ?? "屏幕"
        return HStack(spacing: 6) {
            Button {
                model.cursor = index
                if model.activate(window) { onActivated() }
            } label: {
                HStack(spacing: 8) {
                    AppGlyph(name: window.appName, pid: window.pid, size: 26, useRealIcon: !model.preview)
                    WindowThumbView(window: window, monitor: monitor, revision: model.thumbRevision, index: index, compact: true)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(window.appName).font(.system(size: 11.5, weight: .semibold)).foregroundColor(tint).lineLimit(1)
                            if window.frontmostApp { cardTag("前台", color: monitor.mint) }
                            if window.minimized { cardTag("已收起", color: monitor.apricot) }
                            Spacer(minLength: 2)
                        }
                        Text(window.title).font(.system(size: 12, weight: .medium)).foregroundColor(monitor.ink).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    metricPill(icon: "cpu", text: usage?.cpuText ?? "0.0%", tint: monitor.mint)
                    metricPill(icon: "memorychip", text: usage?.memoryText ?? "—", tint: monitor.sky)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(screen).font(.system(size: 9.5)).foregroundColor(monitor.muted).lineLimit(1)
                        Text("\(Int(window.frame.width))×\(Int(window.frame.height))")
                            .font(.system(size: 9)).foregroundColor(monitor.muted).monospacedDigit()
                    }
                    .frame(width: 66, alignment: .trailing)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("跳转到 \(window.appName)，\(window.title)，CPU \(usage?.cpuText ?? "未知")，内存 \(usage?.memoryText ?? "未知")")

            Button {
                model.cursor = index
                model.toggleMinimize(window)
            } label: {
                Image(systemName: window.minimized ? "arrow.up.left.and.arrow.down.right.circle" : "minus.circle")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(window.minimized ? monitor.apricot : monitor.muted)
                    .frame(width: 26, height: 25)
                    .background(monitor.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(window.minimized ? "恢复显示（M）" : "最小化窗口（M）")
            .accessibilityLabel(window.minimized ? "恢复 \(window.appName)" : "最小化 \(window.appName)")

            Button {
                model.cursor = index
                _ = model.close(window)
            } label: {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(monitor.muted)
                    .frame(width: 26, height: 25)
                    .background(monitor.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("关闭窗口（⌘W）；未保存的内容由应用自己提示")
            .accessibilityLabel("关闭 \(window.appName) 窗口")

            Button {
                model.cursor = index
                if model.activate(window) { onActivated() }
            } label: {
                HStack(spacing: 3) {
                    Text("跳转").font(.system(size: 10, weight: .semibold))
                    Image(systemName: "arrow.up.forward").font(.system(size: 9, weight: .bold))
                }
                .foregroundColor(monitor.light ? Color.white : Color(hex: 0x0E2C34))
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.96))
            .help("切换并前置这个窗口")
            .accessibilityLabel("跳转到 \(window.appName)")
        }
        .padding(.horizontal, 9).padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(selected || hovered ? (monitor.light ? 0.17 : 0.20) : 0.10),
                                              monitor.surface.opacity(monitor.light ? 0.86 : 0.72)],
                                     startPoint: .leading, endPoint: .trailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(selected ? monitor.mint.opacity(0.8) : (hovered ? monitor.mint.opacity(0.36) : monitor.hairline),
                    lineWidth: selected ? 1.5 : 1))
        .contextMenu { windowContextMenu(window, index: index) }
        .onHover { inside in
            if inside { hoverIndex = index } else if hoverIndex == index { hoverIndex = nil }
        }
        .help("\(window.appName) · \(window.title)\n\(screen) · \(Int(window.frame.width))×\(Int(window.frame.height))\nCPU \(usage?.cpuText ?? "—") · 内存 \(usage?.memoryText ?? "—")（所属应用）\n右键可贴靠或关闭")
    }

    @ViewBuilder private func windowContextMenu(_ window: WindowSnapshot, index: Int) -> some View {
        Button {
            model.cursor = index
            if model.activate(window) { onActivated() }
        } label: {
            Label("跳转到窗口", systemImage: "arrow.up.forward")
        }
        Button {
            model.cursor = index
            model.toggleMinimize(window)
        } label: {
            Label(window.minimized ? "恢复显示" : "最小化",
                  systemImage: window.minimized ? "arrow.up.left.and.arrow.down.right.circle" : "minus.circle")
        }
        Divider()
        ForEach(WindowSnap.allCases, id: \.self) { snap in
            Button {
                model.cursor = index
                model.snap(window, snap)
            } label: {
                Label("贴靠：\(snap.rawValue)", systemImage: snap.icon)
            }
        }
        Divider()
        Button(role: .destructive) {
            model.cursor = index
            _ = model.close(window)
        } label: {
            Label("关闭窗口", systemImage: "xmark.circle")
        }
    }

    private func windowCard(_ window: WindowSnapshot, index: Int) -> some View {
        let selected = model.cursor == index
        let hovered = hoverIndex == index
        let tint = OverviewPalette.tint(for: window.appName)
        let usage = model.snapshot.app(forWindow: window)
        let screen = WindowLayout.screenName(for: window.frame, screens: NSScreen.screens) ?? "屏幕"
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                model.cursor = index
                if model.activate(window) { onActivated() }
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .top, spacing: 8) {
                        AppGlyph(name: window.appName, pid: window.pid, size: 32, useRealIcon: !model.preview)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(window.appName).font(.system(size: 11.5, weight: .semibold)).foregroundColor(tint).lineLimit(1)
                            Text("\(screen) · \(Int(window.frame.width))×\(Int(window.frame.height))")
                                .font(.system(size: 9.5)).foregroundColor(monitor.muted).monospacedDigit().lineLimit(1)
                        }
                        Spacer(minLength: 2)
                        VStack(alignment: .trailing, spacing: 3) {
                            if window.frontmostApp { cardTag("前台", color: monitor.mint) }
                            if window.minimized { cardTag("已收起", color: monitor.apricot) }
                        }
                    }
                    WindowThumbView(window: window, monitor: monitor, revision: model.thumbRevision, index: index)
                    Text(window.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(monitor.ink)
                        .lineLimit(2).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("跳转到 \(window.appName)，\(window.title)")

            HStack(spacing: 4) {
                metricPill(icon: "cpu", text: usage?.cpuText ?? "0.0%", tint: monitor.mint)
                metricPill(icon: "memorychip", text: usage?.memoryText ?? "—", tint: monitor.sky)
                Spacer(minLength: 2)
                Button {
                    model.cursor = index
                    model.toggleMinimize(window)
                } label: {
                    Image(systemName: window.minimized ? "arrow.up.left.and.arrow.down.right.circle" : "minus.circle")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(window.minimized ? monitor.apricot : monitor.muted)
                        .frame(width: 25, height: 23)
                        .background(monitor.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(window.minimized ? "恢复显示（M）" : "最小化窗口（M）")
                .accessibilityLabel(window.minimized ? "恢复 \(window.appName)" : "最小化 \(window.appName)")

                Button {
                    model.cursor = index
                    _ = model.close(window)
                } label: {
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(monitor.muted)
                        .frame(width: 25, height: 23)
                        .background(monitor.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("关闭窗口（⌘W）；未保存的内容由应用自己提示")
                .accessibilityLabel("关闭 \(window.appName) 窗口")

                Button {
                    model.cursor = index
                    if model.activate(window) { onActivated() }
                } label: {
                    HStack(spacing: 3) {
                        Text("跳转").font(.system(size: 10, weight: .semibold))
                        Image(systemName: "arrow.up.forward").font(.system(size: 9, weight: .bold))
                    }
                    .foregroundColor(monitor.light ? Color.white : Color(hex: 0x0E2C34))
                    .padding(.horizontal, 7).padding(.vertical, 5)
                    .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(CaiyuPressStyle(scale: 0.96))
                .help("切换并前置这个窗口")
                .accessibilityLabel("跳转到 \(window.appName)")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(monitor.light ? 0.14 : 0.17),
                                                  monitor.surface.opacity(monitor.light ? 0.88 : 0.76)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
            .stroke(selected ? monitor.mint.opacity(0.8) : (hovered ? monitor.mint.opacity(0.4) : monitor.hairline),
                    lineWidth: selected ? 1.6 : 1))
        .shadow(color: selected ? monitor.mint.opacity(0.18) : .black.opacity(monitor.light ? 0.04 : 0.16), radius: selected ? 10 : 5, x: 0, y: 3)
        .contextMenu { windowContextMenu(window, index: index) }
        .onHover { inside in
            if inside { hoverIndex = index } else if hoverIndex == index { hoverIndex = nil }
        }
        .help("\(window.appName) · \(window.title)\n\(screen) · \(Int(window.frame.width))×\(Int(window.frame.height))\nCPU \(usage?.cpuText ?? "—") · 内存 \(usage?.memoryText ?? "—")（所属应用）\n右键可贴靠或关闭")
    }

    private func cardTag(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 9, weight: .semibold))
            .padding(.horizontal, 4).padding(.vertical, 1)
            .foregroundColor(color)
            .background(color.opacity(0.15), in: Capsule())
    }

    private func metricPill(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 8.5, weight: .semibold)).foregroundColor(tint)
            Text(text).font(.system(size: 10, weight: .semibold)).foregroundColor(monitor.ink.opacity(0.86)).monospacedDigit()
        }
        .padding(.horizontal, 5).padding(.vertical, 3)
        .background(monitor.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var permissionCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.shield").font(.system(size: 34)).foregroundColor(monitor.apricot)
            Text("授权辅助功能后，可在这里看到并跳转所有窗口").font(.system(size: 16, weight: .semibold))
            Text("没有权限时只显示右侧的进程与资源排行，不读取任何窗口标题；授权后会自动读取窗口与资源，也可以按 ⌘R 刷新。")
                .font(.system(size: 12)).foregroundColor(monitor.muted).multilineTextAlignment(.center)
                .frame(maxWidth: 520)
            Button {
                onOpenSettings()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape").font(.system(size: 12))
                    Text("打开系统设置").font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(monitor.light ? Color.white : Color(hex: 0x0E2C34))
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(monitor.mint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(CaiyuPressStyle(scale: 0.97))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(26)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(monitor.surface.opacity(monitor.light ? 0.72 : 0.58)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
    }

    private var emptyCard: some View {
        VStack(spacing: 9) {
            Image(systemName: "rectangle.on.rectangle.slash").font(.system(size: 30)).foregroundColor(monitor.muted)
            Text(model.windows.isEmpty ? "没有读取到其他应用的窗口"
                 : (model.query.isEmpty && (model.filterApp != nil || model.frontAppOnly) ? "当前筛选条件下没有窗口" : "没有匹配「\(model.query)」的窗口"))
                .font(.system(size: 14, weight: .semibold))
            Text(model.windows.isEmpty ? "打开几个应用窗口后再按 ⌘R 刷新；右侧的进程排行不需要辅助功能权限。"
                 : "试试清空搜索、清除筛选（⌘A 取消只看当前应用），或用 app:终端 / -Safari 缩小范围。")
                .font(.system(size: 11.5)).foregroundColor(monitor.muted).multilineTextAlignment(.center)
            if model.windows.isEmpty == false && (model.filterApp != nil || model.frontAppOnly || !model.query.isEmpty) {
                Button("清除筛选与搜索") {
                    model.query = ""
                    model.filterApp = nil
                    model.frontAppOnly = false
                    model.cursor = 0
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(monitor.light ? Color.white : Color(hex: 0x0E2C34))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(monitor.mint, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(monitor.surface.opacity(monitor.light ? 0.72 : 0.58)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
    }

    // MARK: 侧栏

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "chart.bar.xaxis").font(.system(size: 12, weight: .semibold)).foregroundColor(monitor.mint)
                Text("资源排行").font(.system(size: 13.5, weight: .semibold))
                Spacer(minLength: 4)
                Text("每 2 秒").font(.system(size: 9.5)).foregroundColor(monitor.muted)
                    .help("每 2 秒刷新；WindowServer 等系统进程可能因系统权限限制不可读")
            }
            HStack(spacing: 6) {
                CaiyuSegmented(model: monitor, options: SidebarTab.allCases.map { ($0.rawValue, $0) },
                               selection: $model.sidebar, compact: true, labelSize: 11)
                CaiyuSegmented(model: monitor, options: SidebarMetric.allCases.map { ($0.rawValue, $0) },
                               selection: $model.metric, compact: true, labelSize: 11)
                    .frame(width: 96)
            }
            if model.snapshot.apps.isEmpty {
                VStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在采样进程…").font(.system(size: 11)).foregroundColor(monitor.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.sidebar == .apps {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(model.filteredApps.prefix(11).enumerated()), id: \.element.id) { index, app in
                            appRow(app, rank: index)
                        }
                        if model.filteredApps.isEmpty {
                            Text("没有匹配的应用").font(.system(size: 11)).foregroundColor(monitor.muted).padding(.top, 12)
                        }
                    }
                }
                .scrollIndicators(.visible)
                Text(model.filterApp == nil ? "点击应用可只看它的窗口；再点一次取消。" : "正在只看「\(model.filterApp ?? "")」的窗口，再点一次取消。")
                    .font(.system(size: 10)).foregroundColor(monitor.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(Array(model.filteredProcesses.prefix(14).enumerated()), id: \.element.id) { index, process in
                            processRow(process, rank: index)
                        }
                        if model.filteredProcesses.isEmpty {
                            Text("没有匹配的进程").font(.system(size: 11)).foregroundColor(monitor.muted).padding(.top, 12)
                        }
                    }
                }
                .scrollIndicators(.visible)
                VStack(alignment: .leading, spacing: 4) {
                    Text("CPU 为单核百分比；点击应用进程可筛选它的窗口。")
                        .font(.system(size: 10)).foregroundColor(monitor.muted).fixedSize(horizontal: false, vertical: true)
                    Button {
                        openActivityMonitor()
                    } label: {
                        HStack(spacing: 3) {
                            Text("打开活动监视器查看全部系统进程")
                            Image(systemName: "arrow.up.forward").font(.system(size: 8.5, weight: .bold))
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(monitor.mint)
                    }
                    .buttonStyle(.plain)
                    .help("活动监视器可读取 WindowServer 等全部系统进程")
                }
            }
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(monitor.surface.opacity(monitor.light ? 0.76 : 0.64)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
    }

    private func appRow(_ app: AppUsage, rank: Int) -> some View {
        let selected = model.filterApp?.localizedCaseInsensitiveCompare(app.name) == .orderedSame
        let tint = OverviewPalette.tint(for: app.name)
        let primary = model.metric == .cpu ? app.cpuText : app.memoryText
        let secondary = model.metric == .cpu ? app.memoryText : app.cpuText
        return Button {
            model.toggleFilterApp(app.name)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Text("\(rank + 1)")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundColor(rank < 3 ? monitor.apricot : monitor.muted)
                        .frame(width: 14, alignment: .center)
                    AppGlyph(name: app.name, pid: app.pid, size: 22, useRealIcon: !model.preview)
                    Text(app.name).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 3)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(primary).font(.system(size: 11.5, weight: .semibold)).monospacedDigit()
                        Text(secondary).font(.system(size: 9.5)).foregroundColor(monitor.muted).monospacedDigit()
                    }
                }
                GeometryReader { geometry in
                    Capsule().fill(monitor.hairline).overlay(alignment: .leading) {
                        Capsule().fill(tint).frame(width: max(3, geometry.size.width * model.fraction(for: app)))
                    }
                }
                .frame(height: 3)
            }
            .padding(.horizontal, 7).padding(.vertical, 6)
            .background(selected ? tint.opacity(0.16) : monitor.surface.opacity(0.34), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(selected ? tint.opacity(0.55) : .clear, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(app.name) · \(app.processCount) 个进程\n点击只看它的窗口")
        .accessibilityLabel("\(app.name)，CPU \(app.cpuText)，内存 \(app.memoryText)")
    }

    private func processRow(_ process: ProcessUsage, rank: Int) -> some View {
        let isFiltered = process.appName.map { name in model.filterApp?.localizedCaseInsensitiveCompare(name) == .orderedSame } ?? false
        let primary = model.metric == .cpu ? process.cpuText : process.memoryText
        let secondary = model.metric == .cpu ? process.memoryText : process.cpuText
        let content = HStack(spacing: 6) {
            Text("\(rank + 1)").font(.system(size: 9, weight: .bold, design: .rounded)).monospacedDigit()
                .foregroundColor(rank < 3 ? monitor.apricot : monitor.muted).frame(width: 14)
            if let appName = process.appName {
                AppGlyph(name: appName, size: 18, useRealIcon: false)
            } else {
                Circle().fill(monitor.muted.opacity(0.35)).frame(width: 5, height: 5).frame(width: 18)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(process.appName ?? process.name).font(.system(size: 11, weight: process.isApp ? .semibold : .regular)).lineLimit(1)
                Text("pid \(process.pid)").font(.system(size: 8.5)).foregroundColor(monitor.muted).monospacedDigit()
            }
            Spacer(minLength: 3)
            VStack(alignment: .trailing, spacing: 0) {
                Text(primary).font(.system(size: 11, weight: .semibold)).monospacedDigit()
                Text(secondary).font(.system(size: 9)).foregroundColor(monitor.muted).monospacedDigit()
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 5)
        .background(isFiltered ? monitor.mint.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
        if let appName = process.appName {
            return AnyView(Button { model.toggleFilterApp(appName) } label: { content }.buttonStyle(.plain)
                .help("\(appName) · 点击只看它的窗口")
                .accessibilityLabel("\(appName) 进程 \(process.pid)，CPU \(process.cpuText)，内存 \(process.memoryText)"))
        }
        return AnyView(content.accessibilityElement(children: .combine))
    }

    // MARK: - 底栏

    private func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.open(url)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text("←↑↓→ 选择 · ↩/1–9 跳转 · ⌘W 关闭 · M 收起 · ⌘←→↑↓ 贴靠 · ⌘A 当前应用 · Space 当前桌面 · 右键更多 · Tab 排行 · Esc 关闭")
                .font(.system(size: 10.5)).foregroundColor(monitor.muted).lineLimit(1).minimumScaleFactor(0.72)
            Spacer(minLength: 6)
            if !model.actionMessage.isEmpty {
                Text(model.actionMessage).font(.system(size: 10.5, weight: .medium)).foregroundColor(monitor.pondWarmInk)
                    .lineLimit(1).minimumScaleFactor(0.8)
            } else if model.trusted {
                Text("\(model.filteredWindows.count) / \(model.windows.count) 个窗口 · \(model.snapshot.apps.count) 款应用")
                    .font(.system(size: 10.5, weight: .medium)).foregroundColor(monitor.muted).monospacedDigit()
            } else {
                Text("未授权辅助功能 · 仅显示进程").font(.system(size: 10.5, weight: .medium)).foregroundColor(monitor.pondWarmInk)
            }
        }
    }
}

// MARK: - 自检

private struct WindowThumbView: View {
    let window: WindowSnapshot
    let monitor: Monitor
    let revision: Int
    let index: Int
    var compact = false
    @State private var image: NSImage?

    var body: some View {
        let tint = OverviewPalette.tint(for: window.appName)
        ZStack(alignment: .topLeading) {
            if let image {
                Image(nsImage: image)
                    .resizable().scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous)
                    .stroke(tint.opacity(0.35), lineWidth: 1)
            } else {
                RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(monitor.light ? 0.18 : 0.24), monitor.surface.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                VStack(spacing: 3) {
                    Image(systemName: window.minimized ? "minus.rectangle" : OverviewPalette.symbol(for: window.appName))
                        .font(.system(size: compact ? 13 : 22, weight: .semibold))
                        .foregroundColor(tint.opacity(0.8))
                    if !compact {
                        Text(window.minimized ? "已收起" : "实时预览")
                            .font(.system(size: 8.5, weight: .medium)).foregroundColor(monitor.muted)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous)
                    .stroke(monitor.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            if index < 9 && !compact {
                Text("\(index + 1)")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundColor(monitor.light ? .white : Color(hex: 0x0E2C34))
                    .frame(width: 17, height: 17)
                    .background(monitor.mint, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .padding(5)
            }
        }
        .frame(width: compact ? 64 : nil, height: compact ? 38 : 86)
        .frame(maxWidth: compact ? nil : .infinity)
        .clipShape(RoundedRectangle(cornerRadius: compact ? 6 : 9, style: .continuous))
        .task(id: revision) {
            if window.minimized { image = nil; return }
            image = WindowThumbnailCache.shared.image(for: window)
        }
    }
}

enum CommandCenterCheck {
    static func run() {
        // 排序、过滤、搜索与跳转（使用隔离的假窗口驱动）
        let driver = PreviewWindowDriver()
        let model = CommandCenterModel(driver: driver, sampler: ProcessSampler(), preview: false,
                                       previewWindows: nil, fixedSnapshot: ProcessPreview.snapshot)
        model.refresh()
        precondition(model.trusted && model.windows.count == 4)
        precondition(model.filteredWindows.count == 4)
        precondition(model.filteredWindows.first?.appName == "终端")

        model.query = "app:Safari"
        precondition(model.filteredWindows.count == 1 && model.filteredWindows[0].appName == "Safari")
        model.query = "-访达"
        precondition(model.filteredWindows.count == 3)
        model.query = ""

        model.toggleFilterApp("备忘录")
        precondition(model.filteredWindows.count == 1 && model.filteredWindows[0].appName == "备忘录")
        model.toggleFilterApp("备忘录")
        precondition(model.filteredWindows.count == 4)

        model.sort = .cpu
        let cpus = model.filteredWindows.map { model.snapshot.app(forWindow: $0)?.cpu ?? 0 }
        precondition(zip(cpus, cpus.dropFirst()).allSatisfy { $0 >= $1 })
        model.sort = .memory
        let memories = model.filteredWindows.map { model.snapshot.app(forWindow: $0)?.memoryBytes ?? 0 }
        precondition(zip(memories, memories.dropFirst()).allSatisfy { $0 >= $1 })

        model.sort = .recent
        model.columns = 2
        model.cursor = 0
        model.move(0, 1)
        precondition(model.cursor == 2)
        model.move(0, -1)
        precondition(model.cursor == 0)

        let safari = model.windows.first { $0.appName == "Safari" }!
        precondition(model.activate(safari) && driver.frontPID == safari.pid)
        let terminal = model.windows.first { $0.appName == "终端" }!
        model.toggleMinimize(terminal)
        precondition(driver.minimized(of: terminal.element, pid: terminal.pid) == true)
        precondition(model.windows.first { $0.pid == terminal.pid }?.minimized == true)
        let minimized = model.windows.first { $0.pid == terminal.pid }!
        model.toggleMinimize(minimized)
        precondition(driver.minimized(of: terminal.element, pid: terminal.pid) == false)
        precondition(model.windows.first { $0.pid == terminal.pid }?.minimized == false)

        // 侧栏过滤与指标排序
        model.sidebar = .apps
        model.metric = .cpu
        let appCpus = model.filteredApps.map(\.cpu)
        precondition(zip(appCpus, appCpus.dropFirst()).allSatisfy { $0 >= $1 })
        model.metric = .memory
        let appMem = model.filteredApps.map(\.memoryBytes)
        precondition(zip(appMem, appMem.dropFirst()).allSatisfy { $0 >= $1 })
        model.query = "app:Xcode"
        precondition(model.filteredApps.count == 1 && model.filteredApps[0].name == "Xcode")
        model.query = "swift"
        precondition(model.filteredProcesses.contains { $0.name == "swift-frontend" })
        model.query = ""
        precondition(model.filteredProcesses.count == ProcessPreview.snapshot.processes.count)
        model.sidebar = .processes
        model.metric = .cpu
        let procCpus = model.filteredProcesses.map(\.cpu)
        precondition(zip(procCpus, procCpus.dropFirst()).allSatisfy { $0 >= $1 })

        // 当前应用过滤（⌘A）
        precondition(model.frontAppName == "终端")
        model.toggleFrontAppOnly()
        precondition(model.frontAppOnly && model.filteredWindows.count == 1 && model.filteredWindows[0].appName == "终端")
        model.toggleFrontAppOnly()
        precondition(!model.frontAppOnly && model.filteredWindows.count == 4)

        // 偏好持久化（排序 / 侧栏 / 指标 / 视图）
        let suite = "caiyu.overview.check.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let persisted = CommandCenterModel(driver: PreviewWindowDriver(), sampler: ProcessSampler(),
                                           preview: false, previewWindows: nil,
                                           fixedSnapshot: ProcessPreview.snapshot, defaults: defaults)
        persisted.refresh()
        precondition(persisted.layoutMode == .grid && persisted.sort == .recent && persisted.sidebar == .apps && persisted.metric == .cpu)
        persisted.layoutMode = .list
        persisted.sort = .memory
        persisted.sidebar = .processes
        persisted.metric = .memory
        let reloaded = CommandCenterModel(driver: PreviewWindowDriver(), sampler: ProcessSampler(),
                                          preview: false, previewWindows: nil,
                                          fixedSnapshot: ProcessPreview.snapshot, defaults: defaults)
        precondition(reloaded.layoutMode == .list && reloaded.sort == .memory
                     && reloaded.sidebar == .processes && reloaded.metric == .memory)
        reloaded.frontAppOnly = true
        reloaded.clear()
        precondition(!reloaded.frontAppOnly && reloaded.frontAppName == nil)
        defaults.removePersistentDomain(forName: suite)

        // 全景内贴靠与关闭（独立驱动，不影响上面的排序断言）
        let actionDriver = PreviewWindowDriver()
        let actionModel = CommandCenterModel(driver: actionDriver, sampler: ProcessSampler(),
                                             preview: false, previewWindows: nil,
                                             fixedSnapshot: ProcessPreview.snapshot)
        actionModel.refresh()
        let firstWindow = actionModel.windows[0]
        let originalFrame = actionDriver.frame(of: firstWindow.element, pid: firstWindow.pid)!
        actionModel.snap(firstWindow, .left)
        precondition(actionDriver.frame(of: firstWindow.element, pid: firstWindow.pid) == WindowLayout.snap(.left, current: originalFrame, visible: actionDriver.visible[0]))
        precondition(actionModel.windows[0].frame == WindowLayout.snap(.left, current: originalFrame, visible: actionDriver.visible[0]))
        let snappedWindow = actionModel.windows[0]
        actionModel.snap(snappedWindow, .maximize)
        precondition(actionModel.windows[0].frame == actionDriver.visible[0].insetBy(dx: WindowLayout.gap, dy: WindowLayout.gap))
        actionModel.cursor = 0
        let maximizeWindow = actionModel.windows[0]
        precondition(actionModel.close(maximizeWindow))
        precondition(actionModel.windows.count == 3 && actionDriver.windows.count == 3)
        precondition(actionModel.closeCursor() && actionModel.windows.count == 2, "⌘W must close the selected window only")
        precondition(actionModel.actionMessage.contains("已关闭"))

        model.clear()
        precondition(model.windows.isEmpty && model.query.isEmpty && model.filterApp == nil && !model.frontAppOnly)
        precondition(CommandCenterLayout.columns(forGridWidth: 1020) == 4)
        precondition(CommandCenterLayout.columns(forGridWidth: 820) == 3)
        precondition(CommandCenterLayout.columns(forGridWidth: 420) == 1)
        let preview = CommandCenterModel.previewModel()
        precondition(preview.preview && preview.windows.count == ProcessPreview.windows.count && !preview.snapshot.apps.isEmpty)
        precondition(preview.frontAppName == "Xcode" && preview.layoutMode == .grid)
        print("Command center checks passed: grid/list layout, search/filter/snap/close, persistence, process sidebar and preview isolation")
    }
}