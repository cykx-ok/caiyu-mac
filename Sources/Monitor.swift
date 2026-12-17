import AppKit
import Combine
import Darwin
import Network
import ServiceManagement
import SwiftUI
import UserNotifications

struct Power {
    var health = "—"
    var cycles = "—"
    var charge = "—"
    var state = "正在读取电池…"

    static func read() -> Power {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPPowerDataType", "-json"]
        process.standardOutput = pipe
        do { try process.run() } catch { return Power(state: "读取失败") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: [[String: Any]]],
              let battery = json["SPPowerDataType"]?.first(where: { $0["sppower_battery_charge_info"] != nil }),
              let current = battery["sppower_battery_charge_info"] as? [String: Any] else { return Power(state: "未检测到电池") }
        let health = battery["sppower_battery_health_info"] as? [String: Any]
        let charging = (current["sppower_battery_is_charging"] as? NSString)?.boolValue == true
        let external = (battery["sppower_battery_charger_connected"] as? NSString)?.boolValue == true
        return Power(health: health?["sppower_battery_health_maximum_capacity"] as? String ?? "—",
                     cycles: (health?["sppower_battery_cycle_count"] as? Int).map(String.init) ?? "—",
                     charge: (current["sppower_battery_state_of_charge"] as? Int).map { "\($0)%" } ?? "—",
                     state: charging ? "充电中" : external ? "已接电源" : "使用电池")
    }
}

struct Usage {
    var cpu: Int?
    var memory: Int?
    var disk: Int?
    var diskFreeBytes: Int?
    private(set) var hasRate = false
    var networkDown: Double = 0
    var networkUp: Double = 0
    private(set) var networkDownBytes: UInt64 = 0
    private(set) var networkUpBytes: UInt64 = 0
    var previous: (UInt32, UInt32, UInt32, UInt32)?
    private var previousNetwork: (time: TimeInterval, interfaces: InterfaceTraffic.Snapshot)?
    /// 全景调度台与活动页用的短历史（约 72 秒），不落盘。
    private(set) var cpuHistory: [Double] = []
    private(set) var memoryHistory: [Double] = []
    private(set) var downHistory: [Double] = []
    private(set) var upHistory: [Double] = []

    mutating func recordHistory() {
        if let cpu {
            cpuHistory.append(Double(cpu))
            if cpuHistory.count > 36 { cpuHistory.removeFirst(cpuHistory.count - 36) }
        }
        if let memory {
            memoryHistory.append(Double(memory))
            if memoryHistory.count > 36 { memoryHistory.removeFirst(memoryHistory.count - 36) }
        }
        if hasRate {
            downHistory.append(networkDown)
            upHistory.append(networkUp)
            if downHistory.count > 36 { downHistory.removeFirst(downHistory.count - 36) }
            if upHistory.count > 36 { upHistory.removeFirst(upHistory.count - 36) }
        }
    }

    mutating func setPreviewHistory(cpu: [Double], memory: [Double], down: [Double], up: [Double]) {
        cpuHistory = cpu
        memoryHistory = memory
        downHistory = down
        upHistory = up
    }

    static func percent(_ used: Double, _ total: Double) -> Int? {
        guard total > 0 else { return nil }
        return Int((min(1, max(0, used / total)) * 100).rounded())
    }

    static func rate(_ value: Double) -> String {
        guard value.isFinite, value >= 1 else { return "0 B/s" }
        if value >= 1_073_741_824 { return String(format: "%.1f GB/s", value / 1_073_741_824) }
        if value < 1024 { return String(format: "%.0f B/s", value) }
        if value < 1048576 { return String(format: value < 10240 ? "%.1f KB/s" : "%.0f KB/s", value / 1024) }
        return String(format: "%.1f MB/s", value / 1048576)
    }

    static func compactRate(_ value: Double) -> String {
        guard value.isFinite, value >= 1 else { return "0B/s" }
        if value >= 1_073_741_824 { return String(format: "%.1fG/s", value / 1_073_741_824) }
        if value >= 104_857_600 { return String(format: "%.0fM/s", value / 1_048_576) }
        if value >= 1_048_576 { return String(format: "%.1fM/s", value / 1_048_576) }
        if value >= 1024 { return String(format: "%.0fK/s", value / 1024) }
        return "\(Int(value))B/s"
    }

    mutating func resetNetwork() {
        hasRate = false
        previousNetwork = nil
        networkDown = 0
        networkUp = 0
        networkDownBytes = 0
        networkUpBytes = 0
    }

    mutating func takeNetworkDelta() -> (down: UInt64, up: UInt64) {
        defer { networkDownBytes = 0; networkUpBytes = 0 }
        return (networkDownBytes, networkUpBytes)
    }

    mutating func sampleNetwork(_ interfaces: InterfaceTraffic.Snapshot?, at time: TimeInterval) {
        let last = previousNetwork
        resetNetwork()
        guard let interfaces, time.isFinite else { return }
        previousNetwork = (time, interfaces)
        guard let last else { return }
        let elapsed = time - last.time
        guard elapsed > 0, elapsed <= 10 else { return }
        for (name, current) in interfaces {
            guard let old = last.interfaces[name], old.index == current.index,
                  old.lastChange == current.lastChange else { continue }
            if current.down >= old.down, current.up >= old.up,
               current.down - old.down <= UInt64(DailyActivity.byteLimit),
               current.up - old.up <= UInt64(DailyActivity.byteLimit) { hasRate = true }
            // Crossing 4 GiB is an ordinary increase. A decrease in a 64-bit
            // counter cannot be distinguished from a reset: never add 2^N.
            if current.down >= old.down {
                let delta = current.down - old.down
                if delta <= UInt64(DailyActivity.byteLimit) - networkDownBytes { networkDownBytes += delta }
            }
            if current.up >= old.up {
                let delta = current.up - old.up
                if delta <= UInt64(DailyActivity.byteLimit) - networkUpBytes { networkUpBytes += delta }
            }
        }
        networkDown = Double(networkDownBytes) / elapsed
        networkUp = Double(networkUpBytes) / elapsed
    }

