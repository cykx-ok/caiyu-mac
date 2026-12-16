import AppKit
import CoreGraphics
import Foundation

// Codable normally ignores unknown fields. That would silently downgrade a newer
// archive the next time we save, even if the readable subset looks like v1.
private struct ActivityField: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

private extension Decoder {
    func activityFields<Key: CodingKey>(_ type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        let fields = try container(keyedBy: ActivityField.self)
        guard fields.allKeys.allSatisfy({ Key(stringValue: $0.stringValue) != nil }) else {
            throw CocoaError(.fileReadUnknown)
        }
        return try container(keyedBy: type)
    }
}

struct AppActivity: Codable, Identifiable {
    var id: String
    var name: String
    var seconds = 0
    var activations = 0

    static func foreground(_ app: NSRunningApplication?) -> AppActivity? {
        guard let app, let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier,
              !id.isEmpty, id.utf8.count <= 1024 else { return nil }
        let name = app.localizedName ?? id
        return AppActivity(id: id, name: name.isEmpty || name.utf8.count > 4096 ? id : name)
    }
}

struct DailyActivity: Codable, Identifiable {
    // A local hour can repeat when daylight saving time ends.
    static let hourLimit = 2 * 3600
    static let dayLimit = 26 * 3600
    static let eventLimit = 1_000_000
    static let byteLimit = Int.max / 32
    var id: Date
    var apps: [String: AppActivity] = [:]
    var activeSeconds = 0
    var idleSeconds = 0
    var screenWakes = 0
    var hourlyActive = Array(repeating: 0, count: 24)
    var downloaded = 0
    var uploaded = 0
    // nil means no valid paired samples, including legacy days with only byte totals.
    var peakDown: Double?
    var peakUp: Double?
    var disconnected = 0
    var offlineSeconds = 0

    init(day: Date) { id = Calendar.current.startOfDay(for: day) }

    var appRanking: [AppActivity] {
        apps.values.sorted {
            if $0.seconds != $1.seconds { return $0.seconds > $1.seconds }
            if $0.activations != $1.activations { return $0.activations > $1.activations }
            return $0.id < $1.id
        }
    }

}

extension Dictionary where Key == String, Value == AppActivity {
    func workSeconds(for ids: Set<String>) -> Int {
        values.reduce(0) { $0 + (ids.contains($1.id) ? $1.seconds : 0) }
    }
}

extension AppActivity {
    init(from decoder: Decoder) throws {
        let fields = try decoder.activityFields(CodingKeys.self)
        id = try fields.decode(String.self, forKey: .id)
        name = try fields.decode(String.self, forKey: .name)
        seconds = try fields.decode(Int.self, forKey: .seconds)
        activations = try fields.decode(Int.self, forKey: .activations)
        guard !id.isEmpty, id.utf8.count <= 1024, !name.isEmpty, name.utf8.count <= 4096,
              (0...DailyActivity.dayLimit).contains(seconds),
              (0...DailyActivity.eventLimit).contains(activations) else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }
}

extension DailyActivity {
    init(from decoder: Decoder) throws {
        let fields = try decoder.activityFields(CodingKeys.self)
        id = try fields.decode(Date.self, forKey: .id)
        apps = try fields.decode([String: AppActivity].self, forKey: .apps)
        activeSeconds = try fields.decode(Int.self, forKey: .activeSeconds)
        idleSeconds = try fields.decode(Int.self, forKey: .idleSeconds)
        screenWakes = try fields.decode(Int.self, forKey: .screenWakes)
        var hours = try fields.nestedUnkeyedContainer(forKey: .hourlyActive)
        guard hours.count == 24 else { throw CocoaError(.fileReadCorruptFile) }
        for index in hourlyActive.indices {
            let seconds = try hours.decode(Int.self)
            guard (0...Self.hourLimit).contains(seconds) else { throw CocoaError(.fileReadCorruptFile) }
            hourlyActive[index] = seconds
        }
        downloaded = try fields.decode(Int.self, forKey: .downloaded)
        uploaded = try fields.decode(Int.self, forKey: .uploaded)
        peakDown = try fields.decodeIfPresent(Double.self, forKey: .peakDown)
        peakUp = try fields.decodeIfPresent(Double.self, forKey: .peakUp)
        disconnected = try fields.decode(Int.self, forKey: .disconnected)
        offlineSeconds = try fields.decode(Int.self, forKey: .offlineSeconds)
        guard id > .distantPast, id < .distantFuture,
              (0...Self.dayLimit).contains(activeSeconds), hourlyActive.reduce(0, +) == activeSeconds,
              (0...(Self.dayLimit - activeSeconds)).contains(idleSeconds),
              (0...Self.dayLimit).contains(offlineSeconds),
              (0...Self.eventLimit).contains(screenWakes), (0...Self.eventLimit).contains(disconnected),
              (0...Self.byteLimit).contains(downloaded), (0...Self.byteLimit).contains(uploaded),
              (peakDown == nil) == (peakUp == nil),
              [peakDown, peakUp].compactMap({ $0 }).allSatisfy({ $0.isFinite && $0 >= 0 }),
              apps.allSatisfy({ $0.key == $0.value.id }),
              apps.values.reduce(0, { $0 + $1.seconds }) <= activeSeconds else {
            throw CocoaError(.fileReadCorruptFile)
        }
    }
}

