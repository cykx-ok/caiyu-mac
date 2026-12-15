import AppKit
import Carbon

struct PondLog: Codable {
    struct Day: Codable {
        var counts: [Int: Int] = [:]
        var hours = Array(repeating: 0, count: 24)
        var shortcuts = 0
        var total: Int { counts.values.reduce(0, +) }

        init() {}

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            counts = try container.decodeIfPresent([Int: Int].self, forKey: .counts) ?? [:]
            hours = try container.decodeIfPresent([Int].self, forKey: .hours) ?? Array(repeating: 0, count: 24)
            shortcuts = try container.decodeIfPresent(Int.self, forKey: .shortcuts) ?? 0
        }

        mutating func merge(_ other: Day) {
            for (code, count) in other.counts { counts[code, default: 0] += count }
            for hour in hours.indices { hours[hour] += other.hours[hour] }
            shortcuts += other.shortcuts
        }
    }

    /// 不随 7 天窗口裁剪的累计统计：键位次数、时段、活跃天、连击与解锁时间。
    struct Career: Codable {
        var keys: [Int: Int] = [:]
        var hours = Array(repeating: 0, count: 24)
        var weekdays = Array(repeating: 0, count: 7)
        var activeDays = 0
        var lastDay: Date?
        var bestDay = 0
        var bestDayDate: Date?
        var streak = 0
        var bestStreak = 0
        var shortcuts = 0
        var achievements: [String: Date] = [:]
        var species: [String: Date] = [:]

        init() {}

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            keys = try container.decodeIfPresent([Int: Int].self, forKey: .keys) ?? [:]
            hours = try container.decodeIfPresent([Int].self, forKey: .hours) ?? Array(repeating: 0, count: 24)
            weekdays = try container.decodeIfPresent([Int].self, forKey: .weekdays) ?? Array(repeating: 0, count: 7)
            activeDays = try container.decodeIfPresent(Int.self, forKey: .activeDays) ?? 0
            lastDay = try container.decodeIfPresent(Date.self, forKey: .lastDay)
            bestDay = try container.decodeIfPresent(Int.self, forKey: .bestDay) ?? 0
            bestDayDate = try container.decodeIfPresent(Date.self, forKey: .bestDayDate)
            streak = try container.decodeIfPresent(Int.self, forKey: .streak) ?? 0
            bestStreak = try container.decodeIfPresent(Int.self, forKey: .bestStreak) ?? 0
            shortcuts = try container.decodeIfPresent(Int.self, forKey: .shortcuts) ?? 0
            achievements = try container.decodeIfPresent([String: Date].self, forKey: .achievements) ?? [:]
            species = try container.decodeIfPresent([String: Date].self, forKey: .species) ?? [:]
        }
    }

    enum Range { case today, week, lifetime }

    var days: [Date: Day] = [:]
    var lifetime = 0
    var career = Career()

    static let milestones = [0, 100, 500, 2000, 5000, 15000, 50000, 100000, 300000, 1000000]
    static let titles = ["泡泡鱼苗", "薄荷小鱼", "珊瑚探险家", "追浪飞鱼", "星光领航员", "深海大鱼", "月光鲸", "星海守护鲸", "远古巨鲸", "百万星海鲸"]
    static let zones = ["浅滩", "珊瑚礁", "海草林", "月光带", "星海"]

    var stage: Int { Self.milestones.lastIndex { lifetime >= $0 } ?? 0 }
    var next: Int? { Self.milestones.dropFirst(stage + 1).first }
    var progress: Double {
        guard let next else { return 1 }
        let start = Self.milestones[stage]
        return Double(lifetime - start) / Double(next - start)
    }
    var zone: String { Self.zones[min(stage / 2, Self.zones.count - 1)] }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        days = try container.decodeIfPresent([Date: Day].self, forKey: .days) ?? [:]
        lifetime = try container.decodeIfPresent(Int.self, forKey: .lifetime) ?? 0
        career = try container.decodeIfPresent(Career.self, forKey: .career) ?? Career()
    }

    mutating func trim(_ now: Date) {
        let today = Calendar.current.startOfDay(for: now)
        guard let earliest = Calendar.current.date(byAdding: .day, value: -6, to: today) else { return }
        days = days.filter { $0.key >= earliest && $0.key <= today }
    }

    mutating func add(_ code: Int, at now: Date, shortcut: Bool = false) {
        let date = Calendar.current.startOfDay(for: now)
        if days[date] == nil { trim(now) }
        var day = days[date] ?? Day()
        day.counts[code, default: 0] += 1
        let hour = Calendar.current.component(.hour, from: now)
        day.hours[hour] += 1
        if shortcut { day.shortcuts += 1 }
        days[date] = day
        lifetime += 1

        career.keys[code, default: 0] += 1
        career.hours[hour] += 1
        career.weekdays[Calendar.current.component(.weekday, from: now) - 1] += 1
        if shortcut { career.shortcuts += 1 }
        if career.lastDay != date {
            if let last = career.lastDay, Calendar.current.date(byAdding: .day, value: 1, to: last) == date {
                career.streak += 1
            } else {
                career.streak = 1
            }
            career.bestStreak = max(career.bestStreak, career.streak)
            career.activeDays += 1
            career.lastDay = date
        }
        if day.total > career.bestDay {
            career.bestDay = day.total
            career.bestDayDate = date
        }
        for item in Achievement.all where career.achievements[item.id] == nil && item.value(self) >= item.goal {
            career.achievements[item.id] = now
        }
        for item in Species.all where career.species[item.id] == nil && item.value(self) >= item.goal {
            career.species[item.id] = now
        }
    }

    func data(for range: Range, now: Date = Date()) -> Day {
        switch range {
        case .today: return days[Calendar.current.startOfDay(for: now)] ?? Day()
        case .week:
            var total = Day()
            for day in days.values { total.merge(day) }
            return total
        case .lifetime:
            var total = Day()
            total.counts = career.keys
            total.hours = career.hours
            total.shortcuts = career.shortcuts
            return total
        }
    }

    func habits(for range: Range, now: Date = Date()) -> Habits {
        Habits(day: data(for: range, now: now), career: range == .lifetime ? career : nil)
    }

    /// 恢复备份时合并：所有计数只增不减，解锁记录取较早日期，避免换机或重复导入丢数据。
    func merged(with other: PondLog) -> PondLog {
        var result = self
        for (date, day) in other.days {
            var current = result.days[date] ?? Day()
            for (code, count) in day.counts { current.counts[code] = max(current.counts[code] ?? 0, count) }
            for hour in current.hours.indices { current.hours[hour] = max(current.hours[hour], day.hours[hour]) }
            current.shortcuts = max(current.shortcuts, day.shortcuts)
            result.days[date] = current
        }
        result.lifetime = max(lifetime, other.lifetime)
        result.career.keys = career.keys.merging(other.career.keys) { max($0, $1) }
        for hour in result.career.hours.indices { result.career.hours[hour] = max(career.hours[hour], other.career.hours[hour]) }
        for day in result.career.weekdays.indices { result.career.weekdays[day] = max(career.weekdays[day], other.career.weekdays[day]) }
        result.career.activeDays = max(career.activeDays, other.career.activeDays)
        result.career.lastDay = [career.lastDay, other.career.lastDay].compactMap { $0 }.max()
        if other.career.bestDay > career.bestDay {
            result.career.bestDay = other.career.bestDay
            result.career.bestDayDate = other.career.bestDayDate
        }
        result.career.streak = max(career.streak, other.career.streak)
        result.career.bestStreak = max(career.bestStreak, other.career.bestStreak)
        result.career.shortcuts = max(career.shortcuts, other.career.shortcuts)
        result.career.achievements = career.achievements.merging(other.career.achievements) { min($0, $1) }
        result.career.species = career.species.merging(other.career.species) { min($0, $1) }
        result.trim(Date())
        return result
    }

    /// 演示与诊断用的模拟记录：三天、夜间也有敲击、带组合键，足以点亮大部分成就和鱼种。
    static func sample(now: Date = Date()) -> PondLog {
        var sample = PondLog()
        for offset in -2...0 {
            let date = Calendar.current.date(byAdding: .day, value: offset, to: now)!
            for hour in 0...23 {
                let time = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: date)!
                let weight = (hour < 6 ? 60 + hour * 20 : hour * 31 % 173) * 3
                for index in 0..<weight {
                    let code = [49, 0, 55, 49, 55, 36, 0, 49, 1, 5, 18, 51, 124, 55][index % 14]
                    sample.add(code, at: time, shortcut: code == 55 && index % 2 == 0)
                }
            }
        }
        return sample
    }
}