    mutating func sampleResources() {
        cpu = nil
        memory = nil
        disk = nil
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var load = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: load) / 4)
        let result = withUnsafeMutablePointer(to: &load) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        if result == KERN_SUCCESS {
            let ticks = load.cpu_ticks
            if let previous {
                let busy = Double(ticks.0 &- previous.0) + Double(ticks.1 &- previous.1) + Double(ticks.3 &- previous.3)
                cpu = Self.percent(busy, busy + Double(ticks.2 &- previous.2))
            }
            previous = ticks
        }
        var stats = vm_statistics64()
        count = mach_msg_type_number_t(MemoryLayout.size(ofValue: stats) / 4)
        let status = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        if status == KERN_SUCCESS {
            let pages = Double(stats.internal_page_count) - Double(stats.purgeable_count) + Double(stats.wire_count) + Double(stats.compressor_page_count)
            memory = Self.percent(pages * Double(vm_kernel_page_size), Double(ProcessInfo.processInfo.physicalMemory))
        }
        diskFreeBytes = nil
        if let volume = try? URL(fileURLWithPath: "/System/Volumes/Data").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
           let total = volume.volumeTotalCapacity, let free = volume.volumeAvailableCapacity {
            disk = Self.percent(Double(total - free), Double(total))
            diskFreeBytes = free
        }
    }

    mutating func sample() {
        sampleResources()
        sampleNetwork(InterfaceTraffic.snapshot(), at: ProcessInfo.processInfo.systemUptime)
    }
}

final class NetworkAlertDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let prefix = "caiyu.network.offline."

    static func presentation(for identifier: String) -> UNNotificationPresentationOptions {
        identifier.hasPrefix(prefix) ? [.banner, .list] : []
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(Self.presentation(for: notification.request.identifier))
    }
}

/// Top-level product pages. Keep in one place so menu shortcuts, tests and
/// Dashboard/AppTabBar cannot drift apart.
/// 首次启动的默认开关：键不存在时使用 fresh 值，用户显式改过则尊重用户选择。
enum BootDefaults {
    static func flag(_ key: String, in defaults: UserDefaults?, fresh: Bool) -> Bool {
        defaults?.object(forKey: key) as? Bool ?? fresh
    }
}

enum AppPage {
    static let battery = 0
    static let fan = 1
    static let hardware = 2
    static let keyboard = 3
    static let activity = 4
    static let clipboard = 5
    static let widgets = 6
    static let windows = 7
    static let screenshot = 8
    static let wifi = 9
    static let menuBar = 10
    /// 顶部导航最后一格「设置」的虚拟页面编号，不属于 AppPage.all。
    static let settings = 11
    static let all = [battery, fan, hardware, keyboard, activity, clipboard, widgets, windows, screenshot, wifi, menuBar]

    static func forLabTool(_ tool: LabTool) -> Int {
        switch tool {
        case .wifi: return wifi
        case .windows: return windows
        case .screenshot: return screenshot
        }
    }
}

final class Monitor: ObservableObject {
    let pond: Pond
    let fan: FanControl
    let permissions: PermissionCenter
    let preferences: UserDefaults?
    private let activityDefaults: UserDefaults?
    var localDataDefaults: UserDefaults? { activityDefaults }
    @Published var showOnboarding = false
    /// 命令面板 / URL Scheme 请求打开设置页；Dashboard 监听后切到设置。
    @Published var settingsRequestToken = 0
    private var lastActivityData: Data?
    @Published var page = 0 {
        didSet { syncNetworkMonitor(); syncUsageTimer() }
    }
    @Published var hardwareTab: HardwareTab = .kernel
    @Published var brightnessHistory: BrightnessHistory
    @Published private(set) var brightnessIssue: String?
    @Published var pointerHistory: PointerHistory
    @Published var pointerSession = ClickCounters()
    @Published var power = Power()
    @Published var battery = BatteryReading()
    @Published var display = DisplayReading()
    @Published var usage = Usage()
    @Published var activity = LocalActivityLedger()
    @Published private(set) var activityStorageIssue: String?
    private(set) var activityRecoveryArchive: Data?
    var canClearActivityData: Bool {
        activityStorageIssue != nil || !activity.days.isEmpty || !networkHistory.isEmpty || !workApps.isEmpty
    }
    var recordsActivity: Bool { trackingActivity && activityStorageIssue == nil }
    var recordsNetwork: Bool { trackingNetwork && activityStorageIssue == nil }
    @Published var insightTab: InsightTab = .today
    @Published private(set) var workApps = Set<String>()

    func toggleWorkApp(_ id: String) {
        guard recordsActivity else { return }
        if workApps.contains(id) {
            workApps.remove(id)
        } else {
            guard activity.days.values.contains(where: { $0.apps[id] != nil }) else { return }
            workApps.insert(id)
        }
        activityDefaults?.set(workApps.sorted(), forKey: "activityWorkApps")
    }

    func clearWorkApps() {
        workApps.removeAll()
        activityDefaults?.removeObject(forKey: "activityWorkApps")
    }
    var pathOffline: Bool { pathSampler.available == false }
    var rateAvailable: Bool { !pathOffline && usage.hasRate }
    func speedText(_ value: Double) -> String {
        if pathOffline { return "未连接" }
        return rateAvailable ? Usage.rate(value) : "采样中"
    }
    /// 菜单栏里竖排两行、去掉 /s 后缀：很小的区域同时放下行与上行速率。
    var networkMenuTitle: String {
        if pathOffline { return "未连接" }
        guard rateAvailable else { return "采样中" }
        return "↓\(menuRate(usage.networkDown))\n↑\(menuRate(usage.networkUp))"
    }
    private func menuRate(_ value: Double) -> String {
        Usage.compactRate(value).replacingOccurrences(of: "/s", with: "")
    }
    var networkTitleLines: [String] { networkMenuTitle.split(separator: "\n").map(String.init) }
    var activityDate: Date { pond.isPreview ? PondWorkstationPreview.referenceDate : Date() }
    @Published var networkHistory: [NetworkSample] = []
    @Published var networkConnection = NetworkConnection()
    @Published var history: [String] = []
    @Published var pinned: [String] = []
    @Published var message = ""
    @Published var applying = false
    @Published var light: Bool { didSet { preferences?.set(light, forKey: "day") } }
    @Published var widgets: WidgetSettings {
        didSet {
            guard widgets != oldValue else { return }
            if let preferences { WidgetStore.save(widgets, to: preferences) }
            syncWidgets?()
            syncUsageTimer()
            syncNetworkMonitor()
        }
    }
    @Published var floating: Bool { didSet { preferences?.set(floating, forKey: "float"); syncWidgets?() } }
    private var resourceWidgetOn: Bool { widgets.enabled.contains(.resources) }
    private var networkWidgetOn: Bool { preferences != nil && widgets.enabled.contains(.network) }

    func isWidgetOn(_ kind: WidgetKind) -> Bool { widgets.enabled.contains(kind) }

    func setWidget(_ kind: WidgetKind, _ on: Bool) {
        var updated = widgets
        if on { updated.enabled.insert(kind) } else { updated.enabled.remove(kind) }
        widgets = updated
    }