struct NetworkSample: Identifiable {
    var id: Date
    var down: Double
    var up: Double
}

struct NetworkConnection: Equatable {
    var available = false
    var interface = "正在检测"

    var title: String {
        if interface == "正在检测" || interface == "未启用" { return interface }
        return available ? interface : "未连接"
    }
}

enum InsightTab: String, CaseIterable {
    case today = "今日", apps = "应用", network = "网络", device = "设备"
}

enum InsightRange: Int, CaseIterable {
    case today = 1, week = 7, month = 30
    var label: String { self == .today ? "今天" : "近 \(rawValue) 天" }
}

// A read-only view of local calendar days. Never write totals back as daily records.
struct InsightSummary {
    var apps: [String: AppActivity] = [:]
    var downloaded = 0
    var uploaded = 0
    var disconnected = 0
    var offlineSeconds = 0
    var peakDown: Double?
    var peakUp: Double?
    var hasTraffic: Bool { peakDown != nil || downloaded > 0 || uploaded > 0 }

    init(_ ledger: LocalActivityLedger, ending now: Date, range: InsightRange) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        for offset in 0..<range.rawValue {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today),
                  let day = ledger.days[date] else { continue }
            downloaded += day.downloaded
            uploaded += day.uploaded
            disconnected += day.disconnected
            offlineSeconds += day.offlineSeconds
            if let down = day.peakDown, let up = day.peakUp {
                peakDown = max(peakDown ?? 0, down)
                peakUp = max(peakUp ?? 0, up)
            }
            for item in day.apps.values {
                var total = apps[item.id] ?? AppActivity(id: item.id, name: item.name)
                total.seconds += item.seconds
                total.activations += item.activations
                apps[item.id] = total
            }
        }
    }

    func ranked(bySwitches: Bool) -> [AppActivity] {
        apps.values.sorted { a, b in
            if bySwitches && a.activations != b.activations { return a.activations > b.activations }
            if a.seconds != b.seconds { return a.seconds > b.seconds }
            if a.activations != b.activations { return a.activations > b.activations }
            return a.id < b.id
        }
    }
}

