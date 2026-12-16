import AppKit
import SwiftUI

enum WidgetKind: String, CaseIterable, Codable, Hashable {
    case resources, network, battery, screen, clock

    var title: String {
        switch self {
        case .resources: return "系统资源"
        case .network: return "网络"
        case .battery: return "电池"
        case .screen: return "屏幕"
        case .clock: return "时钟"
        }
    }

    var detail: String {
        switch self {
        case .resources: return "CPU、内存、磁盘占用与负载提示"
        case .network: return "实时上下行网速与近 2 分钟趋势"
        case .battery: return "电量、电池净功率与充电器额定功率"
        case .screen: return "屏幕亮度、刷新率与今日活跃时长"
        case .clock: return "大号时间、日期问候与今日进度"
        }
    }

    var icon: String {
        switch self {
        case .resources: return "waveform.path.ecg"
        case .network: return "network"
        case .battery: return "battery.75"
        case .screen: return "display"
        case .clock: return "clock"
        }
    }

    var size: NSSize {
        switch self {
        case .resources: return NSSize(width: 356, height: 192)
        case .network: return NSSize(width: 356, height: 148)
        case .battery: return NSSize(width: 356, height: 148)
        case .screen: return NSSize(width: 356, height: 148)
        case .clock: return NSSize(width: 356, height: 124)
        }
    }

    /// Right column holds the system-monitoring cards; left column holds ambience cards.
    var column: Int { ["resources", "network", "battery"].contains(rawValue) ? 0 : 1 }
    var row: Int {
        switch self {
        case .resources, .screen: return 0
        case .network, .clock: return 1
        case .battery: return 2
        }
    }
}

struct WidgetSettings: Codable, Equatable {
    var enabled: Set<WidgetKind> = []
    var resourceFooter = true
    var networkUpload = true
    var batteryDetails = true
    var screenActivity = true
    var clockGreeting = true

    static let preview = WidgetSettings(enabled: [.resources, .network, .battery, .screen, .clock])
    static let freshInstall = WidgetSettings(enabled: [.resources, .network, .battery, .screen, .clock])

    mutating func add(_ kinds: [WidgetKind]) {
        for kind in kinds { enabled.insert(kind) }
    }
}

enum WidgetStore {
    static let storage = "desktopWidgets.v3"
    static let legacyV2 = "desktopWidgets.v2"
    static let framePrefix = "caiyu.widget.frame.v2."
    private static let legacyKeys = ["card", "clockWidget", "aquarium", "pondWidget"]
    private struct LegacyV2: Codable {
        var enabled: [String]
        var resourceFooter: Bool?
        var networkUpload: Bool?
        var batteryDetails: Bool?
        var screenActivity: Bool?
        var clockGreeting: Bool?
    }

    /// Loads v3, drops the retired desktop aquarium from 0.6's v2 archive
    /// while preserving remaining cards/options, or migrates the old v1 booleans.
    static func loadOrMigrate(_ defaults: UserDefaults) -> WidgetSettings {
        if let data = defaults.data(forKey: storage),
           let decoded = try? JSONDecoder().decode(WidgetSettings.self, from: data) {
            cleanRetired(defaults)
            return decoded
        }
        if let data = defaults.data(forKey: legacyV2) {
            if let legacy = try? JSONDecoder().decode(LegacyV2.self, from: data) {
                var result = WidgetSettings(enabled: Set(legacy.enabled.compactMap(WidgetKind.init(rawValue:))))
                if let value = legacy.resourceFooter { result.resourceFooter = value }
                if let value = legacy.networkUpload { result.networkUpload = value }
                if let value = legacy.batteryDetails { result.batteryDetails = value }
                if let value = legacy.screenActivity { result.screenActivity = value }
                if let value = legacy.clockGreeting { result.clockGreeting = value }
                save(result, to: defaults)
                return result
            }
        }
        let migrated = migrate(defaults)
        save(migrated, to: defaults)
        return migrated
    }

    private static func cleanRetired(_ defaults: UserDefaults) {
        defaults.set(false, forKey: "pondWidget")
        defaults.set(false, forKey: "aquarium")
    }