/// 把键位次数翻译成可读的键盘习惯：类别、左右手、行排、作息与风格。
struct Habits {
    var total = 0
    var groups: [String: Int] = [:]
    var rows: [String: Int] = [:]
    var left = 0
    var right = 0
    var distinct = 0
    var shortcuts = 0
    var shift = 0
    var hours = Array(repeating: 0, count: 24)
    var peakHour: Int?
    var activeDays = 0
    var streak = 0
    var bestDay = 0

    init(day: PondLog.Day, career: PondLog.Career?) {
        total = day.total
        shortcuts = day.shortcuts
        hours = day.hours
        if let peak = hours.max(), peak > 0 { peakHour = hours.firstIndex(of: peak) }
        if let career {
            activeDays = career.activeDays
            streak = career.streak
            bestDay = career.bestDay
        }
        for (code, count) in day.counts {
            groups[Pond.group(code), default: 0] += count
            if let row = Pond.row(code) { rows[row, default: 0] += count }
            switch Pond.hand(code) {
            case .left: left += count
            case .right: right += count
            case .both: break
            }
            if code == 56 || code == 60 { shift += count }
        }
        distinct = day.counts.count
    }

    func percent(_ value: Int) -> Double { total == 0 ? 0 : Double(value) / Double(total) * 100 }
    var correction: Double { percent(groups["删除"] ?? 0) }
    var shortcutRate: Double { percent(shortcuts) }
    var shiftRate: Double { percent(shift) }
    var coverage: Double { Double(distinct) / Double(Pond.names.count) }
    var night: Int { hours[0...4].reduce(0, +) }
    var morning: Int { hours[5...11].reduce(0, +) }
    var afternoon: Int { hours[12...17].reduce(0, +) }
    var evening: Int { hours[18...23].reduce(0, +) }

