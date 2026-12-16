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
    var watts: Double? {
        guard let voltage, let current else { return nil }
        return Double(voltage) * Double(current) / 1_000_000
    }
    var flow: String {
        guard let watts else { return "功率不可用" }
        return watts == 0 ? "电池净功率" : watts > 0 ? "充入电池" : "电池放电"
    }
    var powerText: String { watts.map { String(format: "%.1f W", abs($0)) } ?? "—" }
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
        let adapter = (field("AdapterDetails") as? [String: Any])?["Watts"] as? Int
        let design = number("DesignCapacity", 500...60_000)
        let capacity = number("AppleRawMaxCapacity", 500...60_000)
        return Self(voltage: number("Voltage", 1_000...40_000),
                    current: signed(field("InstantAmperage") as? NSNumber) ?? signed(field("Amperage") as? NSNumber),
                    adapter: external == true && (1...500).contains(adapter ?? 0) ? adapter : nil,
                    capacity: capacity, design: design,
                    charge: number("MaxCapacity", 100...100) == 100 ? number("CurrentCapacity", 0...100) : nil,
                    minutes: number("TimeRemaining", 1...2880), external: external, charging: field("IsCharging") as? Bool)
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
    var previous: [Ticks] = []
    mutating func sample() -> [Int?] {
        var count: natural_t = 0
        var list: processor_info_array_t?
        var length: mach_msg_type_number_t = 0
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &count, &list, &length) == KERN_SUCCESS,
              let list else { previous = []; return [] }
        defer { vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: list)), vm_size_t(length) * vm_size_t(MemoryLayout<integer_t>.stride)) }
        guard count > 0, count <= 1024, Int(length) >= Int(count) * Int(CPU_STATE_MAX) else { previous = []; return [] }
        let rows = (0..<Int(count)).map { cpu -> Ticks in
            func tick(_ index: Int32) -> UInt32 { UInt32(bitPattern: list[cpu * Int(CPU_STATE_MAX) + Int(index)]) }
            return Ticks(user: tick(CPU_STATE_USER), system: tick(CPU_STATE_SYSTEM), idle: tick(CPU_STATE_IDLE), nice: tick(CPU_STATE_NICE))
        }
        defer { previous = rows }
        guard rows.count == previous.count else { return Array(repeating: nil, count: rows.count) }
        return zip(rows, previous).map { $0.since($1) }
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