    static func migrate(_ defaults: UserDefaults) -> WidgetSettings {
        let hadLegacy = legacyKeys.contains { defaults.object(forKey: $0) != nil }
        var result = hadLegacy ? WidgetSettings(enabled: []) : WidgetSettings.freshInstall
        if hadLegacy {
            if defaults.object(forKey: "card") as? Bool ?? true { result.enabled.insert(.resources) }
            if defaults.object(forKey: "clockWidget") as? Bool ?? true { result.enabled.insert(.clock) }
        }
        // Keyboard statistics live in the keyboard log page; neither the old Pond
        // card nor the retired desktop aquarium can come back from legacy keys.
        cleanRetired(defaults)
        return result
    }

    static func save(_ settings: WidgetSettings, to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: storage) }
        cleanRetired(defaults)
    }

    static func storedFrame(for kind: WidgetKind, defaults: UserDefaults) -> CGRect? {
        if let raw = defaults.string(forKey: framePrefix + kind.rawValue) {
            let frame = NSRectFromString(raw)
            if frame.width > 20, frame.height > 20 { return frame }
        }
        return legacyFrame(for: kind, defaults: defaults)
    }

    static func saveFrame(_ frame: CGRect, for kind: WidgetKind, defaults: UserDefaults) {
        defaults.set(NSStringFromRect(frame), forKey: framePrefix + kind.rawValue)
    }

    private static func legacyFrame(for kind: WidgetKind, defaults: UserDefaults) -> CGRect? {
        let names: [WidgetKind: String] = [.resources: "CaiyuResources", .clock: "CaiyuClockWidget"]
        guard let name = names[kind], let raw = defaults.string(forKey: "NSWindow Frame \(name)") else { return nil }
        let parts = raw.split(separator: " ").compactMap { Double($0) }
        guard parts.count >= 4, parts[2] > 20, parts[3] > 20 else { return nil }
        return CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    }

    static func resetFrame(for kind: WidgetKind, in defaults: UserDefaults) {
        defaults.removeObject(forKey: framePrefix + kind.rawValue)
        let names: [WidgetKind: String] = [.resources: "CaiyuResources", .clock: "CaiyuClockWidget"]
        if let name = names[kind] { defaults.removeObject(forKey: "NSWindow Frame \(name)") }
    }

    static func resetFrames(in defaults: UserDefaults) {
        for kind in WidgetKind.allCases { defaults.removeObject(forKey: framePrefix + kind.rawValue) }
        for name in ["CaiyuResources", "CaiyuAquarium", "CaiyuClockWidget", "CaiyuPondWidget"] {
            defaults.removeObject(forKey: "NSWindow Frame \(name)")
        }
    }
}

struct WidgetTemplate: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let kinds: [WidgetKind]
}

enum WidgetTemplateCatalog {
    static let all: [WidgetTemplate] = [
        WidgetTemplate(id: "focus", title: "专注工作", detail: "系统资源 + 时钟，安静看负载和时间节奏", icon: "scope", kinds: [.resources, .clock]),
        WidgetTemplate(id: "mobile", title: "移动办公", detail: "电池 + 网络 + 时钟，随时知道还能撑多久", icon: "laptopcomputer", kinds: [.battery, .network, .clock]),
        WidgetTemplate(id: "monitor", title: "全面监控", detail: "资源、网络、电池、屏幕与时钟一屏掌握", icon: "gauge.with.needle", kinds: [.resources, .network, .battery, .screen, .clock]),
        WidgetTemplate(id: "minimal", title: "极简桌面", detail: "屏幕 + 时钟，给桌面留一点呼吸", icon: "sparkles", kinds: [.screen, .clock]),
    ]

    static func filtered(_ query: String) -> [WidgetTemplate] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return all }
        return all.filter { template in
            template.title.localizedCaseInsensitiveContains(term)
                || template.detail.localizedCaseInsensitiveContains(term)
                || template.kinds.contains { $0.title.localizedCaseInsensitiveContains(term) }
        }
    }
}

enum WidgetLayout {
    static let margin: CGFloat = 16
    static let spacing: CGFloat = 10
    static let snapThreshold: CGFloat = 22
    static let columns: [[WidgetKind]] = [[.resources, .network, .battery], [.screen, .clock]]

    static func defaultFrame(for kind: WidgetKind, in visible: CGRect) -> CGRect {
        let margin = max(4, min(self.margin, visible.width / 8))
        let col = kind.column
        let row = kind.row
        let x = visible.maxX - margin - kind.size.width - CGFloat(col) * (kind.size.width + spacing)
        var top = visible.maxY - margin
        for earlier in columns[col] where earlier.row < row {
            top -= earlier.size.height + spacing
        }
        let y = max(visible.minY + margin, top - kind.size.height)
        return CGRect(x: max(visible.minX + margin, x), y: y, width: kind.size.width, height: kind.size.height)
    }