    var chronotype: String {
        guard total > 0 else { return "作息待观察" }
        let parts = [("晨型", morning), ("午后型", afternoon), ("夜型", evening), ("深夜型", night)]
        return parts.max { $0.1 < $1.1 }!.0
    }

    var hand: String {
        let both = left + right
        guard both >= 20 else { return "双手待观察" }
        let ratio = Double(left) / Double(both)
        return ratio < 0.42 ? "左手偏重" : ratio > 0.58 ? "右手偏重" : "双手均衡"
    }

    var row: String {
        let order = ["数字行", "上排", "中排", "下排"].map { ($0, rows[$0] ?? 0) }
        guard order.contains(where: { $0.1 > 0 }) else { return "行排待观察" }
        return order.max { $0.1 < $1.1 }!.0
    }

    var style: (title: String, detail: String) {
        guard total >= 50 else { return ("习惯画像酝酿中", "累计 50 次敲击后生成你的键盘风格") }
        let text = Double((groups["字母"] ?? 0) + (groups["空格"] ?? 0) + (groups["回车"] ?? 0)) / Double(total)
        let shortcut = Double(shortcuts) / Double(total)
        let delete = Double(groups["删除"] ?? 0) / Double(total)
        let navigation = Double((groups["方向键"] ?? 0) + (groups["翻页键"] ?? 0)) / Double(total)
        let digit = Double(groups["数字"] ?? 0) / Double(total)
        if shortcut >= 0.15 { return ("快捷键达人", String(format: "%.0f%% 的敲击带着 ⌘⌥⌃，很少离开键盘去碰鼠标", shortcut * 100)) }
        if delete >= 0.14 { return ("精雕细琢型", String(format: "每 100 次敲击修改 %.0f 次，喜欢反复打磨", delete * 100)) }
        if navigation >= 0.18 { return ("导航探索者", String(format: "方向与翻页键占 %.0f%%，在页面和代码之间穿梭", navigation * 100)) }
        if digit >= 0.3 { return ("数字猎手", String(format: "%.0f%% 是数字键，与表格和数据为伴", digit * 100)) }
        if text >= 0.6 { return ("文字创作者", String(format: "%.0f%% 是字母、空格和回车，以书写为主", text * 100)) }
        return ("均衡全能型", "输入、快捷键和导航分布均匀，样样都来一点")
    }

    struct Part: Identifiable {
        let name: String
        let count: Int
        let share: Double
        let dark: Int
        let light: Int
        var id: String { name }
    }

