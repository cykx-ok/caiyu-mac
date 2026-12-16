import AppKit
import IOKit

struct BatteryReading: Equatable {
    var voltage: Int?
    var current: Int?
    var adapter: Int?
    var capacity: Int?
    var design: Int?
    var charge: Int?
    var minutes: Int?
    var external: Bool?
    var charging: Bool?
    var adapterVoltage: Int? = nil
    var adapterCurrent: Int? = nil
    var watts: Double? {
        guard let voltage, let current else { return nil }
        return Double(voltage) * Double(current) / 1_000_000
    }
    var flow: String {
        guard let watts else { return "功率不可用" }
        return watts == 0 ? "电池净功率" : watts > 0 ? "充入电池" : "电池放电"
    }
    var powerText: String { watts.map { String(format: "%.1f W", abs($0)) } ?? "—" }
    /// macOS 不公开墙插实时输入功率；适配器协商值只是上限，不能当作实际功耗。
    var adapterNegotiatedWatts: Double? {
        guard let adapterVoltage, let adapterCurrent,
              (5_000...30_000).contains(adapterVoltage), (100...10_000).contains(adapterCurrent) else { return nil }
        return Double(adapterVoltage) * Double(adapterCurrent) / 1_000_000
    }
    var adapterDetail: String {
        if let adapter {
            if let negotiated = adapterNegotiatedWatts, abs(negotiated - Double(adapter)) <= 4 {
                return "额定 \(adapter) W · 协商约 \(String(format: "%.0f", negotiated)) W"
            }
            return "额定 \(adapter) W · 非实时输入"
        }
        return "未报告适配器"
    }
    /// 顶部卡片用：未接电源时不再显示破折号，而是直接说明供电状态。
    var adapterHeadline: String {
        if let adapter { return "\(adapter) W" }
        return external == true ? "已接电源" : "未接电源"
    }
    var adapterSubheadline: String {
        if adapter != nil { return "额定功率 · 非实时耗电" }
        return external == true ? "系统未报告瓦数" : "当前由电池供电"
    }
    /// 把协商档位的原始电压/电流也写出来，说明瓦数是怎么来的。
    var adapterNegotiatedDetail: String? {
        guard let negotiated = adapterNegotiatedWatts, let adapterVoltage, let adapterCurrent else { return nil }
        let volts = Self.trimmed(Double(adapterVoltage) / 1_000, digits: 2)
        let amps = Self.trimmed(Double(adapterCurrent) / 1_000, digits: 2)
        return "约 \(Self.trimmed(negotiated, digits: 1)) W（\(volts) V × \(amps) A）"
    }
    var powerExplanation: String {
        if let adapter {
            if let detail = adapterNegotiatedDetail {
                return "适配器 \(adapter) W 是充电器标称功率；\(detail) 是电压 × 电流算出的协商档位上限，只说明最多能供多少，不是此刻实际耗电。"
            }
            return "适配器 \(adapter) W 是充电器标称功率，只说明最多能供多少，不是此刻实际耗电。"
        }
        return external == true ? "已接电源，但系统没有报告充电器瓦数。" : "当前未接电源适配器，电脑由电池供电。"
    }
    var estimateSourceText: String {
        if let minutes, minutes > 0 { return "系统剩余时间估算" }
        return "按容量与电流粗估"
    }
    private static func trimmed(_ value: Double, digits: Int) -> String {
        var text = String(format: "%.\(digits)f", value)
        while text.contains(".") && (text.hasSuffix("0") || text.hasSuffix(".")) { text.removeLast() }
        return text
    }
    var healthPercent: Int? {
        guard let capacity, let design, capacity > 0, design > 0 else { return nil }
        let ratio = Double(capacity) / Double(design)
        guard (0.3...1.25).contains(ratio) else { return nil }
        return Int((ratio * 100).rounded())
    }
    var capacityText: String {
        guard let capacity, let design else { return "—" }
        return "\(capacity) / \(design) mAh"
    }
    var isCharging: Bool {
        if let charging { return charging }
        return external == true && (watts ?? 0) > 0.5
    }
    /// Uses system TimeRemaining when valid; otherwise a clearly-labelled coarse
    /// estimate from charge capacity and battery current (mAh ÷ mA).
    var estimatedSeconds: Int? {
        if let minutes, minutes > 0 { return minutes * 60 }
        guard let capacity, capacity > 0, let charge, (1...99).contains(charge),
              let current, abs(current) >= 50 else { return nil }
        if isCharging, current > 0 {
            let remaining = Double(capacity) * Double(100 - charge) / 100
            return Int((remaining / Double(current) * 3600).rounded())
        }
        if !isCharging, current < 0 {
            let remaining = Double(capacity) * Double(charge) / 100
            return Int((remaining / Double(-current) * 3600).rounded())
        }
        return nil
    }
    var estimateLabel: String { isCharging ? "预计充满" : "预计续航" }
    var estimateText: String {
        guard let seconds = estimatedSeconds, seconds > 0 else { return isCharging ? "接近充满" : "测算中" }
        guard seconds <= 72 * 3600 else { return "—" }
        let hours = seconds / 3600
        let mins = (seconds % 3600) / 60
        if hours > 0 { return mins > 0 ? "\(hours) 小时 \(mins) 分" : "\(hours) 小时" }
        return "\(max(1, mins)) 分钟"
    }
    static func signed(_ raw: NSNumber?) -> Int? {
        guard let raw else { return nil }
        let value = raw.int64Value
        let number = value > Int32.max && value <= UInt32.max ? Int(Int32(bitPattern: raw.uint32Value)) : Int(value)
        return (-50_000...50_000).contains(number) ? number : nil
    }
    static func read() -> Self {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return Self() }
        defer { IOObjectRelease(service) }
        func field(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        func number(_ key: String, _ range: ClosedRange<Int>) -> Int? {
            guard let value = (field(key) as? NSNumber)?.intValue, range.contains(value) else { return nil }
            return value
        }
        let external = field("ExternalConnected") as? Bool
        let adapterInfo = field("AdapterDetails") as? [String: Any]
        let adapter = adapterInfo?["Watts"] as? Int
        let adapterVoltage = adapterInfo?["AdapterVoltage"] as? Int
        let adapterCurrent = adapterInfo?["Current"] as? Int
        let design = number("DesignCapacity", 500...60_000)
        let capacity = number("AppleRawMaxCapacity", 500...60_000)
        return Self(voltage: number("Voltage", 1_000...40_000),
                    current: signed(field("InstantAmperage") as? NSNumber) ?? signed(field("Amperage") as? NSNumber),
                    adapter: external == true && (1...500).contains(adapter ?? 0) ? adapter : nil,
                    capacity: capacity, design: design,
                    charge: number("MaxCapacity", 100...100) == 100 ? number("CurrentCapacity", 0...100) : nil,
                    minutes: number("TimeRemaining", 1...2880), external: external, charging: field("IsCharging") as? Bool,
                    adapterVoltage: external == true && (5_000...30_000).contains(adapterVoltage ?? 0) ? adapterVoltage : nil,
                    adapterCurrent: external == true && (100...10_000).contains(adapterCurrent ?? 0) ? adapterCurrent : nil)
    }
}