    static func defaultFrames(for kinds: Set<WidgetKind>, in visible: CGRect) -> [WidgetKind: CGRect] {
        Dictionary(uniqueKeysWithValues: kinds.map { ($0, defaultFrame(for: $0, in: visible)) })
    }

    static func snap(_ frame: CGRect, into visible: CGRect, threshold: CGFloat = snapThreshold) -> CGRect {
        var result = frame
        if abs(frame.minX - visible.minX) <= threshold { result.origin.x = visible.minX }
        else if abs(frame.maxX - visible.maxX) <= threshold { result.origin.x = visible.maxX - frame.width }
        if abs(frame.maxY - visible.maxY) <= threshold { result.origin.y = visible.maxY - frame.height }
        else if abs(frame.minY - visible.minY) <= threshold { result.origin.y = visible.minY }
        let minX = visible.minX
        let maxX = max(minX, visible.maxX - result.width)
        let minY = visible.minY
        let maxY = max(minY, visible.maxY - result.height)
        result.origin.x = min(max(result.origin.x, minX), maxX)
        result.origin.y = min(max(result.origin.y, minY), maxY)
        return result
    }

    static func screen(for frame: CGRect, screens: [CGRect]) -> CGRect? {
        guard !screens.isEmpty else { return nil }
        let center = CGPoint(x: frame.midX, y: frame.midY)
        if let match = screens.first(where: { $0.contains(center) }) { return match }
        let best = screens.max { a, b in
            let ia = a.intersection(frame)
            let ib = b.intersection(frame)
            let aa = ia.isNull ? 0 : ia.width * ia.height
            let ab = ib.isNull ? 0 : ib.width * ib.height
            return aa < ab
        }
        return best ?? screens.first
    }

    /// Uses a stored frame while it is still on a connected display; otherwise
    /// returns the default slot on the nearest surviving display.
    static func restoredFrame(stored: CGRect?, for kind: WidgetKind, screens: [CGRect]) -> CGRect {
        guard let visible = screens.first else {
            return stored ?? CGRect(origin: .zero, size: kind.size)
        }
        guard let stored else { return defaultFrame(for: kind, in: visible) }
        let visiblePart = screens.contains { screen in
            let intersection = screen.intersection(stored)
            return !intersection.isNull && intersection.width >= 60 && intersection.height >= 30
        }
        if visiblePart { return snap(stored, into: screen(for: stored, screens: screens) ?? visible, threshold: 0) }
        let target = screen(for: stored, screens: screens) ?? visible
        return defaultFrame(for: kind, in: target)
    }
}

