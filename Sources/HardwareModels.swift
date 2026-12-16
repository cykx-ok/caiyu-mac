import Darwin
import Foundation
import IOKit

/// Daily pointer-click totals persisted locally. macOS exposes cumulative click
/// counters but not whether a click came from a trackpad or a mouse; we never
/// store coordinates, timing granularity or what was clicked.
struct PointerDay: Codable, Equatable, Identifiable {
    var day: Date
    var left: Int
    var right: Int
    var other: Int
    var id: Date { day }
    var total: Int { left + right + other }
}

struct PointerHistory: Codable, Equatable {
    static let storage = "local.pointer.clicks.v1"
    static let maxDays = 14
    struct Snapshot: Codable, Equatable {
        var at: Date
        var left: Int
        var right: Int
        var other: Int
    }
    var days: [PointerDay]
    var last: Snapshot?

    init() { days = []; last = nil }
    init(days: [PointerDay], last: Snapshot? = nil) {
        self.days = days.sorted { $0.day < $1.day }
        self.last = last
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedDays = try container.decode([PointerDay].self, forKey: .days)
        let decodedLast = try container.decodeIfPresent(Snapshot.self, forKey: .last)
        guard decodedDays.count <= Self.maxDays * 2,
              decodedDays.allSatisfy({ day in
                  day.day > .distantPast && day.day < .distantFuture &&
                  (0...Int(1_000_000_000)).contains(day.left) &&
                  (0...Int(1_000_000_000)).contains(day.right) &&
                  (0...Int(1_000_000_000)).contains(day.other)
              }),
              decodedDays.allSatisfy({ $0.total >= 0 && $0.total <= 1_000_000_000 }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if let decodedLast {
            guard decodedLast.at > .distantPast, decodedLast.at < .distantFuture,
                  (0...Int(1_000_000_000)).contains(decodedLast.left),
                  (0...Int(1_000_000_000)).contains(decodedLast.right),
                  (0...Int(1_000_000_000)).contains(decodedLast.other) else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        days = decodedDays.sorted { $0.day < $1.day }
        last = decodedLast
    }

    /// Returns true when persisted state changed worth saving. Counter decreases
    /// are treated as a new login/reboot boundary instead of wrapping negative.
    @discardableResult
    mutating func ingest(_ clicks: ClickCounters, at date: Date) -> Bool {
        guard date > .distantPast, date < .distantFuture else { return false }
        let current = Snapshot(at: date, left: Int(clicks.left), right: Int(clicks.right), other: Int(clicks.other))
        let previous = last
        guard previous == nil || date >= previous!.at else { return false }
        last = current
        guard let previous else { return true }
        let dl = max(0, current.left - previous.left)
        let dr = max(0, current.right - previous.right)
        let dother = max(0, current.other - previous.other)
        guard dl + dr + dother > 0 else { return false }
        let day = Calendar.current.startOfDay(for: date)
        if let index = days.firstIndex(where: { $0.day == day }) {
            days[index].left = min(1_000_000_000, days[index].left + dl)
            days[index].right = min(1_000_000_000, days[index].right + dr)
            days[index].other = min(1_000_000_000, days[index].other + dother)
        } else {
            days.append(PointerDay(day: day, left: dl, right: dr, other: dother))
        }
        days.sort { $0.day < $1.day }
        if let cutoff = Calendar.current.date(byAdding: .day, value: -(Self.maxDays - 1), to: day) {
            days.removeAll { $0.day < cutoff }
        }
        if days.count > Self.maxDays { days.removeFirst(days.count - Self.maxDays) }
        return true
    }

    func today(now: Date) -> PointerDay {
        let start = Calendar.current.startOfDay(for: now)
        return days.first { $0.day == start } ?? PointerDay(day: start, left: 0, right: 0, other: 0)
    }

    /// Seven consecutive days ending at `now`, including empty days.
    func week(ending now: Date) -> [PointerDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<7).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            return days.first { $0.day == day } ?? PointerDay(day: day, left: 0, right: 0, other: 0)
        }
    }

    static func preview(now: Date) -> PointerHistory {
        let calendar = Calendar.current
        let totals: [(Int, Int, Int, Int)] = [
            (0, 12_842, 1_207, 86), (-1, 9_640, 880, 52), (-2, 15_210, 1_460, 94),
            (-3, 7_320, 610, 31), (-4, 11_905, 1_015, 66), (-5, 5_180, 402, 25), (-6, 8_470, 733, 41),
        ]
        let days = totals.compactMap { offset, left, right, other -> PointerDay? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return nil }
            return PointerDay(day: date, left: left, right: right, other: other)
        }
        return PointerHistory(days: days, last: Snapshot(at: now, left: 41_203, right: 3_621, other: 207))
    }
}