struct DisplayReading {
    var brightness: Int?
    var modeHz: Double?
    var maximumHz: Int?
    var builtIn = false
    var frequency: String {
        if let hz = modeHz { return String(format: "%.1f Hz", hz).replacingOccurrences(of: ".0 ", with: " ") }
        if let maximumHz { return "最高 \(maximumHz) Hz" }
        return "—"
    }
    // Read-only, optional SPI. Never assume external displays use the same scale.
    private typealias Brightness = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private static let getBrightness: Brightness? = {
        guard let lib = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let get = dlsym(lib, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(get, to: Brightness.self)
    }()
    static func read() -> Self {
        let screens = NSScreen.screens.compactMap { screen -> (NSScreen, CGDirectDisplayID)? in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return (screen, number.uint32Value)
        }
        guard let (screen, id) = screens.first(where: { CGDisplayIsBuiltin($0.1) != 0 }) ?? screens.first else { return Self() }
        let builtIn = CGDisplayIsBuiltin(id) != 0
        var level: Float = -1
        let ok = builtIn && getBrightness?(id, &level) == 0 && (0...1).contains(level)
        let rate = CGDisplayCopyDisplayMode(id)?.refreshRate ?? 0
        let maxHz = screen.maximumFramesPerSecond
        return Self(brightness: ok ? Int((level * 100).rounded()) : nil, modeHz: rate > 0 ? rate : nil,
                    maximumHz: maxHz > 0 ? maxHz : nil, builtIn: builtIn)
    }
}

struct CoreSampler {
    struct Ticks {
        var user, system, idle, nice: UInt32
        func since(_ old: Ticks) -> Int? {
            let busy = Double(user &- old.user) + Double(system &- old.system) + Double(nice &- old.nice)
            let total = busy + Double(idle &- old.idle)
            return total > 0 && total < 1_000_000 ? Int((100 * busy / total).rounded()) : nil
        }
    }
    struct Summary: Equatable {
        var cores: [Int?] = []
        /// Share of CPU time across all cores, split into kernel (system),
        /// user (including nice) and idle buckets. Nil until two samples exist.
        var kernel: Int?
        var user: Int?
        var idle: Int?
    }
    var previous: [Ticks] = []
    mutating func sample() -> [Int?] { sampleDetailed().cores }
    mutating func sampleDetailed() -> Summary {
        var count: natural_t = 0
        var list: processor_info_array_t?
        var length: mach_msg_type_number_t = 0
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, &list, &length) == KERN_SUCCESS,
              let list else { previous = []; return Summary() }
        defer { vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: list)), vm_size_t(length) * vm_size_t(MemoryLayout<integer_t>.stride)) }
        guard count > 0, count <= 1024, Int(length) >= Int(count) * Int(CPU_STATE_MAX) else { previous = []; return Summary() }
        let rows = (0..<Int(count)).map { cpu -> Ticks in
            func tick(_ index: Int32) -> UInt32 { UInt32(bitPattern: list[cpu * Int(CPU_STATE_MAX) + Int(index)]) }
            return Ticks(user: tick(CPU_STATE_USER), system: tick(CPU_STATE_SYSTEM), idle: tick(CPU_STATE_IDLE), nice: tick(CPU_STATE_NICE))
        }
        defer { previous = rows }
        guard rows.count == previous.count else { return Summary(cores: Array(repeating: nil, count: rows.count)) }
        let cores = zip(rows, previous).map { $0.since($1) }
        var userTicks = 0.0, systemTicks = 0.0, idleTicks = 0.0, niceTicks = 0.0
        for (new, old) in zip(rows, previous) {
            userTicks += Double(new.user &- old.user)
            systemTicks += Double(new.system &- old.system)
            idleTicks += Double(new.idle &- old.idle)
            niceTicks += Double(new.nice &- old.nice)
        }
        let total = userTicks + systemTicks + idleTicks + niceTicks
        guard total > 0, total < 1_000_000 * Double(rows.count) else { return Summary(cores: cores) }
        func share(_ value: Double) -> Int { Int((100 * value / total).rounded()) }
        return Summary(cores: cores, kernel: share(systemTicks), user: share(userTicks + niceTicks), idle: share(idleTicks))
    }

    // Use explicit cpu-id → cluster-type pairs only. Never infer an order from perflevel counts.
    static let kinds: [Int: String] = {
        var iterator: io_iterator_t = 0
        guard IORegistryCreateIterator(kIOMainPortDefault, kIODeviceTreePlane, IOOptionBits(kIORegistryIterateRecursively), &iterator) == KERN_SUCCESS else { return [:] }
        defer { IOObjectRelease(iterator) }
        var result = [Int: String]()
        while true {
            let node = IOIteratorNext(iterator)
            if node == 0 { break }
            defer { IOObjectRelease(node) }
            func data(_ key: String) -> Data? {
                IORegistryEntryCreateCFProperty(node, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data
            }
            guard let byte = data("cluster-type")?.first, byte == 69 || byte == 80,
                  let raw = data("cpu-id"), raw.count == 4 else { continue }
            let id = Int(raw.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }.littleEndian)
            guard result[id] == nil else { return [:] }
            result[id] = byte == 69 ? "E" : "P"
        }
        return Set(result.keys) == Set(0..<ProcessInfo.processInfo.processorCount) ? result : [:]
    }()
}