    var parts: [Part] {
        func part(_ name: String, _ value: Int, _ dark: Int, _ light: Int) -> Part {
            Part(name: name, count: value, share: total == 0 ? 0 : Double(value) / Double(total), dark: dark, light: light)
        }
        return [
            part("文字", (groups["字母"] ?? 0) + (groups["空格"] ?? 0) + (groups["回车"] ?? 0), 0x83EDDA, 0x096F80),
            part("符号", (groups["符号"] ?? 0) + (groups["Tab"] ?? 0), 0x9EF6D7, 0x2E8F7A),
            part("数字", groups["数字"] ?? 0, 0x91B6FF, 0x4164AD),
            part("修饰键", groups["修饰键"] ?? 0, 0x62BDD9, 0x318AB4),
            part("导航", (groups["方向键"] ?? 0) + (groups["翻页键"] ?? 0), 0xFFBF8E, 0xED905E),
            part("删除", groups["删除"] ?? 0, 0xF0A0A0, 0xC9605F),
            part("功能键", (groups["功能键"] ?? 0) + (groups["数字键盘"] ?? 0), 0xB1BDDC, 0x536887),
        ]
    }
}

struct Achievement: Identifiable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let goal: Int
    let value: (PondLog) -> Int
}

struct Species: Identifiable {
    let id: String
    let name: String
    let hint: String
    let kind: FishGlyph.Kind
    let dark: Int
    let light: Int
    let fin: Int
    var spots = false
    let goal: Int
    let value: (PondLog) -> Int
}

extension PondLog {
    var enters: Int { (career.keys[36] ?? 0) + (career.keys[76] ?? 0) }
    var deletes: Int { (career.keys[51] ?? 0) + (career.keys[117] ?? 0) }
    var arrows: Int { [123, 124, 125, 126].reduce(0) { $0 + (career.keys[$1] ?? 0) } }
    var digits: Int { (18...29).reduce(0) { $0 + (career.keys[$1] ?? 0) } }
    var symbols: Int {
        career.keys.reduce(0) { $0 + (Pond.group($1.key) == "符号" ? $1.value : 0) }
    }
    var functions: Int { career.keys.reduce(0) { $0 + (Pond.group($1.key) == "功能键" ? $1.value : 0) } }
    var leftCount: Int { career.keys.reduce(0) { $0 + (Pond.hand($1.key) == .left ? $1.value : 0) } }
    var rightCount: Int { career.keys.reduce(0) { $0 + (Pond.hand($1.key) == .right ? $1.value : 0) } }
    var nightCount: Int { career.hours[0...4].reduce(0, +) }
    var morningCount: Int { career.hours[5...11].reduce(0, +) }
    var weekdayCoverage: Int { career.weekdays.filter { $0 > 0 }.count }
}

extension Achievement {
    static let all: [Achievement] = [
        Achievement(id: "first", title: "初次下水", detail: "累计敲击 1 次", icon: "drop.fill", goal: 1) { $0.lifetime },
        Achievement(id: "hundred", title: "百发百中", detail: "累计敲击 100 次", icon: "sparkles", goal: 100) { $0.lifetime },
        Achievement(id: "thousand", title: "千锤百炼", detail: "累计敲击 1,000 次", icon: "flame.fill", goal: 1000) { $0.lifetime },
        Achievement(id: "tenk", title: "万次敲击", detail: "累计敲击 10,000 次", icon: "star.fill", goal: 10000) { $0.lifetime },
        Achievement(id: "hundredk", title: "十万次远航", detail: "累计敲击 100,000 次", icon: "flag.checkered", goal: 100000) { $0.lifetime },
        Achievement(id: "million", title: "百万次进化", detail: "累计敲击 1,000,000 次", icon: "crown.fill", goal: 1000000) { $0.lifetime },
        Achievement(id: "shortcuts", title: "快捷键大师", detail: "⌘⌥⌃ 组合键累计 500 次", icon: "bolt.fill", goal: 500) { $0.career.shortcuts },
        Achievement(id: "night", title: "深夜码农", detail: "0–5 点累计敲击 1,000 次", icon: "moon.stars.fill", goal: 1000) { $0.nightCount },
        Achievement(id: "lark", title: "早起的鱼", detail: "5–11 点累计敲击 1,000 次", icon: "sunrise.fill", goal: 1000) { $0.morningCount },
        Achievement(id: "enter", title: "回车不回头", detail: "回车累计 2,000 次", icon: "arrow.turn.down.right", goal: 2000) { $0.enters },
        Achievement(id: "erase", title: "橡皮鱼", detail: "删除键累计 2,000 次", icon: "eraser.fill", goal: 2000) { $0.deletes },
        Achievement(id: "arrows", title: "方向感", detail: "方向键累计 2,000 次", icon: "location.north.line", goal: 2000) { $0.arrows },
        Achievement(id: "allkey", title: "全键盘", detail: "用过 80 个不同键位", icon: "keyboard", goal: 80) { $0.career.keys.count },
        Achievement(id: "streak", title: "七日连击", detail: "连续 7 天有敲击", icon: "calendar.badge.checkmark", goal: 7) { $0.career.bestStreak },
        Achievement(id: "bothhands", title: "左右开弓", detail: "左右手各累计 1,000 次", icon: "hands.sparkles", goal: 1000) { min($0.leftCount, $0.rightCount) },
        Achievement(id: "bestday", title: "单日千击", detail: "单日敲击 1,000 次", icon: "bolt.horizontal.fill", goal: 1000) { $0.career.bestDay },
        Achievement(id: "week", title: "全周无休", detail: "七个星期几都敲过", icon: "calendar", goal: 7) { $0.weekdayCoverage },
    ]
}