    func binding(for kind: WidgetKind) -> Binding<Bool> {
        Binding(get: { [weak self] in self?.widgets.enabled.contains(kind) ?? false },
                set: { [weak self] in self?.setWidget(kind, $0) })
    }

    func applyTemplate(_ template: WidgetTemplate) {
        var updated = widgets
        updated.add(template.kinds)
        widgets = updated
    }
    /// 0 = Mac 键盘，1 = Windows 键盘；只影响热力图的底行和修饰键名称。
    @Published var keyboardLayout: Int { didSet { if preferences != nil { Pond.windowsKeyboard = keyboardLayout == 1 } } }
    @Published var pondTab = 0
    @Published var pondRange = PondLog.Range.today.rawValue
    /// 弹窗关闭时停止实时刷新；键盘记录页的统计仍由 Pond 在后台累计。
    @Published var popoverVisible = false { didSet { syncNetworkMonitor(); syncUsageTimer() } }
    @Published var launchAtLogin: Bool
    @Published var settingsMessage = ""
    let openPond = PassthroughSubject<Void, Never>()
    let openInsights = PassthroughSubject<Void, Never>()
    let openClipboard = PassthroughSubject<Void, Never>()
    let openLab = PassthroughSubject<Void, Never>()
    @Published var labTool: LabTool = .wifi
    var revealTodayHeatmap: (() -> Void)?

    func navigateToPond(todayHeatmap: Bool) {
        showOnboarding = false
        pond.refreshPermissionState()
        page = AppPage.keyboard
        if todayHeatmap {
            pondTab = 1
            pondRange = PondLog.Range.today.rawValue
        } else { pondTab = 0 }
        openPond.send(())
    }

    func navigateToHardware(_ tab: HardwareTab = .kernel) {
        showOnboarding = false
        hardwareTab = tab
        page = AppPage.hardware
    }

    func navigateToInsights(_ tab: InsightTab = .today) {
        showOnboarding = false
        insightTab = tab
        page = AppPage.activity
        openInsights.send(())
    }

    func navigateToLab(_ tool: LabTool = .wifi) {
        showOnboarding = false
        labTool = tool
        page = AppPage.forLabTool(tool)
        openLab.send(())
    }

    func navigateToFan() {
        showOnboarding = false
        page = AppPage.fan
    }

    func navigateToMenuBarOrganizer() {
        showOnboarding = false
        page = AppPage.menuBar
    }

    func setMenuBarOrganizer(_ enabled: Bool) {
        guard menuBarOrganizerEnabled != enabled else { return }
        menuBarOrganizerEnabled = enabled
    }

    func setMenuBarOrganizerCollapsed(_ collapsed: Bool) {
        guard menuBarOrganizerCollapsed != collapsed else { return }
        menuBarOrganizerCollapsed = collapsed
    }

    func toggleMenuBarOrganizerCollapsedAction() {
        guard menuBarOrganizerEnabled else { return }
        toggleMenuBarOrganizerCollapsed?()
    }

    func setMenuBarOrganizerHiddenApp(_ id: String, hidden: Bool) {
        if hidden {
            guard !menuBarOrganizerHiddenApps.contains(id) else { return }
            menuBarOrganizerHiddenApps.insert(id)
        } else {
            guard menuBarOrganizerHiddenApps.contains(id) else { return }
            menuBarOrganizerHiddenApps.remove(id)
        }
    }

    func clearMenuBarOrganizerHiddenApps() {
        guard !menuBarOrganizerHiddenApps.isEmpty else { return }
        menuBarOrganizerHiddenApps.removeAll()
    }

    func scanMenuBarOrganizerNow() {
        guard menuBarOrganizerEnabled else { return }
        scanMenuBarOrganizer?()
    }

    func beginOnboarding() {
        permissions.refresh()
        permissions.step = 0
        showOnboarding = true
    }

    func finishOnboarding() {
        showOnboarding = false
        permissions.stopMonitoring()
        pond.refreshPermissionState()
        refreshAlertAuthorization()
        if preferences != nil, !UserDefaults.standard.bool(forKey: PermissionCenter.firstRunKey) {
            UserDefaults.standard.set(true, forKey: PermissionCenter.firstRunKey)
        }
    }

    @Published var recording: Bool {
        didSet {
            preferences?.set(recording, forKey: "record")
            syncClipboardTimer()
        }
    }
    @Published var trackingActivity = false {
        didSet {
            guard trackingActivity != oldValue else { return }
            activityDefaults?.set(trackingActivity, forKey: "activityTracking")
            syncActivityTracking()
        }
    }
    @Published var trackingNetwork = false {
        didSet {
            guard trackingNetwork != oldValue else { return }
            activityDefaults?.set(trackingNetwork, forKey: "networkTracking")
            resetNetworkSampling()
            syncNetworkMonitor()
            syncUsageTimer()
        }
    }
    @Published var networkAlerts = false {
        didSet {
            guard networkAlerts != oldValue else { return }
            alertSession = UUID()
            alertsAuthorized = false
            preferences?.set(networkAlerts, forKey: "networkAlerts")
            syncNetworkMonitor()
            networkAlertMessage = ""
            if servicesActive, networkAlerts { checkAlertAuthorization(request: true) }
        }
    }
    @Published var menuBarNetwork = false {
        didSet {
            preferences?.set(menuBarNetwork, forKey: "menuBarNetwork")
            syncNetworkMonitor()
            syncUsageTimer()
            updateStatusItem?()
        }
    }
    @Published var networkAlertMessage = ""
    /// 全景调度台打开时保持 CPU / 内存 / 网络采样与历史曲线更新。
    @Published var overviewVisible = false { didSet { syncUsageTimer() } }
    /// 左键点击菜单栏图标：false = 打开小面板（默认），true = 直接进入全屏全景调度台。
    @Published var menuClickOverview: Bool {
        didSet { preferences?.set(menuClickOverview, forKey: Monitor.menuClickOverviewKey) }
    }
    static let menuClickOverviewKey = "caiyu.menuClickOverview"

    // MARK: 0.11 全局能力与提醒

