import AppKit
import Darwin
import Foundation

/// 单个进程的实时资源快照。CPU 为单核百分比（多线程可超过 100%），
/// 内存使用 phys_footprint，与活动监视器口径接近。
struct ProcessUsage: Identifiable, Equatable {
    let pid: pid_t
    let name: String
    let appName: String?
    let bundleID: String?
    let cpu: Double
    let memoryBytes: UInt64

    var id: pid_t { pid }
    var isApp: Bool { appName != nil }
    var cpuText: String {
        String(format: cpu >= 100 ? "%.0f%%" : "%.1f%%", max(0, cpu))
    }
    var memoryText: String { MemoryFormat.compact(memoryBytes) }
}

/// 应用级汇总：按 bundle id（缺省用应用名）合并同一应用的进程资源。
struct AppUsage: Identifiable, Equatable {
    let id: String
    let name: String
    let pid: pid_t
    let cpu: Double
    let memoryBytes: UInt64
    let processCount: Int

    var cpuText: String {
        String(format: cpu >= 100 ? "%.0f%%" : "%.1f%%", max(0, cpu))
    }
    var memoryText: String { MemoryFormat.compact(memoryBytes) }
}

struct ProcessSnapshot: Equatable {
    var apps: [AppUsage]
    var processes: [ProcessUsage]
    var sampledAt: Date

    static let empty = ProcessSnapshot(apps: [], processes: [], sampledAt: .distantPast)

    func app(forPID pid: pid_t) -> AppUsage? {
        apps.first { $0.pid == pid }
    }

    func app(named name: String) -> AppUsage? {
        apps.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    func app(forWindow window: WindowSnapshot) -> AppUsage? {
        if let direct = app(forPID: window.pid) { return direct }
        return app(named: window.appName)
    }
}

enum MemoryFormat {
    /// 420M / 1.6G / 18K：短、可比较、不会在卡片里换行。
    static func compact(_ bytes: UInt64) -> String {
        let value = Double(bytes)
        if value >= 1_073_741_824 { return String(format: "%.1fG", value / 1_073_741_824) }
        if value >= 1_048_576 { return String(format: value >= 104_857_600 ? "%.0fM" : "%.1fM", value / 1_048_576) }
        if value >= 1024 { return String(format: "%.0fK", value / 1024) }
        return "\(bytes)B"
    }
}

/// 原生采样：libproc 的 proc_listallpids + proc_pid_rusage，不启动 ps、不读磁盘、
/// 不需要任何系统权限。只保留当前内存里的表，关闭面板即丢。
final class ProcessSampler {
    private var baseline: [pid_t: (cpuTime: UInt64, at: TimeInterval)] = [:]

    func reset() {
        baseline.removeAll()
    }

    private static func rusage(_ pid: pid_t) -> rusage_info_v4? {
        var info = rusage_info_v4()
        let result = proc_pid_rusage(pid, RUSAGE_INFO_V4, withUnsafeMutablePointer(to: &info) {
            UnsafeMutableRawPointer($0).assumingMemoryBound(to: rusage_info_t?.self)
        })
        return result == 0 ? info : nil
    }

    private static func processName(_ pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 256)
        let length = proc_name(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return "pid \(pid)" }
        return String(cString: buffer)
    }

