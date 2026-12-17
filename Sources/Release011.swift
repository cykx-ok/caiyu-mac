import AppKit
import SwiftUI

// MARK: - 0.11 提醒中心

struct AlertRules: Codable, Equatable {
    var cpuEnabled = true
    var cpuThreshold = 85.0
    var memoryEnabled = true
    var memoryThreshold = 90.0
    var diskEnabled = false
    var diskThreshold = 92.0
    var batteryLowEnabled = true
    var batteryLowThreshold = 20.0
    var batteryTempEnabled = true
    var batteryTempThreshold = 40.0
    var thermalEnabled = true
    var fanFallbackEnabled = true
    var cooldownSeconds = 300.0
    var quietEnabled = false
    var quietStartHour = 23
    var quietEndHour = 7

    static let storageKey = "caiyu.alerts.rules.v1"

    func allows(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard quietEnabled else { return true }
        let hour = calendar.component(.hour, from: date)
        if quietStartHour == quietEndHour { return false }
        if quietStartHour < quietEndHour { return !(hour >= quietStartHour && hour < quietEndHour) }
        return !(hour >= quietStartHour || hour < quietEndHour)
    }

    var quietSummary: String {
        String(format: "%02d:00–%02d:00", quietStartHour, quietEndHour)
    }
}

struct AlertEvent: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var kind: String
    var title: String
    var detail: String
    var severity: Int = 1
}

// MARK: - 0.11 电池养护

struct BatteryCarePlan: Codable, Equatable {
    var enabled = false
    var limit = 80
    var scheduled = false
    var scheduledHour = 23
    var scheduledMinute = 0
    var tempWarnEnabled = true
    var lowTemp = 10.0
    var highTemp = 38.0
    var lastAppliedDay = ""

    static let storageKey = "caiyu.battery.plan.v1"

    var scheduleSummary: String {
        String(format: "%02d:%02d", scheduledHour, scheduledMinute)
    }
}

struct BatteryHealthPoint: Codable, Equatable, Identifiable {
    var day: String
    var health: Double
    var cycles: Int
    var id: String { day }
}

// MARK: - 0.11 剪贴板

struct ClipboardSnippet: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var body: String
}

enum ClipboardPrivacy {
    /// 默认不记录这些密码 / 钥匙串类应用复制的内容。
    static let defaultExcludedBundles: Set<String> = [
        "com.1password.1password", "com.1password.1password7", "com.agilebits.onepassword",
        "com.bitwarden.desktop", "com.apple.Passwords", "com.apple.keychainaccess",
        "com.lastpass.LastPass", "com.dashlane.dashlane", "com.apple.SecurityAgent",
    ]

    static func containsSecret(_ text: String) -> Bool {
        let lower = text.lowercased()
        let markers = ["-----begin private key", "-----begin rsa private key", "passphrase:", "password=", "密码："]
        return markers.contains { lower.contains($0) } && text.utf8.count < 4096
    }
}

enum ScenarioPreset {
    case minimal, balanced, observatory
}

// MARK: - 0.11 菜单栏三分区

struct MenuBarPreset: Codable, Identifiable, Equatable {
    var name: String
    var hidden: [String]
    var alwaysHidden: [String]
    var id: String { name }
}

// MARK: - 0.11 窗口工作区

struct SavedWindowEntry: Codable, Equatable {
    var app: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var minimized: Bool

    var frame: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}

struct SavedWindowLayout: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var createdAt = Date()
    var windows: [SavedWindowEntry] = []
}

// MARK: - 0.11 风扇温控曲线

struct FanCurvePoint: Codable, Equatable, Identifiable {
    var id = UUID()
    var temp: Double
    var fraction: Double
}

struct FanCurveSettings: Codable, Equatable {
    var enabled = false
    var points: [FanCurvePoint] = [
        FanCurvePoint(temp: 40, fraction: 0.12),
        FanCurvePoint(temp: 55, fraction: 0.35),
        FanCurvePoint(temp: 70, fraction: 0.72),
        FanCurvePoint(temp: 85, fraction: 1.0),
    ]
    var linkToPower = false
    var acPreset = 2
    var dcPreset = 0

    static let storageKey = "caiyu.fan.curve.v1"