enum PointerHistoryStore {
    static func load(from defaults: UserDefaults?) -> PointerHistory {
        guard let defaults, let data = defaults.data(forKey: PointerHistory.storage),
              let decoded = try? JSONDecoder().decode(PointerHistory.self, from: data) else { return PointerHistory() }
        return decoded
    }
    static func save(_ history: PointerHistory, to defaults: UserDefaults?) {
        guard let defaults, let data = try? JSONEncoder().encode(history) else { return }
        defaults.set(data, forKey: PointerHistory.storage)
    }
}

struct KernelReading: Equatable {
    struct Load: Equatable { var one: Double; var five: Double; var fifteen: Double }
    var release: String
    var uptime: TimeInterval
    var load: Load
    var wiredBytes: UInt64
    var compressedBytes: UInt64
    var swapUsedBytes: UInt64
    var swapTotalBytes: UInt64
    var thermal: String
    var lowPower: Bool

    var uptimeText: String { Self.uptimeText(uptime) }
    var releaseText: String { release.isEmpty ? "Darwin" : "Darwin \(release)" }
    var loadText: String { String(format: "%.2f / %.2f / %.2f", load.one, load.five, load.fifteen) }
    var memoryText: String {
        "常驻 \(Self.bytes(wiredBytes)) · 压缩 \(Self.bytes(compressedBytes))"
    }
    var swapText: String {
        swapTotalBytes == 0 ? "未使用交换" : "\(Self.bytes(swapUsedBytes)) / \(Self.bytes(swapTotalBytes))"
    }

    static func uptimeText(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let mins = (total % 3_600) / 60
        if days > 0 { return hours > 0 ? "\(days) 天 \(hours) 小时" : "\(days) 天" }
        if hours > 0 { return mins > 0 ? "\(hours) 小时 \(mins) 分" : "\(hours) 小时" }
        return "\(mins) 分钟"
    }
    static func bytes(_ value: UInt64) -> String {
        let gb = Double(value) / 1_073_741_824
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        return String(format: "%.0f MB", Double(value) / 1_048_576)
    }

    static func read() -> KernelReading {
        var load = [Double](repeating: 0, count: 3)
        let gotLoad = getloadavg(&load, 3)
        let release = sysctlString("kern.osrelease") ?? ""
        var wired: UInt64 = 0
        var compressed: UInt64 = 0
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: stats) / 4)
        let status = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        if status == KERN_SUCCESS {
            let page = UInt64(vm_kernel_page_size)
            wired = UInt64(stats.wire_count) * page
            compressed = UInt64(stats.compressor_page_count) * page
        }
        var swapUsed: UInt64 = 0
        var swapTotal: UInt64 = 0
        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        if sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0 {
            swapTotal = UInt64(swap.xsu_total)
            swapUsed = UInt64(swap.xsu_used)
        }
        let thermal: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = "正常"
        case .fair: thermal = "偏热"
        case .serious: thermal = "过热"
        case .critical: thermal = "严重过热"
        @unknown default: thermal = "未知"
        }
        return KernelReading(release: release, uptime: ProcessInfo.processInfo.systemUptime,
                             load: Load(one: gotLoad >= 1 ? load[0] : 0, five: gotLoad >= 2 ? load[1] : 0,
                                        fifteen: gotLoad >= 3 ? load[2] : 0),
                             wiredBytes: wired, compressedBytes: compressed,
                             swapUsedBytes: swapUsed, swapTotalBytes: swapTotal,
                             thermal: thermal, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0, size <= 1024 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let trimmed = buffer.prefix { $0 != 0 }
        return String(decoding: trimmed, as: UTF8.self)
    }

    static let preview: KernelReading = {
        let uptimeSeconds: TimeInterval = 213_480
        let sampleLoad = Load(one: 2.14, five: 1.86, fifteen: 1.52)
        return KernelReading(release: "24.4.0", uptime: uptimeSeconds, load: sampleLoad,
                             wiredBytes: 2_576_980_378, compressedBytes: 1_181_116_006,
                             swapUsedBytes: 0, swapTotalBytes: 2_147_483_648,
                             thermal: "正常", lowPower: false)
    }()
}