    func sample(at now: TimeInterval = ProcessInfo.processInfo.systemUptime, limit: Int = 64) -> ProcessSnapshot {
        let running = NSWorkspace.shared.runningApplications.filter { !$0.isTerminated }
        var appByPID: [pid_t: NSRunningApplication] = [:]
        for app in running { appByPID[app.processIdentifier] = app }

        let count = proc_listallpids(nil, 0)
        var pids = [pid_t](repeating: 0, count: max(64, Int(count) + 64))
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        let limit = min(pids.count, max(0, Int(filled)))

        var next: [pid_t: (cpuTime: UInt64, at: TimeInterval)] = [:]
        var raw: [(pid: pid_t, name: String, cpu: Double, memory: UInt64)] = []
        raw.reserveCapacity(limit)
        for index in 0..<limit {
            let pid = pids[index]
            guard pid > 0, let info = Self.rusage(pid) else { continue }
            let total = info.ri_user_time &+ info.ri_system_time
            var cpu = 0.0
            if let old = baseline[pid] {
                let elapsed = now - old.at
                let delta = total >= old.cpuTime ? total - old.cpuTime : 0
                if elapsed > 0.05, elapsed < 30 { cpu = Double(delta) / 1_000_000_000 / elapsed * 100 }
            }
            next[pid] = (total, now)
            let memory = info.ri_phys_footprint
            guard memory > 0 || cpu > 0.05 else { continue }
            raw.append((pid, Self.processName(pid), min(1_600, max(0, cpu)), memory))
        }
        baseline = next

        var appMap: [String: AppUsage] = [:]
        var processes: [ProcessUsage] = []
        for item in raw {
            let app = appByPID[item.pid]
            let appName = app?.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let bundle = app?.bundleIdentifier
            let usage = ProcessUsage(pid: item.pid, name: item.name,
                                     appName: appName?.isEmpty == false ? appName : nil,
                                     bundleID: bundle, cpu: item.cpu, memoryBytes: item.memory)
            processes.append(usage)
            guard let app, let appName, !appName.isEmpty else { continue }
            let key = bundle ?? "app:\(appName)"
            if var existing = appMap[key] {
                appMap[key] = AppUsage(id: key, name: existing.name, pid: existing.pid,
                                       cpu: existing.cpu + item.cpu,
                                       memoryBytes: existing.memoryBytes + item.memory,
                                       processCount: existing.processCount + 1)
            } else {
                appMap[key] = AppUsage(id: key, name: appName, pid: app.processIdentifier,
                                       cpu: item.cpu, memoryBytes: item.memory, processCount: 1)
            }
        }
        processes.sort { a, b in
            if abs(a.cpu - b.cpu) > 0.05 { return a.cpu > b.cpu }
            if a.memoryBytes != b.memoryBytes { return a.memoryBytes > b.memoryBytes }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        let apps = appMap.values.sorted { a, b in
            if abs(a.cpu - b.cpu) > 0.05 { return a.cpu > b.cpu }
            if a.memoryBytes != b.memoryBytes { return a.memoryBytes > b.memoryBytes }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
        return ProcessSnapshot(apps: apps, processes: Array(processes.prefix(max(1, limit))), sampledAt: Date())
    }

    static func selfCheck() {
        let sampler = ProcessSampler()
        let first = sampler.sample(at: 100, limit: 4096)
        let own = getpid()
        precondition(first.processes.contains { $0.pid == own && $0.memoryBytes > 0 }, "own process must be sampled")
        let second = sampler.sample(at: 101, limit: 4096)
        precondition(second.processes.contains { $0.pid == own }, "baseline update must keep own process")
        precondition(second.apps.allSatisfy { $0.cpu >= 0 && $0.memoryBytes >= 0 && !$0.name.isEmpty })
        let ordered = zip(second.processes, second.processes.dropFirst()).allSatisfy { a, b in
            if abs(a.cpu - b.cpu) > 0.05 { return a.cpu >= b.cpu }
            if a.memoryBytes != b.memoryBytes { return a.memoryBytes >= b.memoryBytes }
            return a.name.localizedCaseInsensitiveCompare(b.name) != .orderedDescending
        }
        precondition(ordered, "process list must be sorted by CPU then memory")
        precondition(MemoryFormat.compact(1_073_741_824) == "1.0G")
        precondition(MemoryFormat.compact(440_401_920) == "420M")
        precondition(MemoryFormat.compact(2_048) == "2K")
        print("Process sampler checks passed: \(second.apps.count) apps, \(second.processes.count) processes, own footprint \(MemoryFormat.compact(first.processes.first { $0.pid == own }?.memoryBytes ?? 0))")
    }
}

enum ProcessPreview {
    static let snapshot: ProcessSnapshot = {
        let apps: [AppUsage] = [
            AppUsage(id: "com.apple.dt.Xcode", name: "Xcode", pid: 105, cpu: 32.4, memoryBytes: 2_576_980_378, processCount: 1),
            AppUsage(id: "com.apple.Safari", name: "Safari", pid: 102, cpu: 11.8, memoryBytes: 1_717_986_918, processCount: 1),
            AppUsage(id: "com.apple.Terminal", name: "终端", pid: 101, cpu: 6.2, memoryBytes: 432_013_312, processCount: 1),
            AppUsage(id: "com.tencent.xinWeChat", name: "微信", pid: 106, cpu: 2.4, memoryBytes: 859_832_320, processCount: 1),
            AppUsage(id: "com.apple.Notes", name: "备忘录", pid: 103, cpu: 0.4, memoryBytes: 195_035_136, processCount: 1),
            AppUsage(id: "com.apple.finder", name: "访达", pid: 104, cpu: 0.2, memoryBytes: 148_897_792, processCount: 1),
            AppUsage(id: "com.apple.Preview", name: "预览", pid: 107, cpu: 0.1, memoryBytes: 100_663_296, processCount: 1),
        ]
        let processes: [ProcessUsage] = [
            ProcessUsage(pid: 105, name: "Xcode", appName: "Xcode", bundleID: "com.apple.dt.Xcode", cpu: 24.6, memoryBytes: 1_966_163_558),
            ProcessUsage(pid: 1101, name: "swift-frontend", appName: nil, bundleID: nil, cpu: 18.2, memoryBytes: 1_288_490_189),
            ProcessUsage(pid: 1102, name: "SourceKitService", appName: nil, bundleID: nil, cpu: 12.1, memoryBytes: 912_261_120),
            ProcessUsage(pid: 216, name: "WindowServer", appName: nil, bundleID: nil, cpu: 9.4, memoryBytes: 817_889_280),
            ProcessUsage(pid: 102, name: "Safari", appName: "Safari", bundleID: "com.apple.Safari", cpu: 8.1, memoryBytes: 1_509_949_440),
            ProcessUsage(pid: 106, name: "微信", appName: "微信", bundleID: "com.tencent.xinWeChat", cpu: 2.0, memoryBytes: 796_917_760),
            ProcessUsage(pid: 101, name: "zsh", appName: nil, bundleID: nil, cpu: 1.4, memoryBytes: 33_554_432),
            ProcessUsage(pid: 317, name: "mds_stores", appName: nil, bundleID: nil, cpu: 1.1, memoryBytes: 220_200_960),
            ProcessUsage(pid: 512, name: "ControlCenter", appName: nil, bundleID: nil, cpu: 0.7, memoryBytes: 100_663_296),
            ProcessUsage(pid: 661, name: "coreaudiod", appName: nil, bundleID: nil, cpu: 0.3, memoryBytes: 41_943_040),
            ProcessUsage(pid: 103, name: "Notes", appName: "备忘录", bundleID: "com.apple.Notes", cpu: 0.4, memoryBytes: 195_035_136),
            ProcessUsage(pid: 104, name: "Finder", appName: "访达", bundleID: "com.apple.finder", cpu: 0.2, memoryBytes: 148_897_792),
        ]
        return ProcessSnapshot(apps: apps, processes: processes, sampledAt: Date())
    }()

    static let windows: [WindowSnapshot] = {
        let specs: [(pid: pid_t, app: String, title: String, frame: CGRect, minimized: Bool, front: Bool)] = [
            (105, "Xcode", "caiyu-mac — CommandCenter.swift", CGRect(x: 120, y: 60, width: 1180, height: 760), false, true),
            (102, "Safari", "AltTab · 窗口切换的设计参考", CGRect(x: 380, y: 120, width: 1040, height: 700), false, false),
            (101, "终端", "build.sh — 编译与自检", CGRect(x: 80, y: 240, width: 820, height: 500), false, false),
            (106, "微信", "设计评审群", CGRect(x: 1020, y: 200, width: 520, height: 620), false, false),
            (103, "备忘录", "第 20 轮迭代清单", CGRect(x: 760, y: 420, width: 480, height: 360), false, false),
            (104, "访达", "caiyu-mac / screenshots", CGRect(x: 240, y: 100, width: 760, height: 520), true, false),
            (107, "预览", "day-fan.png", CGRect(x: 900, y: 360, width: 620, height: 440), false, false),
        ]
        return specs.enumerated().map { index, item in
            WindowSnapshot(element: AXUIElementCreateApplication(item.pid), pid: item.pid, appName: item.app,
                           title: item.title, frame: item.frame, minimized: item.minimized,
                           frontmostApp: item.front, order: index)
        }
    }()
}