extension Species {
    static let all: [Species] = [
        Species(id: "fry", name: "泡泡鱼苗", hint: "开启统计即解锁", kind: .fish, dark: 0x9EF6D7, light: 0x4BD2B8, fin: 0x62BDD9, goal: 1) { $0.lifetime },
        Species(id: "space", name: "空格鳐", hint: "空格累计 5,000 次", kind: .ray, dark: 0x9EF6D7, light: 0x3FC4B0, fin: 0x62BDD9, goal: 5000) { $0.career.keys[49] ?? 0 },
        Species(id: "enter", name: "回车旗鱼", hint: "回车累计 3,000 次", kind: .fish, dark: 0x91B6FF, light: 0x4164AD, fin: 0x62BDD9, goal: 3000) { $0.enters },
        Species(id: "erase", name: "退格龟", hint: "删除累计 3,000 次", kind: .whale, dark: 0x8FE3A3, light: 0x3FA98F, fin: 0x62BDD9, goal: 3000) { $0.deletes },
        Species(id: "shortcut", name: "快捷飞鱼", hint: "组合键累计 1,000 次", kind: .fish, dark: 0xFFBF8E, light: 0xED905E, fin: 0xF08A5B, spots: true, goal: 1000) { $0.career.shortcuts },
        Species(id: "night", name: "夜光水母", hint: "0–5 点累计 500 次", kind: .jelly, dark: 0xC9B6FF, light: 0x8E7BD6, fin: 0x9EF6D7, goal: 500) { $0.nightCount },
        Species(id: "lark", name: "晨曦小丑鱼", hint: "5–11 点累计 1,000 次", kind: .fish, dark: 0xFFB199, light: 0xE8785B, fin: 0xFFBF8E, spots: true, goal: 1000) { $0.morningCount },
        Species(id: "arrow", name: "方向箭鱼", hint: "方向键累计 2,000 次", kind: .fish, dark: 0xBDEBFF, light: 0x318AB4, fin: 0x62BDD9, goal: 2000) { $0.arrows },
        Species(id: "digit", name: "数字海马", hint: "数字键累计 5,000 次", kind: .fish, dark: 0xF7D77A, light: 0xC99A2E, fin: 0xE0B85A, spots: true, goal: 5000) { $0.digits },
        Species(id: "symbol", name: "符号刺豚", hint: "符号键累计 3,000 次", kind: .fish, dark: 0xF4B6C8, light: 0xC96A8A, fin: 0xFF9FB8, spots: true, goal: 3000) { $0.symbols },
        Species(id: "function", name: "灯笼鱼", hint: "F1–F12 与 Esc 累计 1,000 次", kind: .fish, dark: 0xA6F0C8, light: 0x2E9C86, fin: 0x4BD2B8, goal: 1000) { $0.functions },
        Species(id: "allkey", name: "键盘章鱼", hint: "用过 90 个不同键位", kind: .jelly, dark: 0xF4B6C8, light: 0xC96A8A, fin: 0xFF9FB8, goal: 90) { $0.career.keys.count },
        Species(id: "streak", name: "连击海豚", hint: "连续 7 天有敲击", kind: .fish, dark: 0x9CD3FF, light: 0x5FA8E8, fin: 0x62BDD9, goal: 7) { $0.career.bestStreak },
        Species(id: "million", name: "百万星海鲸", hint: "累计 1,000,000 次", kind: .whale, dark: 0xDCE2F7, light: 0x9EF6D7, fin: 0x9EF6D7, goal: 1000000) { $0.lifetime },
    ]
}