enum WidgetCenterCheck {
    @MainActor
    static func run() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 860)
        let resource = WidgetLayout.defaultFrame(for: .resources, in: visible)
        let network = WidgetLayout.defaultFrame(for: .network, in: visible)
        let battery = WidgetLayout.defaultFrame(for: .battery, in: visible)
        let screen = WidgetLayout.defaultFrame(for: .screen, in: visible)
        precondition(resource.maxX == visible.maxX - 16 && resource.maxY == visible.maxY - 16)
        precondition(network.maxY == resource.minY - 10 && battery.maxY == network.minY - 10)
        precondition(screen.minX < resource.minX && !resource.intersects(screen))
        let nearLeft = resource.offsetBy(dx: -(resource.minX - 8), dy: -(resource.minY - 8))
        let snappedLeft = WidgetLayout.snap(nearLeft, into: visible)
        precondition(snappedLeft.minX == visible.minX && snappedLeft.minY == visible.minY)
        let snappedRight = WidgetLayout.snap(resource, into: visible)
        precondition(snappedRight.maxX == visible.maxX && snappedRight.maxY == visible.maxY)
        let far = WidgetLayout.snap(CGRect(x: 5000, y: -3000, width: 356, height: 148), into: visible)
        precondition(far.maxX == visible.maxX && far.minY == visible.minY)
        let removedScreen = CGRect(x: 1700, y: 100, width: 356, height: 148)
        let recovered = WidgetLayout.restoredFrame(stored: removedScreen, for: .network, screens: [visible])
        precondition(recovered.minX >= visible.minX && recovered.maxX <= visible.maxX && recovered.minY >= visible.minY && recovered.maxY <= visible.maxY)
        let kept = WidgetLayout.restoredFrame(stored: network, for: .network, screens: [visible])
        precondition(kept == network)

        let suite = "io.github.cykx-ok.caiyu-mac.widget-check.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let fresh = WidgetStore.loadOrMigrate(defaults)
        precondition(fresh.enabled == [.resources, .network, .battery, .screen, .clock] && WidgetKind.allCases.count == 5)
        precondition(defaults.data(forKey: WidgetStore.storage) != nil && defaults.bool(forKey: "pondWidget") == false)
        WidgetStore.saveFrame(resource, for: .resources, defaults: defaults)
        let stored = WidgetStore.loadOrMigrate(defaults)
        precondition(stored == fresh && WidgetStore.storedFrame(for: .resources, defaults: defaults) == resource)
        WidgetStore.resetFrames(in: defaults)
        precondition(WidgetStore.storedFrame(for: .resources, defaults: defaults) == nil)
        defaults.removePersistentDomain(forName: suite)

        // 0.6's v2 archive may contain the retired aquarium; it is dropped while
        // remaining cards, options and positions survive.
        let legacyJSON = #"{"enabled":["resources","clock","aquarium"],"resourceFooter":false,"networkUpload":true,"batteryDetails":false,"screenActivity":true,"clockGreeting":false}"#
        defaults.set(Data(legacyJSON.utf8), forKey: WidgetStore.legacyV2)
        let fromV2 = WidgetStore.loadOrMigrate(defaults)
        precondition(fromV2.enabled == [.resources, .clock])
        precondition(!fromV2.resourceFooter && !fromV2.batteryDetails && !fromV2.clockGreeting)
        precondition(defaults.data(forKey: WidgetStore.storage) != nil)
        defaults.removePersistentDomain(forName: suite)

        // Upgrade with v1 booleans: both retired desk cards must stay gone.
        defaults.set(true, forKey: "card")
        defaults.set(true, forKey: "clockWidget")
        defaults.set(true, forKey: "aquarium")
        defaults.set(true, forKey: "pondWidget")
        let upgraded = WidgetStore.loadOrMigrate(defaults)
        precondition(upgraded.enabled == [.resources, .clock], "Legacy upgrade keeps chosen cards and does not auto-add new ones")
        precondition(defaults.bool(forKey: "pondWidget") == false && defaults.bool(forKey: "aquarium") == false)
        defaults.set(true, forKey: "aquarium")
        let reloaded = WidgetStore.loadOrMigrate(defaults)
        precondition(reloaded.enabled == [.resources, .clock])
        precondition(defaults.bool(forKey: "aquarium") == false)

        // Legacy all-off stays all-off.
        defaults.removePersistentDomain(forName: suite)
        defaults.set(false, forKey: "card")
        defaults.set(false, forKey: "clockWidget")
        defaults.set(false, forKey: "aquarium")
        let off = WidgetStore.loadOrMigrate(defaults)
        precondition(off.enabled.isEmpty)

        // Templates add without removing anything.
        var custom = WidgetSettings.preview
        custom.clockGreeting = false
        custom.networkUpload = false
        custom.enabled = [.clock, .screen]
        custom.add(WidgetTemplateCatalog.all.first { $0.id == "focus" }!.kinds)
        precondition(custom.enabled == [.clock, .screen, .resources])
        precondition(custom.clockGreeting == false && custom.networkUpload == false)
        precondition(WidgetTemplateCatalog.filtered("电池").contains { $0.id == "mobile" })
        precondition(WidgetTemplateCatalog.filtered("时钟").contains { $0.id == "minimal" })
        precondition(WidgetTemplateCatalog.filtered("no-such").isEmpty)

        let model = Monitor(preview: true)
        precondition(model.widgets.enabled == WidgetSettings.preview.enabled)
        model.setWidget(.network, false)
        precondition(!model.isWidgetOn(.network))
        model.setWidget(.network, true)
        model.applyTemplate(WidgetTemplateCatalog.all.first { $0.id == "minimal" }!)
        precondition(model.isWidgetOn(.screen) && model.isWidgetOn(.clock))
        print("Widget center checks passed: v2/v1 migration drops retired cards, fresh defaults, additive templates, snap/clamp/multi-screen")
    }
}