    var syncGlanceBar: (() -> Void)?
    @Published var efficiencyMode = false {
        didSet {
            guard efficiencyMode != oldValue else { return }
            preferences?.set(efficiencyMode, forKey: "caiyu.efficiency.mode")
            syncUsageTimer()
        }
    }
    @Published var adaptiveSampling = true {
        didSet {
            guard adaptiveSampling != oldValue else { return }
            preferences?.set(adaptiveSampling, forKey: "caiyu.efficiency.adaptive")
            syncUsageTimer()
        }
    }
    @Published var glanceBarEnabled = false {
        didSet {
            guard glanceBarEnabled != oldValue else { return }
            preferences?.set(glanceBarEnabled, forKey: "caiyu.glanceBar")
            syncGlanceBar?()
        }
    }
    @Published var switcherStyle = 0 {
        didSet { preferences?.set(switcherStyle, forKey: "caiyu.switcher.style") }
    }
    @Published var menuBarNetworkStyle = 0 {
        didSet {
            preferences?.set(menuBarNetworkStyle, forKey: "caiyu.menubar.networkStyle")
            updateStatusItem?()
        }
    }
    @Published var screenshotAutoOCR = false {
        didSet { preferences?.set(screenshotAutoOCR, forKey: "caiyu.screenshot.autoOCR") }
    }
    @Published var alertRules = AlertRules() {
        didSet {
            guard alertRules != oldValue else { return }
            saveExtended("alert.rules", alertRules)
        }
    }
    @Published var alertLog: [AlertEvent] = [] {
        didSet { saveExtended("alert.log", alertLog) }
    }
    var alertLastFired: [String: Date] = [:]
    @Published var temperatures: [String: Double] = [:]

    // MARK: 0.11 电池养护与趋势

    @Published var batteryPlan = BatteryCarePlan() {
        didSet {
            guard batteryPlan != oldValue else { return }
            saveExtended("battery.plan", batteryPlan)
        }
    }
    @Published var batteryHealthHistory: [BatteryHealthPoint] = [] {
        didSet { saveExtended("battery.health", batteryHealthHistory) }
    }

    // MARK: 0.11 剪贴板隐私与增强

    @Published var clipboardPaused = false {
        didSet {
            preferences?.set(clipboardPaused, forKey: "caiyu.clipboard.paused")
            syncClipboardTimer()
        }
    }
    @Published var clipboardPersist = false {
        didSet {
            preferences?.set(clipboardPersist, forKey: "caiyu.clipboard.persist")
            if clipboardPersist { persistClipboardVault() } else { removeClipboardVault() }
        }
    }
    @Published var clipboardExcludedApps: Set<String> = ClipboardPrivacy.defaultExcludedBundles {
        didSet { preferences?.set(clipboardExcludedApps.sorted(), forKey: "caiyu.clipboard.excluded") }
    }
    @Published var clipboardSnippets: [ClipboardSnippet] = [] {
        didSet { saveExtended("clipboard.snippets", clipboardSnippets) }
    }
    @Published var clipboardPasteStack: [String] = [] {
        didSet {
            if let preferences {
                preferences.set(clipboardPasteStack, forKey: "caiyu.clipboard.pasteStack")
            }
        }
    }
    var clipboardVaultLoaded = false

    // MARK: 0.11 菜单栏三分区、单项热键与预设

    @Published var menuBarOrganizerAlwaysHiddenApps: Set<String> = [] {
        didSet {
            guard menuBarOrganizerAlwaysHiddenApps != oldValue else { return }
            preferences?.set(menuBarOrganizerAlwaysHiddenApps.sorted(), forKey: "caiyu.menubar.alwaysHidden")
            syncMenuBarOrganizer?()
        }
    }
    @Published var menuBarOrganizerOrder: [String] = [] {
        didSet {
            guard menuBarOrganizerOrder != oldValue else { return }
            preferences?.set(menuBarOrganizerOrder, forKey: "caiyu.menubar.order")
        }
    }
    @Published var menuBarPinnedSlots: [String?] = [nil, nil, nil] {
        didSet {
            guard menuBarPinnedSlots != oldValue else { return }
            if let preferences {
                preferences.set(menuBarPinnedSlots.map { $0 ?? "" }, forKey: "caiyu.menubar.pinned")
            }
        }
    }
    @Published var menuBarPresets: [MenuBarPreset] = [] {
        didSet { saveExtended("menubar.presets", menuBarPresets) }
    }
    @Published var menuBarBatteryPresetName = "" {
        didSet { preferences?.set(menuBarBatteryPresetName, forKey: "caiyu.menubar.batteryPreset") }
    }
    @Published var menuBarCrowdingWarn = true {
        didSet { preferences?.set(menuBarCrowdingWarn, forKey: "caiyu.menubar.crowding") }
    }
    @Published var menuBarCompactStatus = false {
        didSet {
            preferences?.set(menuBarCompactStatus, forKey: "caiyu.menubar.compactStatus")
            updateStatusItem?()
        }
    }
    @Published var widgetScene: WidgetScenePreset? {
        didSet { preferences?.set(widgetScene?.rawValue ?? "", forKey: "caiyu.widgets.scene") }
    }
    var lastBatteryPresetApplied = ""

    // MARK: 菜单栏图标整理

    @Published var menuBarOrganizerEnabled = false {
        didSet {
            guard menuBarOrganizerEnabled != oldValue else { return }
            preferences?.set(menuBarOrganizerEnabled, forKey: MenuBarOrganizerKeys.enabled)
            syncMenuBarOrganizer?()
        }
    }
    @Published var menuBarOrganizerHiddenApps: Set<String> = [] {
        didSet {
            guard menuBarOrganizerHiddenApps != oldValue else { return }
            preferences?.set(menuBarOrganizerHiddenApps.sorted(), forKey: MenuBarOrganizerKeys.hiddenApps)
            syncMenuBarOrganizer?()
        }
    }
    @Published var menuBarOrganizerAutoHide: Double = 0 {
        didSet {
            guard menuBarOrganizerAutoHide != oldValue else { return }
            preferences?.set(menuBarOrganizerAutoHide, forKey: MenuBarOrganizerKeys.autoHide)
            syncMenuBarOrganizer?()
        }
    }
    @Published var menuBarOrganizerStartCollapsed = false {
        didSet {
            guard menuBarOrganizerStartCollapsed != oldValue else { return }
            preferences?.set(menuBarOrganizerStartCollapsed, forKey: MenuBarOrganizerKeys.startCollapsed)
            syncMenuBarOrganizer?()
        }
    }
    /// 运行时状态：是否已收起隐藏区；不落盘，由 MenuBarOrganizerController 维护。
    @Published private(set) var menuBarOrganizerCollapsed = false
    /// 当前扫描到的菜单栏应用 + 已勾选但暂时未出现的应用。
    @Published var menuBarOrganizerApps: [MenuBarAppItem] = []
    @Published var menuBarOrganizerScanning = false
    @Published var menuBarOrganizerMessage = ""
    @Published var menuBarOrganizerNative = true
    @Published var menuBarOrganizerNeedsApplications = false
    var syncMenuBarOrganizer: (() -> Void)?
    var openMenuBarMenuItem: ((String) -> Void)?
    var toggleMenuBarOrganizerCollapsed: (() -> Void)?
    var scanMenuBarOrganizer: (() -> Void)?
    @Published var clipboardSources: [String: String] = [:]
    var syncWidgets: (() -> Void)?
    var resetWidgets: (() -> Void)?
    var resetWidget: ((WidgetKind) -> Void)?
    var updateStatusItem: (() -> Void)?