    func fraction(at temperature: Double) -> Double {
        let sorted = points.sorted { $0.temp < $1.temp }
        guard let first = sorted.first, let last = sorted.last else { return 0.35 }
        if temperature <= first.temp { return min(1, max(0, first.fraction)) }
        if temperature >= last.temp { return min(1, max(0, last.fraction)) }
        for (a, b) in zip(sorted, sorted.dropFirst()) where temperature >= a.temp && temperature <= b.temp {
            let span = max(0.001, b.temp - a.temp)
            let t = (temperature - a.temp) / span
            return min(1, max(0, a.fraction + (b.fraction - a.fraction) * t))
        }
        return 0.35
    }
}

struct FanLogEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var temperature: Double?
    var target: Int?
    var actual: Int?
    var message: String
}

// MARK: - 0.11 桌面组件场景

enum WidgetScenePreset: String, CaseIterable, Codable {
    case minimal, work, monitoring

    var title: String {
        switch self {
        case .minimal: return "极简"
        case .work: return "工作"
        case .monitoring: return "监控"
        }
    }

    var detail: String {
        switch self {
        case .minimal: return "只保留时钟"
        case .work: return "资源、时钟与电池"
        case .monitoring: return "全部监控卡片"
        }
    }

    var icon: String {
        switch self {
        case .minimal: return "circle.dashed"
        case .work: return "laptopcomputer"
        case .monitoring: return "waveform.path.ecg"
        }
    }

    var widgets: Set<WidgetKind> {
        switch self {
        case .minimal: return [.clock]
        case .work: return [.resources, .clock, .battery]
        case .monitoring: return Set(WidgetKind.allCases)
        }
    }
}

// MARK: - 0.11 设置备份与诊断

struct SettingsBackupPayload: Codable {
    var format = "caiyu-settings"
    var version = 1
    var createdAt = Date()
    var keys: [String]
    var plistBase64: String
}

enum SettingsBackupKeys {
    static let allowed: [String] = [
        "day", "float", "record", "activityTracking", "networkTracking", "networkAlerts",
        "menuBarNetwork", "caiyu.menuClickOverview", "caiyu.keyboard", "desktopWidgets.v3",
        MenuBarOrganizerKeys.enabled, MenuBarOrganizerKeys.hiddenApps, MenuBarOrganizerKeys.autoHide,
        MenuBarOrganizerKeys.startCollapsed, MenuBarOrganizerKeys.knownNames,
        "caiyu.menubar.alwaysHidden", "caiyu.menubar.order", "caiyu.menubar.pinned",
        "caiyu.menubar.presets", "caiyu.menubar.batteryPreset", "caiyu.menubar.crowding",
        "caiyu.menubar.compactStatus", "caiyu.menubar.networkStyle",
        "caiyu.ext.alert.rules", "caiyu.ext.battery.plan", FanCurveSettings.storageKey,
        "caiyu.clipboard.paused", "caiyu.clipboard.persist", "caiyu.clipboard.excluded",
        "caiyu.ext.clipboard.snippets", "caiyu.clipboard.pasteStack", "caiyu.ext.menubar.presets",
        "caiyu.efficiency.mode", "caiyu.efficiency.adaptive",
        "caiyu.widgets.scene", "caiyu.glanceBar", "caiyu.switcher.style",
        "caiyu.menubar.style", "caiyu.screenshot.autoOCR",
    ]

    static func capture(defaults: UserDefaults = .standard) -> SettingsBackupPayload? {
        var plist: [String: Any] = [:]
        for key in allowed {
            if let value = defaults.object(forKey: key) { plist[key] = value }
        }
        guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) else { return nil }
        return SettingsBackupPayload(keys: plist.keys.sorted(), plistBase64: data.base64EncodedString())
    }

    static func restore(_ payload: SettingsBackupPayload, defaults: UserDefaults = .standard) throws -> Int {
        guard payload.format == "caiyu-settings", payload.version <= 1,
              let data = Data(base64Encoded: payload.plistBase64),
              let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        var count = 0
        for (key, value) in plist where allowed.contains(key) {
            defaults.set(value, forKey: key)
            count += 1
        }
        return count
    }
}

struct DiagnosticReport: Codable {
    var generatedAt = Date()
    var appVersion: String
    var systemVersion: String
    var architecture: String
    var permissions: [String: String]
    var notes: [String]
    var status: [String: String]
}