/// Foreground app durations and network totals stay in a dedicated local ledger.
/// It stores app names and bundle identifiers, never window titles, URLs, or content.
struct LocalActivityLedger: Codable {
    static let storage = "local.activity.v1"
    private let version = 1
    var days: [Date: DailyActivity] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let fields = try decoder.activityFields(CodingKeys.self)
        // Original v1 archives omitted the version. Never treat null or a
        // different version as legacy, and validate even days due for trimming.
        if fields.contains(.version), try fields.decode(Int.self, forKey: .version) != version {
            throw CocoaError(.fileReadUnknown)
        }
        var pairs = try fields.nestedUnkeyedContainer(forKey: .days)
        while !pairs.isAtEnd {
            let key = try pairs.decode(Date.self)
            let day = try pairs.decode(DailyActivity.self)
            guard day.id == key, days[key] == nil else { throw CocoaError(.fileReadCorruptFile) }
            days[key] = day
        }
    }

    func week(ending now: Date) -> [DailyActivity] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        return (0..<7).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: start) else { return nil }
            return days[date] ?? DailyActivity(day: date)
        }
    }

    mutating func recordActivation(id: String, name: String, now: Date = Date()) {
        guard !id.isEmpty, id.utf8.count <= 1024 else { return }
        var day = dayFor(now)
        var item = day.apps[id] ?? AppActivity(id: id, name: name)
        item.name = name.isEmpty || name.utf8.count > 4096 ? id : name
        item.activations = min(DailyActivity.eventLimit, item.activations + 1)
        day.apps[id] = item
        days[day.id] = day
        trim(now)
    }

    mutating func recordInterval(seconds: Int, app: NSRunningApplication?, idle: Bool, now: Date = Date()) {
        let amount = min(30, max(0, seconds))
        guard amount > 0 else { return }
        recordDuration(amount, app: AppActivity.foreground(app), appSeconds: amount, idle: idle, at: now)
        trim(now)
    }

    // The sampler can complete an app's fractional second on a different
    // tick from the device's. Trim only after all slices have been applied.
    fileprivate mutating func recordDuration(_ amount: Int, app: AppActivity?, appSeconds: Int,
                                             idle: Bool, at now: Date) {
        guard amount > 0 || (app != nil && appSeconds > 0) else { return }
        var day = dayFor(now)
        let remaining = DailyActivity.dayLimit - day.activeSeconds - day.idleSeconds
        guard remaining >= amount else { return }
        if idle {
            day.idleSeconds += amount
        } else {
            let hour = Calendar.current.component(.hour, from: now)
            guard day.hourlyActive[hour] + amount <= DailyActivity.hourLimit else { return }
            day.activeSeconds += amount
            day.hourlyActive[hour] += amount
            // An app may finish a whole second when the device doesn't.
            // Don't over-credit after rejecting a slice at an hour/day cap.
            if let app, appSeconds > 0,
               appSeconds <= amount || day.apps.values.reduce(0, { $0 + $1.seconds }) + appSeconds <= day.activeSeconds {
                var item = day.apps[app.id] ?? AppActivity(id: app.id, name: app.name)
                item.name = app.name
                item.seconds += appSeconds
                day.apps[app.id] = item
            }
        }
        days[day.id] = day
    }

    mutating func recordWake(now: Date = Date()) {
        var day = dayFor(now)
        day.screenWakes = min(DailyActivity.eventLimit, day.screenWakes + 1)
        days[day.id] = day
        trim(now)
    }

    @discardableResult
    mutating func recordNetwork(down: UInt64, up: UInt64, now: Date = Date(),
                                rates: (down: Double, up: Double)? = nil) -> Bool {
        guard down > 0 || up > 0 || rates != nil else { return false }
        var day = dayFor(now)
        if let rates, rates.down.isFinite, rates.up.isFinite, rates.down >= 0, rates.up >= 0 {
            if down == 0, up == 0, let peakDown = day.peakDown, let peakUp = day.peakUp,
               rates.down <= peakDown, rates.up <= peakUp { return false }
            day.peakDown = max(day.peakDown ?? 0, rates.down)
            day.peakUp = max(day.peakUp ?? 0, rates.up)
        }
        if down <= UInt64(DailyActivity.byteLimit - day.downloaded) { day.downloaded += Int(down) }
        if up <= UInt64(DailyActivity.byteLimit - day.uploaded) { day.uploaded += Int(up) }
        days[day.id] = day
        trim(now)
        return true
    }

    mutating func recordPath(available: Bool, elapsed: Int, changed: Bool, now: Date = Date(), trimAt: Date? = nil) {
        guard !available, elapsed > 0 || changed else { return }
        var day = dayFor(now)
        day.offlineSeconds = min(DailyActivity.dayLimit, day.offlineSeconds + min(15, max(0, elapsed)))
        if changed { day.disconnected = min(DailyActivity.eventLimit, day.disconnected + 1) }
        days[day.id] = day
        trim(trimAt ?? now)
    }

    mutating func clear() { days = [:] }

    func dayFor(_ date: Date) -> DailyActivity {
        let key = Calendar.current.startOfDay(for: date)
        return days[key] ?? DailyActivity(day: key)
    }

    mutating func trim(_ now: Date = Date()) {
        guard let earliest = Calendar.current.date(byAdding: .day, value: -29, to: Calendar.current.startOfDay(for: now)) else { return }
        days = days.filter { $0.key >= earliest && $0.key <= now }
    }
}