final class Pond: ObservableObject {
    private static let storage = "caiyu.pond.v1"
    private static let autoKey = "caiyu.pond.auto"
    private let defaults: UserDefaults?
    private var global: Any?
    private var local: Any?
    private var dirty = false
    private var today = Calendar.current.startOfDay(for: Date())
    @Published private(set) var log = PondLog()
    @Published private(set) var enabled = false
    @Published var needsPermission = false
    @Published private(set) var news: [String] = []

    init(preview: Bool = ["--check", "--demo"].contains(where: CommandLine.arguments.contains)) {
        defaults = preview ? nil : .standard
        if let data = defaults?.data(forKey: Self.storage), let saved = try? JSONDecoder().decode(PondLog.self, from: data) {
            log = saved
            log.trim(Date())
            dirty = true
        }
        guard !preview else { return }
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.save() }
    }

    func save() {
        let date = Calendar.current.startOfDay(for: Date())
        if today != date {
            today = date
            log.trim(date)
            dirty = true
        }
        guard dirty, let defaults, let data = try? JSONEncoder().encode(log) else { return }
        defaults.set(data, forKey: Self.storage)
        dirty = false
    }

    func reset() {
        pause()
        log = PondLog()
        news = []
        defaults?.removeObject(forKey: Self.storage)
        dirty = false
    }

    func preview(_ sample: PondLog) {
        guard defaults == nil else { return }
        log = sample
    }

    /// 导出一份不含输入内容的统计备份，默认放桌面。
    func exportBackup() throws -> URL {
        let data = try JSONEncoder().encode(log)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/菜鱼鱼塘备份-\(formatter.string(from: Date())).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    /// 导入备份并与现有记录合并，只增不减。
    func restoreBackup(from url: URL) throws {
        let saved = try JSONDecoder().decode(PondLog.self, from: try Data(contentsOf: url))
        log = log.merged(with: saved)
        dirty = true
        save()
    }

    /// 上次是用户自己开启的统计，且系统已授权，启动时直接续上；不主动弹系统授权。
    func resume() {
        guard defaults?.bool(forKey: Self.autoKey) == true, !enabled else { return }
        guard CGPreflightListenEventAccess() else { needsPermission = true; return }
        start()
    }

    func start() {
        guard !enabled, defaults != nil else { return }
        guard CGPreflightListenEventAccess() || CGRequestListenEventAccess() else { needsPermission = true; return }
        let mask: NSEvent.EventTypeMask = [.keyDown, .flagsChanged]
        global = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in self?.count(event) }
        local = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in self?.count(event); return event }
        guard global != nil, local != nil else { pause(); needsPermission = true; return }
        needsPermission = false
        enabled = true
        defaults?.set(true, forKey: Self.autoKey)
    }

    func pause() {
        enabled = false
        defaults?.set(false, forKey: Self.autoKey)
        if let global { NSEvent.removeMonitor(global) }
        if let local { NSEvent.removeMonitor(local) }
        global = nil
        local = nil
        save()
    }

    private func count(_ event: NSEvent) {
        guard enabled, !IsSecureEventInputEnabled() else { return }
        let code = Int(event.keyCode)
        let shortcut = event.type == .keyDown && !event.modifierFlags.intersection([.command, .option, .control]).isEmpty
        if event.type == .flagsChanged {
            if code != 57 {
                guard let mask = Self.modifiers[code], event.modifierFlags.rawValue & mask != 0 else { return }
            }
        } else if event.isARepeat { return }
        let achievements = log.career.achievements.keys
        let species = log.career.species.keys
        log.add(code, at: Date(), shortcut: shortcut && event.type == .keyDown)
        dirty = true
        let freshAchievement = Achievement.all.first { log.career.achievements[$0.id] != nil && !achievements.contains($0.id) }?.title
        let freshSpecies = Species.all.first { log.career.species[$0.id] != nil && !species.contains($0.id) }?.name
        guard let title = freshAchievement ?? freshSpecies else { return }
        news.append("解锁 · \(title)")
        if news.count > 2 { news.removeFirst(news.count - 2) }
    }

    private static let modifiers: [Int: UInt] = [54:16, 55:8, 56:2, 58:32, 59:1, 60:4, 61:64, 62:8192, 63:NSEvent.ModifierFlags.function.rawValue]
    static let names: [Int: String] = {
        let basic = "A S D F H G Z X C V § B Q W E R Y T 1 2 3 4 6 5 = 9 7 - 8 0 ] O U [ I P 回车 L J ' K ; \\ , / N M . Tab 空格 ` 删除".split(separator: " ")
        var names = Dictionary(uniqueKeysWithValues: basic.enumerated().map { ($0.offset, String($0.element)) })
        names.merge([53:"Esc",54:"右 ⌘",55:"左 ⌘",56:"左 ⇧",57:"Caps",58:"左 ⌥",59:"左 ⌃",60:"右 ⇧",61:"右 ⌥",62:"右 ⌃",63:"Fn",76:"数字回车",115:"Home",116:"PgUp",117:"Del",119:"End",121:"PgDn",123:"←",124:"→",125:"↓",126:"↑"]) { _, new in new }
        for (index, code) in [122,120,99,118,96,97,98,100,101,109,103,111,105,107,113,106,64,79,80,90].enumerated() { names[code] = "F\(index + 1)" }
        for (index, code) in [82,83,84,85,86,87,88,89,91,92].enumerated() { names[code] = "数字 \(index)" }
        return names
    }()

    /// 外接 Windows 键盘时，同一组键位码按 Win / Alt / Ctrl / Shift 叫。
    static var windowsKeyboard: Bool = UserDefaults.standard.string(forKey: "caiyu.keyboard") == "win" {
        didSet { UserDefaults.standard.set(windowsKeyboard ? "win" : "mac", forKey: "caiyu.keyboard") }
    }
    private static let windowsNames: [Int: String] = [54: "右 Win", 55: "左 Win", 56: "左 Shift", 60: "右 Shift", 58: "左 Alt", 61: "右 Alt", 59: "左 Ctrl", 62: "右 Ctrl", 63: "Fn", 57: "Caps", 51: "退格", 117: "Del"]

    static func name(_ code: Int) -> String {
        if windowsKeyboard, let label = windowsNames[code] { return label }
        return names[code] ?? "键位 \(code)"
    }

    enum Hand { case left, right, both }
    private static let letterCodes: Set<Int> = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 31, 32, 34, 35, 37, 38, 40, 45, 46]
    private static let keypadCodes: Set<Int> = [65, 67, 69, 71, 75, 78, 81, 82, 83, 84, 85, 86, 87, 88, 89, 91, 92]
    private static let functionCodes: Set<Int> = [53, 96, 97, 98, 99, 100, 101, 103, 109, 111, 118, 120, 122]
    private static let leftCodes: Set<Int> = [0, 1, 2, 3, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 50, 48, 57, 56, 58, 59, 63]

    static func group(_ code: Int) -> String {
        if letterCodes.contains(code) { return "字母" }
        switch code {
        case 18...29: return "数字"
        case 49: return "空格"
        case 36, 76: return "回车"
        case 51, 117: return "删除"
        case 54...63: return "修饰键"
        case 123...126: return "方向键"
        case 115, 116, 119, 121: return "翻页键"
        case 48: return "Tab"
        default: return keypadCodes.contains(code) ? "数字键盘" : functionCodes.contains(code) ? "功能键" : "符号"
        }
    }

    static func row(_ code: Int) -> String? {
        switch code {
        case 18...29, 50: return "数字行"
        case 12...17, 31, 32, 34, 35, 33, 30, 42, 48: return "上排"
        case 0...5, 37...41, 57: return "中排"
        case 6...9, 11, 43...47, 56, 60: return "下排"
        default: return nil
        }
    }

    static func hand(_ code: Int) -> Hand {
        if code == 49 || code == 55 || code == 36 { return .both }
        return leftCodes.contains(code) ? .left : .right
    }
}