    // Diagnostics can exercise persistence using a fresh suite without
    // enabling any workspace, hardware, clipboard or authorization services.
    init(preview: Bool = Pond.launchesWithoutData, activityDefaults: UserDefaults? = nil) {
        let stored: UserDefaults? = preview ? nil : .standard
        preferences = stored
        let dataDefaults = activityDefaults ?? stored
        self.activityDefaults = dataDefaults
        pond = Pond(preview: preview)
        fan = FanControl(readHardware: !preview)
        permissions = PermissionCenter(preview: preview, defaults: dataDefaults)
        if preview {
            let reference = PondWorkstationPreview.referenceDate
            brightnessHistory = BrightnessHistory.preview(now: reference)
            brightnessIssue = nil
            pointerHistory = PointerHistory.preview(now: reference)
            pointerSession = ClickCounters(left: 12_842, right: 1_207, other: 86)
        } else {
            let loadedBrightness = BrightnessHistoryStore.load(from: dataDefaults)
            brightnessHistory = loadedBrightness.history
            brightnessIssue = loadedBrightness.issue
            pointerHistory = PointerHistoryStore.load(from: dataDefaults)
            pointerSession = ClickCounters.read()
        }
        hardwareTab = .kernel
        light = stored?.bool(forKey: "day") ?? false
        widgets = preview ? WidgetSettings.preview : (stored.map(WidgetStore.loadOrMigrate) ?? WidgetSettings.preview)
        floating = stored?.bool(forKey: "float") ?? false
        menuClickOverview = stored?.bool(forKey: Monitor.menuClickOverviewKey) ?? false
        keyboardLayout = stored?.string(forKey: "caiyu.keyboard") == "win" ? 1 : 0
        launchAtLogin = !preview && SMAppService.mainApp.status == .enabled
        // 首次启动默认开启：剪贴板、用机记录、网络历史与断网提示；
        // 键盘监听默认开启由 Pond 自己按“未设置即开启”处理。预览/自检保持全关。
        let freshInstall = stored != nil
        recording = BootDefaults.flag("record", in: stored, fresh: freshInstall)
        let activityDefault = freshInstall && dataDefaults != nil
        trackingActivity = BootDefaults.flag("activityTracking", in: self.activityDefaults, fresh: activityDefault)
        trackingNetwork = BootDefaults.flag("networkTracking", in: self.activityDefaults, fresh: activityDefault)
        networkAlerts = BootDefaults.flag("networkAlerts", in: stored, fresh: freshInstall)
        menuBarNetwork = BootDefaults.flag("menuBarNetwork", in: stored, fresh: false)
        menuBarOrganizerEnabled = stored?.bool(forKey: MenuBarOrganizerKeys.enabled) ?? false
        menuBarOrganizerHiddenApps = Set(stored?.stringArray(forKey: MenuBarOrganizerKeys.hiddenApps) ?? [])
        menuBarOrganizerAutoHide = stored?.double(forKey: MenuBarOrganizerKeys.autoHide) ?? 0
        menuBarOrganizerStartCollapsed = stored?.bool(forKey: MenuBarOrganizerKeys.startCollapsed) ?? false
        menuBarOrganizerAlwaysHiddenApps = Set(stored?.stringArray(forKey: "caiyu.menubar.alwaysHidden") ?? [])
        menuBarOrganizerOrder = stored?.stringArray(forKey: "caiyu.menubar.order") ?? []
        if let pinned = stored?.stringArray(forKey: "caiyu.menubar.pinned") {
            var slots = Array(pinned.prefix(3)).map { $0.isEmpty ? nil : $0 } as [String?]
            while slots.count < 3 { slots.append(nil) }
            menuBarPinnedSlots = slots
        }
        menuBarBatteryPresetName = stored?.string(forKey: "caiyu.menubar.batteryPreset") ?? ""
        menuBarCrowdingWarn = stored?.object(forKey: "caiyu.menubar.crowding") as? Bool ?? true
        menuBarCompactStatus = stored?.bool(forKey: "caiyu.menubar.compactStatus") ?? false
        menuBarNetworkStyle = stored?.integer(forKey: "caiyu.menubar.networkStyle") ?? 0
        switcherStyle = stored?.integer(forKey: "caiyu.switcher.style") ?? 0
        efficiencyMode = stored?.bool(forKey: "caiyu.efficiency.mode") ?? false
        adaptiveSampling = stored?.object(forKey: "caiyu.efficiency.adaptive") as? Bool ?? true
        glanceBarEnabled = stored?.bool(forKey: "caiyu.glanceBar") ?? false
        screenshotAutoOCR = stored?.bool(forKey: "caiyu.screenshot.autoOCR") ?? false
        clipboardPaused = stored?.bool(forKey: "caiyu.clipboard.paused") ?? false
        clipboardPersist = stored?.object(forKey: "caiyu.clipboard.persist") as? Bool ?? false
        if let excluded = stored?.stringArray(forKey: "caiyu.clipboard.excluded") {
            clipboardExcludedApps = Set(excluded)
        }
        if let raw = stored?.string(forKey: "caiyu.widgets.scene") {
            widgetScene = WidgetScenePreset(rawValue: raw)
        }
        if let data = stored?.data(forKey: "caiyu.ext.alert.rules"), let value = try? JSONDecoder().decode(AlertRules.self, from: data) {
            alertRules = value
        }
        if let data = stored?.data(forKey: "caiyu.ext.alert.log"), let value = try? JSONDecoder().decode([AlertEvent].self, from: data) {
            alertLog = value
        }
        if let data = stored?.data(forKey: "caiyu.ext.battery.plan"), let value = try? JSONDecoder().decode(BatteryCarePlan.self, from: data) {
            batteryPlan = value
        }
        if let data = stored?.data(forKey: "caiyu.ext.battery.health"), let value = try? JSONDecoder().decode([BatteryHealthPoint].self, from: data) {
            batteryHealthHistory = value
        }
        if let data = stored?.data(forKey: "caiyu.ext.clipboard.snippets"), let value = try? JSONDecoder().decode([ClipboardSnippet].self, from: data) {
            clipboardSnippets = value
        }
        clipboardPasteStack = stored?.stringArray(forKey: "caiyu.clipboard.pasteStack") ?? []
        if let data = stored?.data(forKey: "caiyu.ext.menubar.presets"), let value = try? JSONDecoder().decode([MenuBarPreset].self, from: data) {
            menuBarPresets = value
        }
        workApps = Set(self.activityDefaults?.stringArray(forKey: "activityWorkApps") ?? [])
        loadActivity()
        if !preview {
            loadClipboardVault()
            if clipboardPersist && history.isEmpty && !pinned.isEmpty { history = [] }
        }
        fan.temperatureProvider = { [weak self] in self?.temperatures["CPU"] }
        fan.externalPowerProvider = { [weak self] in self?.power.state != "使用电池" }
    }

