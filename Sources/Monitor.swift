import AppKit
import Combine
import Darwin
import ServiceManagement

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
    var networkDown: Double = 0
    var networkUp: Double = 0
    var previous: (UInt32, UInt32, UInt32, UInt32)?
    var previousNetwork: (Double, UInt64, UInt64)?

    static func percent(_ used: Double, _ total: Double) -> Int? {
        guard total > 0 else { return nil }
        return Int((min(1, max(0, used / total)) * 100).rounded())
    }

    static func rate(_ value: Double) -> String {
        guard value.isFinite, value >= 1 else { return "0 B/s" }
        if value < 1024 { return String(format: "%.0f B/s", value) }
        if value < 1048576 { return String(format: value < 10240 ? "%.1f KB/s" : "%.0f KB/s", value / 1024) }
        return String(format: "%.1f MB/s", value / 1048576)
    }

    static func networkBytes() -> (down: UInt64, up: UInt64) {
        var addresses: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addresses) == 0, let first = addresses else { return (0, 0) }
        defer { freeifaddrs(addresses) }
        var down: UInt64 = 0
        var up: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let interface = cursor {
            cursor = interface.pointee.ifa_next
            let flags = Int32(interface.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }
            let name = String(cString: interface.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("pdp_ip") else { continue }
            guard let address = interface.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK),
                  let data = interface.pointee.ifa_data else { continue }
            let stats = data.assumingMemoryBound(to: if_data.self).pointee
            down &+= UInt64(stats.ifi_ibytes)
            up &+= UInt64(stats.ifi_obytes)
        }
        return (down, up)
    }

    mutating func sample() {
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
        if let volume = try? URL(fileURLWithPath: "/System/Volumes/Data").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
           let total = volume.volumeTotalCapacity, let free = volume.volumeAvailableCapacity {
            disk = Self.percent(Double(total - free), Double(total))
        }
        let now = Date().timeIntervalSinceReferenceDate
        let totals = Self.networkBytes()
        if let previousNetwork {
            let elapsed = max(0.1, now - previousNetwork.0)
            networkDown = totals.down >= previousNetwork.1 ? Double(totals.down - previousNetwork.1) / elapsed : 0
            networkUp = totals.up >= previousNetwork.2 ? Double(totals.up - previousNetwork.2) / elapsed : 0
        }
        previousNetwork = (now, totals.down, totals.up)
    }
}

final class Monitor: ObservableObject {
    let pond = Pond()
    let fan = FanControl()
    @Published var page = 0
    @Published var power = Power()
    @Published var usage = Usage()
    @Published var history: [String] = []
    @Published var pinned: [String] = []
    @Published var message = ""
    @Published var applying = false
    @Published var light = UserDefaults.standard.bool(forKey: "day") { didSet { UserDefaults.standard.set(light, forKey: "day") } }
    @Published var card = UserDefaults.standard.object(forKey: "card") as? Bool ?? true { didSet { UserDefaults.standard.set(card, forKey: "card"); showCard?(); syncUsageTimer() } }
    @Published var pondWidget = UserDefaults.standard.object(forKey: "pondWidget") as? Bool ?? true { didSet { UserDefaults.standard.set(pondWidget, forKey: "pondWidget"); showPondWidget?() } }
    @Published var clockWidget = UserDefaults.standard.object(forKey: "clockWidget") as? Bool ?? true { didSet { UserDefaults.standard.set(clockWidget, forKey: "clockWidget"); showClockWidget?() } }
    @Published var dailyGoal = UserDefaults.standard.object(forKey: "dailyGoal") as? Int ?? 8000 { didSet { UserDefaults.standard.set(dailyGoal, forKey: "dailyGoal") } }

    func dailyProgress(for total: Int) -> Double {
        min(1, max(0, Double(total) / Double(max(1000, dailyGoal))))
    }
    @Published var floating = UserDefaults.standard.bool(forKey: "float") { didSet { UserDefaults.standard.set(floating, forKey: "float"); showCard?(); showAquarium?(); showPondWidget?(); showClockWidget?() } }
    @Published var aquarium = UserDefaults.standard.object(forKey: "aquarium") as? Bool ?? true { didSet { UserDefaults.standard.set(aquarium, forKey: "aquarium"); showAquarium?() } }
    /// 0 = Mac 键盘，1 = Windows 键盘；只影响热力图的底行和修饰键名称。
    @Published var keyboardLayout = Pond.windowsKeyboard ? 1 : 0 { didSet { Pond.windowsKeyboard = keyboardLayout == 1 } }
    @Published var pondTab = 0
    /// 弹窗关闭、鱼缸完全被遮住时暂停场景动画，降低后台耗电。
    @Published var popoverVisible = false { didSet { syncUsageTimer() } }
    @Published var aquariumOccluded = false
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var settingsMessage = ""
    let openPond = PassthroughSubject<Void, Never>()
    @Published var recording = UserDefaults.standard.object(forKey: "record") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(recording, forKey: "record")
            clipboardTimer?.invalidate()
            guard recording else { return }
            lastChange = NSPasteboard.general.changeCount
            clipboardTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in self?.poll(.general) }
        }
    }
    var showCard: (() -> Void)?
    var showAquarium: (() -> Void)?
    var showPondWidget: (() -> Void)?
    var showClockWidget: (() -> Void)?
    var resetWidgets: (() -> Void)?

    func refreshLaunchAtLogin() { launchAtLogin = SMAppService.mainApp.status == .enabled }

    func setLaunchAtLogin(_ enabled: Bool) {
        settingsMessage = ""
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            settingsMessage = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private var lastChange = -1
    private var clipboardTimer: Timer?
    private var usageTimer: Timer?
    private var refreshing = false

    func start() {
        usage.sample()
        refreshPower()
        syncUsageTimer()
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.refreshPower() }
    }

    private func syncUsageTimer() {
        let active = card || popoverVisible
        if active {
            guard usageTimer == nil else { return }
            usage.sample()
            usageTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.usage.sample() }
        } else {
            usageTimer?.invalidate()
            usageTimer = nil
        }
    }

    func refreshPower() {
        guard !refreshing else { return }
        refreshing = true
        DispatchQueue.global(qos: .utility).async {
            let snapshot = Power.read()
            DispatchQueue.main.async { self.power = snapshot; self.refreshing = false }
        }
    }

    func poll(_ board: NSPasteboard) {
        guard lastChange != board.changeCount else { return }
        lastChange = board.changeCount
        let excluded = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType", "org.nspasteboard.SensitiveType", "com.agilebits.onepassword"]
        guard let types = board.types, !types.contains(where: { excluded.contains($0.rawValue) }),
              let text = board.string(forType: .string), text.utf8.count <= 65536,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        history = [text] + history.filter { $0 != text }.prefix(49)
    }

    func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        lastChange = board.changeCount
        NSApp.hide(nil)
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
    }

    func removeHistory(_ text: String) {
        history.removeAll { $0 == text }
        pinned.removeAll { $0 == text }
    }

    func clearHistory() {
        history = []
        pinned = []
    }
}