enum HardwareCheck {
    private static func expect(_ condition: Bool, _ name: String) {
        if !condition {
            FileHandle.standardError.write(Data("HardwareCheck failed: \(name)\n".utf8))
            exit(1)
        }
    }
    static func run() {
        // Battery estimates stay inside sane bounds and never invent a time at 0 mA.
        let charging = BatteryReading(voltage: 12_800, current: 1_150, adapter: 68, capacity: 5_505,
                                      design: 6_075, charge: 62, minutes: nil, external: true, charging: true,
                                      adapterVoltage: 20_000, adapterCurrent: 3_390)
        expect(charging.healthPercent == 91, "battery health")
        expect(charging.isCharging && charging.estimateLabel == "预计充满", "charging label")
        // Remaining = 5505 * 38% = 2091.9 mAh, at 1150 mA ≈ 1.819 h ≈ 6549 s.
        expect(charging.estimatedSeconds == 6_549, "charging estimate")
        expect(charging.adapterNegotiatedWatts != nil && abs(charging.adapterNegotiatedWatts! - 67.8) < 0.01, "adapter watts")
        expect(charging.adapterHeadline == "68 W" && charging.adapterSubheadline.contains("非实时"), "adapter headline")
        expect(charging.adapterDetail.contains("协商"), "adapter detail")
        expect(charging.adapterNegotiatedDetail == "约 67.8 W（20 V × 3.39 A）", "adapter calculation")
        expect(charging.powerExplanation.contains("不是此刻实际耗电"), "adapter explanation")
        expect(charging.estimateText.contains("小时"), "estimate text")
        let discharging = BatteryReading(voltage: 12_800, current: -1_150, adapter: nil, capacity: 5_505,
                                         design: 6_075, charge: 62, minutes: 248, external: false, charging: false)
        expect(discharging.estimatedSeconds == 248 * 60 && discharging.estimateLabel == "预计续航", "discharging estimate")
        expect(discharging.estimateSourceText == "系统剩余时间估算", "system estimate source")
        expect(discharging.adapterHeadline == "未接电源" && discharging.adapterSubheadline == "当前由电池供电", "unplugged adapter")
        expect(discharging.powerExplanation.contains("未接电源适配器"), "unplugged explanation")
        let idle = BatteryReading(voltage: 12_800, current: 0, adapter: 68, capacity: 5_505, design: 6_075,
                                  charge: 100, minutes: nil, external: true, charging: false)
        expect(idle.estimatedSeconds == nil && idle.estimateText != "", "idle estimate")
        let odd = BatteryReading(voltage: 12_800, current: 900, adapter: 68, capacity: 9_000, design: 6_075,
                                 charge: 50, minutes: nil, external: true, charging: true)
        expect(odd.healthPercent == nil, "odd health range")
        expect(KernelReading.uptimeText(2 * 86_400 + 4 * 3_600 + 18 * 60) == "2 天 4 小时", "uptime days")
        expect(KernelReading.uptimeText(3 * 3_600 + 5 * 60) == "3 小时 5 分", "uptime hours")
        expect(KernelReading.uptimeText(42) == "0 分钟", "uptime minutes")
        expect(KernelReading.bytes(2_147_483_648) == "2.0 GB", "bytes")

        let suite = "io.github.cykx-ok.caiyu-mac.hardware-check.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        var history = PointerHistory()
        expect(history.ingest(ClickCounters(left: 100, right: 10, other: 1), at: base), "baseline persisted")
        expect(history.ingest(ClickCounters(left: 112, right: 13, other: 1), at: base.addingTimeInterval(5)), "delta")
        expect(history.ingest(ClickCounters(left: 112, right: 13, other: 1), at: base.addingTimeInterval(10)) == false, "no delta")
        // Session reset (reboot/logout) must not create negative deltas.
        expect(history.ingest(ClickCounters(left: 4, right: 1, other: 0), at: base.addingTimeInterval(86_400)) == false, "reset delta")
        expect(history.ingest(ClickCounters(left: 9, right: 2, other: 0), at: base.addingTimeInterval(86_400 + 5)), "after reset delta")
        let today = history.today(now: base)
        expect(today.left == 12 && today.right == 3 && today.other == 0, "today totals")
        let next = history.today(now: base.addingTimeInterval(86_400))
        expect(next.left == 5 && next.right == 1 && next.total == 6, "next day totals")
        expect(history.week(ending: base).count == 7 && history.week(ending: base).map(\.total).reduce(0, +) == 15, "week totals")
        PointerHistoryStore.save(history, to: defaults)
        expect(PointerHistoryStore.load(from: defaults) == history, "pointer roundtrip")
        defaults.set(Data("broken".utf8), forKey: PointerHistory.storage)
        expect(PointerHistoryStore.load(from: defaults).days.isEmpty, "pointer corrupt archive")
        let preview = PointerHistory.preview(now: base)
        expect(preview.week(ending: base).count == 7 && preview.today(now: base).total > 0, "pointer preview")
        let summary = CoreSampler.Summary(cores: [1, nil], kernel: 10, user: 20, idle: 70)
        expect(summary.kernel == 10 && summary.cores.count == 2, "summary")
        print("Hardware checks passed: battery health/estimate/watts, kernel formatting, pointer daily ledger and reset boundaries")
    }
}