    func refreshLaunchAtLogin() { if preferences != nil { launchAtLogin = SMAppService.mainApp.status == .enabled } }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard preferences != nil else { return }
        settingsMessage = ""
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            settingsMessage = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    var lastChange = -1
    private var clipboardTimer: Timer?
    private var usageTimer: Timer?
    private var activityTimer: Timer?
    private var pointerTimer: Timer?
    private var refreshing = false
    private var started = false
    private var servicesActive: Bool { started && preferences != nil }
    private var sleeping = false
    private var screensAsleep = false
    private var activitySampler = ActivitySampler()
    private var activationObserver: NSObjectProtocol?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var pathMonitor: NWPathMonitor?
    private(set) var pathSession: UUID?
    private var pathSampler = NetworkPathSampler()
    private let alertDelegate = NetworkAlertDelegate() // UNUserNotificationCenter.delegate is weak.
    private var alertCenter: UNUserNotificationCenter?
    private(set) var alertSession = UUID()
    private var alertsAuthorized = false

    func start() {
        guard activityDefaults != nil, !started else { return }
        started = true
        if servicesActive {
            // The notification center requires a bundled application.
            if Bundle.main.bundleIdentifier != nil {
                alertCenter = .current()
                alertCenter?.delegate = alertDelegate
            }
            observeSleep()
            refreshPower()
            permissions.refresh()
            syncClipboardTimer()
            syncPointerTimer()
            if networkAlerts { checkAlertAuthorization(request: false) }
            Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.refreshPower() }
        }
        syncActivityTracking()
        syncNetworkMonitor()
        syncUsageTimer()
    }

    private func syncPointerTimer() {
        pointerTimer?.invalidate()
        pointerTimer = nil
        guard servicesActive else { return }
        samplePointer()
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.samplePointer() }
        RunLoop.main.add(timer, forMode: .common)
        pointerTimer = timer
    }

    private func samplePointer() {
        let clicks = ClickCounters.read()
        pointerSession = clicks
        if pointerHistory.ingest(clicks, at: Date()) {
            PointerHistoryStore.save(pointerHistory, to: activityDefaults)
        }
    }

    private func syncClipboardTimer() {
        clipboardTimer?.invalidate()
        guard preferences != nil, recording, !clipboardPaused else { return }
        lastChange = NSPasteboard.general.changeCount
        clipboardTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in self?.poll(.general) }
    }

    private var needsResourceSample: Bool { resourceWidgetOn || popoverVisible || overviewVisible }

    /// 0.11 能效预算：面板 / 全景可见时保持 2 秒；后台可切到省电采样。
    var effectiveSampleInterval: Double {
        if overviewVisible || popoverVisible { return 2 }
        if efficiencyMode { return 6 }
        if adaptiveSampling && power.state == "使用电池" { return 4 }
        return 2
    }

    private func syncUsageTimer() {
        guard servicesActive else { return }
        if !needsResourceSample || sleeping {
            usage.previous = nil
            usage.cpu = nil
        }
        let active = !sleeping && (needsResourceSample || recordsNetwork || menuBarNetwork || networkWidgetOn)
        if active {
            let interval = effectiveSampleInterval
            if let timer = usageTimer, abs(timer.timeInterval - interval) < 0.05 {
                if needsResourceSample && usage.previous == nil { usage.sampleResources() }
                return
            }
            usageTimer?.invalidate()
            usageTimer = nil
            sampleUsage()
            if overviewVisible {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                    guard let self, self.overviewVisible, !self.sleeping else { return }
                    self.sampleUsage()
                }
            }
            usageTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
                guard let self, self.usageTimer === timer else { return }
                self.sampleUsage()
            }
        } else {
            usageTimer?.invalidate()
            usageTimer = nil
            usage.resetNetwork()
            networkHistory.removeAll()
        }
    }

    private func sampleUsage() {
        if needsResourceSample {
            usage.sample()
        } else {
            usage.previous = nil
            usage.sampleNetwork(InterfaceTraffic.snapshot(), at: ProcessInfo.processInfo.systemUptime)
        }
        usage.recordHistory()
        recordNetworkSample()
        evaluateAlerts()
    }

    // System sleep is also a network boundary when app tracking is off.
    private func observeSleep() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            workspaceObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                self?.handleSleepEvent(note.name)
            })
        }
    }

    func handleSleepEvent(_ name: Notification.Name, at now: Date = Date()) {
        switch name {
        case NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification:
            let goingToSleep = name == NSWorkspace.willSleepNotification
            if goingToSleep { sampleActivity() }
            sleeping = goingToSleep
            resetNetworkSampling()
            syncNetworkMonitor()
            syncUsageTimer()
        case NSWorkspace.screensDidSleepNotification:
            sampleActivity()
            screensAsleep = true
        case NSWorkspace.screensDidWakeNotification:
            screensAsleep = false
            if recordsActivity {
                activity.recordWake(now: now)
                saveActivity()
            }
        default:
            return
        }
        syncActivityTracking()
    }

    deinit {
        activityTimer?.invalidate()
        usageTimer?.invalidate()
        clipboardTimer?.invalidate()
        pointerTimer?.invalidate()
        pathMonitor?.cancel()
        if let activationObserver { NSWorkspace.shared.notificationCenter.removeObserver(activationObserver) }
        for observer in workspaceObservers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }

    private func syncActivityTracking() {
        activitySampler = ActivitySampler()
        activityTimer?.invalidate()
        activityTimer = nil
        if let activationObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activationObserver)
            self.activationObserver = nil
        }
        guard servicesActive, recordsActivity, !sleeping, !screensAsleep else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] timer in
            guard let self, self.activityTimer === timer else { return }
            self.sampleActivity()
        }
        activityTimer = timer
        let center = NSWorkspace.shared.notificationCenter
        activationObserver = center.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                                object: nil, queue: .main) { [weak self, weak timer] note in
            guard let self, let timer, self.activityTimer === timer else { return }
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            // Even switching to our own app / an unidentified process ends
            // the previous app's interval, but doesn't count an activation.
            self.sampleActivity(at: Date(), app: AppActivity.foreground(app),
                                idleSeconds: ActivityFormatting.idleSeconds(), activated: true)
        }
        sampleActivity()
    }

    private func sampleActivity() {
        guard servicesActive, recordsActivity, !sleeping, !screensAsleep else { return }
        sampleActivity(at: Date(), app: AppActivity.foreground(NSWorkspace.shared.frontmostApplication),
                       idleSeconds: ActivityFormatting.idleSeconds())
    }

    func sampleActivity(at now: Date, app: AppActivity?, idleSeconds: TimeInterval, activated: Bool = false) {
        guard recordsActivity, !sleeping, !screensAsleep else { return }
        activitySampler.sample(at: now, app: app, idleSeconds: idleSeconds, into: &activity)
        if activated, let app { activity.recordActivation(id: app.id, name: app.name, now: now) }
        saveActivity()
    }

    private func loadActivity() {
        guard let stored = activityDefaults?.object(forKey: LocalActivityLedger.storage) else { return }
        guard let data = stored as? Data,
              var ledger = try? JSONDecoder().decode(LocalActivityLedger.self, from: data) else {
            protectActivity(stored)
            return
        }
        lastActivityData = data
        let count = ledger.days.count
        ledger.trim()
        activity = ledger
        if ledger.days.count != count { saveActivity(allowEmpty: true) }
    }

    private func protectActivity(_ original: Any) {
        activityRecoveryArchive = original as? Data ?? (try? PropertyListSerialization.data(
            fromPropertyList: [original], format: .binary, options: 0
        ))
        activityStorageIssue = "活动存档无法读取或版本较新，已暂停写入。请先导出原档，确认清除后才能重新记录。"
        syncActivityTracking()
        syncNetworkMonitor()
        syncUsageTimer()
    }

    func exportActivityOriginal(to url: URL) throws {
        guard let activityRecoveryArchive else { throw CocoaError(.fileNoSuchFile) }
        try activityRecoveryArchive.write(to: url, options: .atomic)
    }

    private func saveActivity(allowEmpty: Bool = false) {
        guard let activityDefaults, activityStorageIssue == nil, allowEmpty || !activity.days.isEmpty else { return }
        // A second writer may have upgraded the archive since launch.
        if let current = activityDefaults.object(forKey: LocalActivityLedger.storage),
           (current as? Data) == nil || (current as? Data) != lastActivityData {
            protectActivity(current)
            return
        }
        guard let data = try? JSONEncoder().encode(activity) else { return }
        guard data != lastActivityData else { return }
        activityDefaults.set(data, forKey: LocalActivityLedger.storage)
        lastActivityData = data
    }

    /// 回到前台、权限向导授权后调用：只读检查，不弹系统提示。
    func refreshAlertAuthorization() {
        guard servicesActive, networkAlerts else { return }
        guard !alertsAuthorized else { return }
        checkAlertAuthorization(request: false)
    }

    private func checkAlertAuthorization(request: Bool) {
        let session = alertSession
        guard let center = alertCenter else {
            alertsAuthorized = false
            if networkAlerts { networkAlertMessage = "无法使用系统通知，请从应用包启动。" }
            return
        }
        let complete: (Bool, Error?) -> Void = { [weak self] granted, error in
            DispatchQueue.main.async { [weak self] in
                self?.finishAlertAuthorization(granted: granted, error: error, session: session)
            }
        }
        if request {
            center.requestAuthorization(options: [.alert], completionHandler: complete)
        } else {
            // Startup must not prompt for permission.
            center.getNotificationSettings { settings in
                complete(settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional, nil)
            }
        }
    }

    func finishAlertAuthorization(granted: Bool, error: Error?, session: UUID) {
        guard networkAlerts, alertSession == session else { return }
        guard granted, error == nil else {
            // 断网提醒默认开启：保留用户/默认意图，只在缺少系统通知权限时给出说明。
            alertsAuthorized = false
            networkAlertMessage = error.map { "通知授权失败：\($0.localizedDescription)" }
                ?? "尚未允许系统通知；在权限向导或系统设置中允许后会自动生效。"
            return
        }
        alertsAuthorized = true
        networkAlertMessage = ""
    }

    func flushActivity() {
        guard activityStorageIssue == nil else { return }
        sampleActivity()
        if servicesActive, recordsNetwork, !sleeping {
            usage.sampleNetwork(InterfaceTraffic.snapshot(), at: ProcessInfo.processInfo.systemUptime)
            recordNetworkSample()
        }
        saveActivity()
    }

    private func stopNetworkMonitor() {
        pathSession = nil
        pathMonitor?.pathUpdateHandler = nil
        pathMonitor?.cancel()
        pathMonitor = nil
        pathSampler = NetworkPathSampler()
        networkConnection = NetworkConnection(available: false, interface: "未启用")
    }

    private func resetNetworkSampling() {
        stopNetworkMonitor()
        usage.resetNetwork()
        networkHistory.removeAll()
        updateStatusItem?()
    }

    private func syncNetworkMonitor() {
        guard started else { return }
        guard !sleeping, recordsNetwork || menuBarNetwork || networkAlerts || networkWidgetOn || (popoverVisible && (page == AppPage.activity || page == AppPage.windows || page == AppPage.screenshot || page == AppPage.wifi)) else {
            if pathSession != nil { stopNetworkMonitor() }
            return
        }
        guard pathSession == nil else { return }
        let session = UUID()
        pathSession = session
        networkConnection = NetworkConnection()
        guard servicesActive else { return } // Isolated diagnostics inject path changes.
        let monitor = NWPathMonitor()
        let queue = DispatchQueue(label: "caiyu.network-path", qos: .utility)
        monitor.pathUpdateHandler = { [weak self] path in
            let available = path.status == .satisfied
            let type = path.usesInterfaceType(.wifi) ? "Wi‑Fi" :
                path.usesInterfaceType(.wiredEthernet) ? "以太网" :
                path.usesInterfaceType(.cellular) ? "蜂窝网络" :
                path.usesInterfaceType(.other) ? "其他网络" : "macOS 网络路径"
            DispatchQueue.main.async { [weak self] in
                self?.receiveNetworkPath(NetworkConnection(available: available, interface: type), session: session)
            }
        }
        pathMonitor = monitor
        monitor.start(queue: queue)
    }

    func receiveNetworkPath(_ connection: NetworkConnection, session: UUID, at now: Date = Date()) {
        guard session == pathSession else { return } // queued before cancel, pause, clear or sleep
        let previous = pathSampler.available
        // Do not put a previous connection's rate back in the menu on reconnect.
        if previous != nil && (previous != connection.available || networkConnection.interface != connection.interface) {
            usage.resetNetwork()
        }
        pathSampler.observe(connection.available, at: now, recording: recordsNetwork, into: &activity)
        networkConnection = connection
        if menuBarNetwork { updateStatusItem?() }
        if recordsNetwork, previous != nil { saveActivity() }
        if servicesActive, networkAlerts, previous == true, !connection.available { notifyNetworkUnavailable() }
    }

    private func notifyNetworkUnavailable() {
        guard alertsAuthorized, let alertCenter else { return }
        let session = alertSession
        let content = UNMutableNotificationContent()
        content.title = "网络连接中断"
        content.body = "macOS 报告当前网络路径不可用。"
        let request = UNNotificationRequest(identifier: NetworkAlertDelegate.prefix + UUID().uuidString,
                                            content: content, trigger: nil)
        alertCenter.add(request) { [weak self] error in
            DispatchQueue.main.async { [weak self] in
                self?.finishAlertDelivery(error: error, session: session)
            }
        }
    }

    func finishAlertDelivery(error: Error?, session: UUID) {
        guard networkAlerts, alertSession == session else { return }
        networkAlertMessage = error.map { "断网通知发送失败：\($0.localizedDescription)" } ?? ""
    }

    func recordNetworkSample(at now: Date = Date()) {
        let bytes = usage.takeNetworkDelta()
        guard !sleeping else { return }
        if recordsNetwork {
            let changed = activity.recordNetwork(down: bytes.down, up: bytes.up, now: now,
                                                 rates: rateAvailable ? (usage.networkDown, usage.networkUp) : nil)
            if let available = pathSampler.available {
                pathSampler.observe(available, at: now, recording: true, into: &activity)
            }
            if changed || pathSampler.available == false { saveActivity() }
        }
        networkHistory.removeAll { $0.id >= now || now.timeIntervalSince($0.id) > 120 }
        if rateAvailable {
            networkHistory.append(NetworkSample(id: now, down: usage.networkDown, up: usage.networkUp))
        }
        if networkHistory.count > 60 { networkHistory.removeFirst(networkHistory.count - 60) }
        updateStatusItem?()
    }

    func clearActivityData() {
        resetNetworkSampling()
        clearWorkApps()
        activity.clear()
        networkHistory.removeAll()
        activityDefaults?.removeObject(forKey: LocalActivityLedger.storage)
        lastActivityData = nil
        activityRecoveryArchive = nil
        activityStorageIssue = nil
        syncActivityTracking()
        syncNetworkMonitor()
        syncUsageTimer()
    }

    func refreshPower() {
        guard preferences != nil, !refreshing else { return }
        refreshing = true
        let displaySnapshot = DisplayReading.read()
        DispatchQueue.global(qos: .utility).async {
            let snapshot = Power.read()
            let batterySnapshot = BatteryReading.read()
            let temperatureSnapshot = TemperatureReader().sample()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.power = snapshot
                self.battery = batterySnapshot
                self.display = displaySnapshot
                self.temperatures = temperatureSnapshot
                if let level = displaySnapshot.brightness {
                    self.recordBrightness(level, at: Date())
                }
                self.recordBatteryHealthIfNeeded()
                self.applyBatteryPlanIfNeeded()
                self.applyBatteryPresetIfNeeded()
                self.evaluateAlerts()
                self.refreshing = false
            }
        }
    }

    @discardableResult
    func recordBrightness(_ level: Int, at date: Date = Date()) -> Bool {
        guard brightnessIssue == nil, brightnessHistory.record(level, at: date) else { return false }
        BrightnessHistoryStore.save(brightnessHistory, to: activityDefaults)
        return true
    }

    func clearBrightnessHistory() {
        brightnessHistory = BrightnessHistory()
        brightnessIssue = nil
        BrightnessHistoryStore.clear(from: activityDefaults)
    }

    func poll(_ board: NSPasteboard) {
        guard lastChange != board.changeCount else { return }
        lastChange = board.changeCount
        guard !clipboardPaused else { return }
        let front = NSWorkspace.shared.frontmostApplication
        if let bundle = front?.bundleIdentifier, clipboardExcludedApps.contains(bundle) { return }
        let excluded = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType", "org.nspasteboard.SensitiveType", "com.agilebits.onepassword"]
        guard let types = board.types, !types.contains(where: { excluded.contains($0.rawValue) }),
              let text = board.string(forType: .string), text.utf8.count <= 65536,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if ClipboardPrivacy.containsSecret(text) { return }
        ingestClipboard(text, source: front?.localizedName)
    }

    /// 记录一条被动剪贴板文本；来源应用只留在内存，随文本一起删除或退出清空。
    func ingestClipboard(_ text: String, source: String?) {
        history = Array(([text] + history.filter { $0 != text }).prefix(50))
        if let source, !source.isEmpty {
            clipboardSources[text] = source
        } else {
            clipboardSources.removeValue(forKey: text)
        }
        let keep = Set(history).union(pinned)
        clipboardSources = clipboardSources.filter { keep.contains($0.key) }
        persistClipboardVault()
    }

    func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        lastChange = board.changeCount
        NSApp.hide(nil)
    }

    /// Explicit tool actions (OCR text copy) must not be pulled back into the
    /// passive clipboard text history on the next poll.
    func copyWithoutHistory(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        lastChange = board.changeCount
    }

    func syncClipboardChangeCount() {
        lastChange = NSPasteboard.general.changeCount
    }

    func togglePin(_ text: String) {
        if let index = pinned.firstIndex(of: text) {
            pinned.remove(at: index)
            if !history.contains(text) {
                history.insert(text, at: 0)
                if history.count > 50 { history.removeLast(history.count - 50) }
            }
        } else {
            pinned.insert(text, at: 0)
        }
        persistClipboardVault()
    }

    func removeHistory(_ text: String) {
        history.removeAll { $0 == text }
        pinned.removeAll { $0 == text }
        clipboardSources.removeValue(forKey: text)
        persistClipboardVault()
    }

    func clearHistory() {
        history = []
        pinned = []
        clipboardSources.removeAll()
        clipboardPasteStack = []
        persistClipboardVault()
    }
}