enum DiagnosticBundle {
    /// 生成只含诊断摘要与 JSON 的 zip；不包含窗口标题、剪贴板正文或键位明细。
    static func make(model: Monitor) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-diagnostics-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var status: [String: String] = [:]
        status["cpu"] = model.usage.cpu.map { "\($0)%" } ?? "unknown"
        status["memory"] = model.usage.memory.map { "\($0)%" } ?? "unknown"
        status["disk"] = model.usage.disk.map { "\($0)%" } ?? "unknown"
        status["charge"] = model.power.charge
        status["batteryHealth"] = model.power.health
        status["fanCount"] = "\(model.fan.readings.count)"
        status["fanActual"] = model.fan.reading.map { "\($0.actual)" } ?? "unknown"
        status["network"] = model.networkConnection.title
        status["menuBarApps"] = "\(model.menuBarOrganizerApps.count)"
        var permissions: [String: String] = [:]
        for item in SystemPermission.allCases {
            permissions[item.title] = "\(model.permissions.state(for: item))"
        }
        let report = DiagnosticReport(
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            systemVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            architecture: ProcessInfo.processInfo.machineArchitecture,
            permissions: permissions,
            notes: [
                "本诊断包只包含本机运行摘要，不上传。",
                "不包含窗口标题、剪贴板正文、剪贴板来源和键位明细。",
                "温度与风扇安全判断请以系统与实机显示为准。",
            ],
            status: status
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(report).write(to: folder.appendingPathComponent("diagnostics.json"), options: .atomic)
        let text = """
        菜鱼 Mac 小助手诊断摘要
        Version: \(report.appVersion)
        macOS: \(report.systemVersion)
        CPU: \(status["cpu"] ?? "—") · Memory: \(status["memory"] ?? "—") · Disk: \(status["disk"] ?? "—")
        Battery: \(status["charge"] ?? "—") / \(status["batteryHealth"] ?? "—")
        Fan: \(status["fanActual"] ?? "—") RPM · Network: \(status["network"] ?? "—")
        """
        try text.write(to: folder.appendingPathComponent("summary.txt"), atomically: true, encoding: .utf8)
        let zip = FileManager.default.temporaryDirectory.appendingPathComponent("Caiyu-Diagnostics-\(Int(Date().timeIntervalSince1970)).zip")
        try? FileManager.default.removeItem(at: zip)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--norsrc", folder.path, zip.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0, FileManager.default.fileExists(atPath: zip.path) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return zip
    }
}

enum HistoryExport {
    static func make(model: Monitor) throws -> Data {
        struct Snapshot: Codable {
            var format = "caiyu-history"
            var version = 1
            var exportedAt = Date()
            var activity: LocalActivityLedger
            var keyboardTotal: Int
            var keyboardToday: Int
            var keyboardAppCounts: [String: Int]
            var alerts: [AlertEvent]
            var fanLog: [FanLogEntry]
            var batteryHealth: [BatteryHealthPoint]
        }
        var snapshot = model.activity
        snapshot.trim(model.activityDate)
        let appCounts = model.pond.log.days[Calendar.current.startOfDay(for: Date())]?.appCounts ?? [:]
        let value = Snapshot(activity: snapshot, keyboardTotal: model.pond.log.lifetime,
                             keyboardToday: model.pond.log.data(for: .today).total,
                             keyboardAppCounts: appCounts, alerts: model.alertLog,
                             fanLog: model.fan.diagnosticLog, batteryHealth: model.batteryHealthHistory)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(value)
    }
}

enum UpdateChecker {
    struct Result {
        var latest: String?
        var url: URL?
        var message: String
        var updateAvailable = false
    }

    static func check(current: String, completion: @escaping (Result) -> Void) {
        guard let url = URL(string: "https://api.github.com/repos/cykx-ok/caiyu-mac/releases/latest") else {
            completion(Result(latest: nil, url: nil, message: "无法构造更新检查地址。"))
            return
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Caiyu-Mac-Helper/\(current)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, _, error in
            let finish = { (result: Result) in DispatchQueue.main.async { completion(result) } }
            if let error { finish(Result(latest: nil, url: nil, message: "检查更新失败：\(error.localizedDescription)")); return }
            guard let data, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                finish(Result(latest: nil, url: nil, message: "未找到已发布版本。"))
                return
            }
            let latest = tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            let url = (json["html_url"] as? String).flatMap(URL.init(string:))
            let newer = latest.compare(current, options: .numeric) == .orderedDescending
            finish(Result(latest: latest, url: url, message: newer ? "发现新版本 v\(latest)" : "已是最新版本（v\(current)）", updateAvailable: newer))
        }.resume()
    }
}

private extension ProcessInfo {
    var machineArchitecture: String {
        var info = utsname()
        uname(&info)
        let mirror = Mirror(reflecting: info.machine)
        return mirror.children.reduce(into: "") { result, child in
            if let value = child.value as? Int8, value != 0 { result.append(Character(UnicodeScalar(UInt8(value)))) }
        }
    }
}