/// A sample describes the *next* foreground interval. Only aggregate seconds
/// go to disk; fractional seconds never migrate between apps or tracking runs.
struct ActivitySampler {
    private var previous: (time: Date, app: AppActivity?, idle: TimeInterval)?
    private var day: Date?
    private var activeFraction = 0.0
    private var idleFraction = 0.0
    private var appFractions: [String: Double] = [:]

    mutating func sample(at now: Date, app: AppActivity?, idleSeconds: TimeInterval,
                         into ledger: inout LocalActivityLedger) {
        let idle = idleSeconds.isFinite && idleSeconds >= 0 ? idleSeconds : .greatestFiniteMagnitude
        defer { previous = (now, app, idle) }
        guard let previous else { return }
        let elapsed = now.timeIntervalSince(previous.time)
        guard elapsed >= 0, elapsed <= 20 else {
            // Clock discontinuity or a missed sleep notification: don't guess.
            self = ActivitySampler()
            return
        }
        guard elapsed > 0 else { return }

        // If the last input was in this interval, the idle clock reset. Use
        // the old reading up to that input and count the tail as active.
        let input = idle < elapsed ? now.addingTimeInterval(-idle) : now
        let startIdle = idle < elapsed ? previous.idle : idle - elapsed
        let cutoff = min(input, previous.time.addingTimeInterval(max(0, 300 - startIdle)))
        add(from: previous.time, to: cutoff, app: previous.app, idle: false, into: &ledger)
        add(from: cutoff, to: input, app: nil, idle: true, into: &ledger)
        add(from: input, to: now, app: previous.app, idle: false, into: &ledger)
        ledger.trim(now)
    }

    private mutating func add(from start: Date, to end: Date, app: AppActivity?, idle: Bool,
                              into ledger: inout LocalActivityLedger) {
        let calendar = Calendar.current
        var cursor = start
        while cursor < end {
            let date = calendar.startOfDay(for: cursor)
            if date != day {
                day = date
                activeFraction = 0
                idleFraction = 0
                appFractions.removeAll()
            }
            let boundary = calendar.dateInterval(of: .hour, for: cursor)?.end ?? end
            let next = min(end, boundary)
            guard next > cursor else { return }
            let seconds = next.timeIntervalSince(cursor)
            let amount: Int
            var appSeconds = 0
            if idle {
                amount = Self.whole(seconds, remainder: &idleFraction)
            } else {
                amount = Self.whole(seconds, remainder: &activeFraction)
                if let app { appSeconds = Self.whole(seconds, remainder: &appFractions[app.id, default: 0]) }
            }
            ledger.recordDuration(amount, app: app, appSeconds: appSeconds, idle: idle, at: cursor)
            cursor = next
        }
    }

    private static func whole(_ seconds: Double, remainder: inout Double) -> Int {
        remainder += seconds
        let amount = Int(remainder)
        remainder -= Double(amount)
        return amount
    }
}

enum ActivityFormatting {
    static func duration(_ seconds: Int) -> String {
        if (1..<60).contains(seconds) { return "\(seconds) 秒" }
        let hours = max(0, seconds) / 3600
        let minutes = (max(0, seconds) % 3600) / 60
        if hours > 0 { return "\(hours) 小时 \(minutes) 分" }
        return "\(minutes) 分钟"
    }

    static func bytes(_ amount: Int) -> String {
        let value = Double(max(0, amount))
        if value < 1024 { return "\(Int(value)) B" }
        if value < 1_048_576 { return String(format: "%.1f KB", value / 1024) }
        if value < 1_073_741_824 { return String(format: "%.1f MB", value / 1_048_576) }
        return String(format: "%.2f GB", value / 1_073_741_824)
    }

    static func idleSeconds() -> TimeInterval {
        guard let anyInput = CGEventType(rawValue: UInt32.max) else { return .greatestFiniteMagnitude }
        let seconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        return seconds.isFinite && seconds >= 0 ? seconds : .greatestFiniteMagnitude
    }
}
