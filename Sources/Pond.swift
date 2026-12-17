import AppKit
import Carbon
import CoreGraphics

struct PondLog: Codable {
    struct Day: Codable {
        var counts: [Int: Int] = [:]
        var hours = Array(repeating: 0, count: 24)
        var shortcuts = 0
        /// 0.11 按应用汇总的今日输入次数（只存 bundle id，不存标题或键位内容）。
        var appCounts: [String: Int] = [:]
        var total: Int { counts.values.reduce(0, +) }

        init() {}

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            counts = try container.decodeIfPresent([Int: Int].self, forKey: .counts) ?? [:]
            hours = try container.decodeIfPresent([Int].self, forKey: .hours) ?? Array(repeating: 0, count: 24)
            shortcuts = try container.decodeIfPresent(Int.self, forKey: .shortcuts) ?? 0
            appCounts = try container.decodeIfPresent([String: Int].self, forKey: .appCounts) ?? [:]
            guard hours.count == 24, PondLog.validBuckets(hours), PondLog.validCounter(shortcuts),
                  PondLog.validCounts(counts) else {
                throw DecodingError.dataCorruptedError(forKey: .counts, in: container, debugDescription: "键位或时段统计无效")
            }
        }

        mutating func merge(_ other: Day) {
            for (code, count) in other.counts { counts[code, default: 0] += count }
            for hour in hours.indices { hours[hour] += other.hours[hour] }
            shortcuts += other.shortcuts
            for (app, count) in other.appCounts { appCounts[app, default: 0] += count }
        }
    }

    /// 不随 7 天窗口裁剪的累计统计。旧版归档字段只用于解码兼容。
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
            guard hours.count == 24, weekdays.count == 7, PondLog.validBuckets(hours), PondLog.validBuckets(weekdays),
                  [activeDays, bestDay, streak, bestStreak, shortcuts].allSatisfy(PondLog.validCounter), PondLog.validCounts(keys) else {
                throw DecodingError.dataCorruptedError(forKey: .keys, in: container, debugDescription: "累计键位或时段统计无效")
            }
        }
    }

    enum Range: Int, CaseIterable {
        case today, week, lifetime

        var title: String {
            switch self {
            case .today: return "今日"
            case .week: return "近 7 天"
            case .lifetime: return "累计"
            }
        }
    }

    var days: [Date: Day] = [:]
    var lifetime = 0
    var career = Career()

    static let milestones = [0, 50, 200, 600, 1500, 3500, 7000, 14000, 28000, 50000]
    static let titles = ["初识键盘", "轻量输入", "渐入状态", "稳定输出", "熟练输入", "高频记录", "深度专注", "输入达人", "键盘行家", "万次记录"]
    static let zones = ["起步", "稳定", "熟练", "高频", "长期"]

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
        career = try container.decodeIfPresent(Career.self, forKey: .career) ?? Career()
        let careerTotal = career.keys.values.reduce(0, +)
        let recentTotal = days.values.reduce(0) { $0 + $1.total }
        lifetime = try container.decodeIfPresent(Int.self, forKey: .lifetime) ?? max(careerTotal, recentTotal)
        guard Self.validCounter(lifetime) else {
            throw DecodingError.dataCorruptedError(forKey: .lifetime, in: container, debugDescription: "累计次数无效")
        }
    }

    // 备份可来自旧版本；允许缺字段，但不接受会令索引或加总失效的字段。
    private static func validCounts(_ counts: [Int: Int]) -> Bool {
        counts.allSatisfy { UInt16(exactly: $0.key) != nil && validCounter($0.value) }
    }

    // 按单桶设上限，即便合并了两份键位不同的备份，最大 7 天、65,536 种物理码的加总也不会溢出。
    private static func validCounter(_ value: Int) -> Bool { (0...Int.max / 1_048_576).contains(value) }

    private static func validBuckets(_ counts: some Sequence<Int>) -> Bool {
        counts.allSatisfy(validCounter)
    }

    mutating func trim(_ now: Date) {
        let today = Calendar.current.startOfDay(for: now)
        guard let earliest = Calendar.current.date(byAdding: .day, value: -6, to: today) else { return }
        days = days.filter { $0.key >= earliest && $0.key <= today }
    }

    mutating func add(_ code: Int, at now: Date, shortcut: Bool = false, app: String? = nil) {
        let date = Calendar.current.startOfDay(for: now)
        if days[date] == nil { trim(now) }
        var day = days[date] ?? Day()
        day.counts[code, default: 0] += 1
        let hour = Calendar.current.component(.hour, from: now)
        day.hours[hour] += 1
        if shortcut { day.shortcuts += 1 }
        if let app { day.appCounts[app, default: 0] += 1 }
        days[date] = day
        lifetime += 1

        career.keys[code, default: 0] += 1
        career.hours[hour] += 1
        career.weekdays[Calendar.current.component(.weekday, from: now) - 1] += 1
        if shortcut { career.shortcuts += 1 }
        if career.lastDay != date {
            if career.lastDay.map({ $0 < date }) ?? true {
                career.activeDays += 1
                career.lastDay = date
                career.streak = 0
            }
        }
        if day.total > career.bestDay {
            career.bestDay = day.total
            career.bestDayDate = date
        }
        reconcileUnlocks(at: now)
    }

    /// 升级规则只补发新记录，已有 ID 与解锁时间始终保留。
    mutating func reconcileUnlocks(at now: Date) {
        for item in Achievement.all where career.achievements[item.id] == nil && item.value(self) >= item.goal {
            career.achievements[item.id] = now
        }
        for item in Species.all where career.species[item.id] == nil && item.value(self) >= item.goal {
            career.species[item.id] = now
        }
    }

    func data(for range: Range, now: Date = Date(), calendar: Calendar = .current) -> Day {
        switch range {
        case .today: return days[calendar.startOfDay(for: now)] ?? Day()
        case .week:
            let today = calendar.startOfDay(for: now)
            var total = Day()
            for offset in -6...0 {
                guard let date = calendar.date(byAdding: .day, value: offset, to: today), let day = days[date] else { continue }
                total.merge(day)
            }
            return total
        case .lifetime:
            var total = Day()
            total.counts = career.keys
            total.hours = career.hours
            total.shortcuts = career.shortcuts
            return total
        }
    }

    func habits(for range: Range, now: Date = Date(), calendar: Calendar = .current) -> Habits {
        Habits(day: data(for: range, now: now, calendar: calendar), career: range == .lifetime ? career : nil)
    }

    /// 恢复备份时合并：所有计数只增不减，解锁记录取较早日期，避免换机或重复导入丢数据。
    func merged(with other: PondLog, now: Date = Date()) -> PondLog {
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
        if let lastDay = result.career.lastDay {
            let currentStreak = career.lastDay == lastDay ? career.streak : 0
            let importedStreak = other.career.lastDay == lastDay ? other.career.streak : 0
            result.career.streak = max(currentStreak, importedStreak)
        }
        result.career.bestStreak = max(career.bestStreak, other.career.bestStreak, career.streak, other.career.streak)
        result.career.shortcuts = max(career.shortcuts, other.career.shortcuts)
        result.career.achievements = career.achievements.merging(other.career.achievements) { min($0, $1) }
        result.career.species = career.species.merging(other.career.species) { min($0, $1) }
        result.trim(now)
        result.reconcileUnlocks(at: now)
        return result
    }

    /// 演示与诊断用的模拟记录：三天、夜间也有敲击、带组合键，足以点亮大部分成就和里程碑。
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

    /// 工作台示例有缺档、左右修饰键和布局外键位。只生成到给定时刻，不写入真实存档。
    static func workspaceSample(now: Date = Date()) -> PondLog {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var example = PondLog()
        let palette = [49, 0, 55, 54, 49, 36, 0, 49, 1, 5, 18, 51, 124, 125, 126, 82, 35, 13]
        for (offset, weight) in [(-6, 85), (-4, 62), (-3, 118), (-1, 95), (0, 108)] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            for hour in 0..<24 {
                guard let time = calendar.date(byAdding: .hour, value: hour, to: day), time <= now,
                      calendar.isDate(time, inSameDayAs: day) else { continue }
                let quantity = hour < 5 ? weight / 5 : weight + hour * 11 % 90
                for index in 0..<quantity {
                    let code = palette[(index + hour) % palette.count]
                    example.add(code, at: time, shortcut: index.isMultiple(of: 9))
                }
            }
        }
        return example
    }
}

/// 只描述已记录的键区、类别和时段，不从键位反推用户实际用哪只手。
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
    var bestDay = 0

    init(day: PondLog.Day, career: PondLog.Career?) {
        total = day.total
        shortcuts = day.shortcuts
        hours = day.hours
        if let peak = hours.max(), peak > 0 { peakHour = hours.firstIndex(of: peak) }
        if let career {
            activeDays = career.activeDays
            bestDay = career.bestDay
        }
        for (code, count) in day.counts where count > 0 {
            groups[Pond.keyCategory(code), default: 0] += count
            if let row = Pond.row(code) { rows[row, default: 0] += count }
            switch Pond.keyZone(code) {
            case .left: left += count
            case .right: right += count
            case .both: break
            }
            if code == 56 || code == 60 { shift += count }
        }
        distinct = day.counts.filter { $0.value > 0 && Pond.names[$0.key] != nil }.count
    }

    func percent(_ value: Int) -> Double { total == 0 ? 0 : Double(value) / Double(total) * 100 }
    var deleteRate: Double { percent(groups["删除"] ?? 0) }
    var shortcutRate: Double { percent(shortcuts) }
    var shiftRate: Double { percent(shift) }
    var coverage: Double { Double(distinct) / Double(Pond.names.count) }
    var night: Int { hours[0...4].reduce(0, +) }
    var morning: Int { hours[5...11].reduce(0, +) }
    var afternoon: Int { hours[12...17].reduce(0, +) }
    var evening: Int { hours[18...23].reduce(0, +) }

    var chronotype: String {
        let parts = [("上午记录最多", morning), ("午后记录最多", afternoon), ("晚间记录最多", evening), ("凌晨记录最多", night)]
        guard let peak = parts.map(\.1).max(), peak > 0 else { return "没有时段记录" }
        let leaders = parts.filter { $0.1 == peak }
        return leaders.count == 1 ? leaders[0].0 : "多个时段并列"
    }

    var hand: String {
        let both = left + right
        guard both >= 20 else { return "键区待观察" }
        let ratio = Double(left) / Double(both)
        return ratio < 0.42 ? "右区较多" : ratio > 0.58 ? "左区较多" : "两侧接近"
    }

    var row: String {
        let order = ["数字行", "上排", "中排", "下排"].map { ($0, rows[$0] ?? 0) }
        guard order.contains(where: { $0.1 > 0 }) else { return "行排待观察" }
        return order.max { $0.1 < $1.1 }!.0
    }

    var style: (title: String, detail: String) {
        guard total >= 50 else { return ("习惯画像酝酿中", "本范围记录满 50 次后显示键位构成特点。") }
        let text = Double((groups["字母"] ?? 0) + (groups["空格"] ?? 0) + (groups["回车"] ?? 0)) / Double(total)
        let shortcut = Double(shortcuts) / Double(total)
        let delete = Double(groups["删除"] ?? 0) / Double(total)
        let navigation = Double((groups["方向键"] ?? 0) + (groups["翻页键"] ?? 0)) / Double(total)
        let digit = Double(groups["数字"] ?? 0) / Double(total)
        if shortcut >= 0.15 { return ("组合键较多", String(format: "%.0f%% 的记录是带 ⌘、⌥ 或 ⌃ 的按键。", shortcut * 100)) }
        if delete >= 0.14 { return ("删除键较多", String(format: "删除键占 %.0f%%，不代表输入错误率。", delete * 100)) }
        if navigation >= 0.18 { return ("导航键较多", String(format: "方向和翻页键占 %.0f%%。", navigation * 100)) }
        if digit >= 0.3 { return ("数字键较多", String(format: "数字行的数字键占 %.0f%%。", digit * 100)) }
        if text >= 0.6 { return ("文字区较多", String(format: "字母、空格和回车合计占 %.0f%%。", text * 100)) }
        return ("键位构成", "查看下方各类按键的记录次数和份额。")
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
            part("其他", groups["其他"] ?? 0, 0xB1BDDC, 0x536887),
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
    var digits: Int { [18, 19, 20, 21, 22, 23, 25, 26, 28, 29].reduce(0) { $0 + (career.keys[$1] ?? 0) } }
    var symbols: Int {
        career.keys.reduce(0) { $0 + (Pond.keyCategory($1.key) == "符号" ? $1.value : 0) }
    }
    var functions: Int { career.keys.reduce(0) { $0 + (Pond.group($1.key) == "功能键" ? $1.value : 0) } }
    var leftCount: Int { career.keys.reduce(0) { $0 + (Pond.hand($1.key) == .left ? $1.value : 0) } }
    var rightCount: Int { career.keys.reduce(0) { $0 + (Pond.hand($1.key) == .right ? $1.value : 0) } }
    var letters: Int { career.keys.reduce(0) { $0 + (Pond.keyCategory($1.key) == "字母" ? $1.value : 0) } }
    var distinctKeys: Int { career.keys.values.filter { $0 > 0 }.count }
}

extension Achievement {
    static let all: [Achievement] = [
        Achievement(id: "first", title: "初次敲击", detail: "累计敲击 1 次", icon: "keyboard", goal: 1) { $0.lifetime },
        Achievement(id: "hundred", title: "百次记录", detail: "累计敲击 100 次", icon: "sparkles", goal: 100) { $0.lifetime },
        Achievement(id: "thousand", title: "千锤百炼", detail: "累计敲击 1,000 次", icon: "flame.fill", goal: 1000) { $0.lifetime },
        Achievement(id: "tenk", title: "万次敲击", detail: "累计敲击 10,000 次", icon: "star.fill", goal: 10000) { $0.lifetime },
        Achievement(id: "hundredk", title: "两万五千次", detail: "累计敲击 25,000 次", icon: "envelope.badge", goal: 25000) { $0.lifetime },
        Achievement(id: "million", title: "五万次记录", detail: "累计敲击 50,000 次", icon: "crown.fill", goal: 50000) { $0.lifetime },
        Achievement(id: "shortcuts", title: "顺手的捷径", detail: "⌘⌥⌃ 组合键累计 100 次", icon: "bolt.fill", goal: 100) { $0.career.shortcuts },
        Achievement(id: "letters", title: "字母键达人", detail: "字母键累计 500 次", icon: "textformat.abc", goal: 500) { $0.letters },
        Achievement(id: "digits", title: "数字键达人", detail: "数字键累计 50 次", icon: "number", goal: 50) { $0.digits },
        Achievement(id: "enter", title: "回车熟练", detail: "回车累计 100 次", icon: "arrow.turn.down.right", goal: 100) { $0.enters },
        Achievement(id: "erase", title: "轻轻修整", detail: "删除键累计 100 次", icon: "eraser.fill", goal: 100) { $0.deletes },
        Achievement(id: "arrows", title: "方向掌控", detail: "方向键累计 100 次", icon: "location.north.line", goal: 100) { $0.arrows },
        Achievement(id: "allkey", title: "键盘小地图", detail: "累计用过 30 个不同键位", icon: "keyboard", goal: 30) { $0.distinctKeys },
        Achievement(id: "lagoon", title: "三千次记录", detail: "累计敲击 3,000 次", icon: "water.waves", goal: 3000) { $0.lifetime },
        Achievement(id: "zones", title: "左右均衡", detail: "左、右键区各累计 100 次", icon: "arrow.left.and.right", goal: 100) {
            min($0.career.keys.reduce(0) { $0 + (Pond.keyZone($1.key) == .left ? $1.value : 0) },
                $0.career.keys.reduce(0) { $0 + (Pond.keyZone($1.key) == .right ? $1.value : 0) })
        },
        Achievement(id: "voyage", title: "五百次记录", detail: "累计敲击 500 次", icon: "chart.bar.fill", goal: 500) { $0.lifetime },
        Achievement(id: "symbols", title: "符号键达人", detail: "符号键累计 50 次", icon: "curlybraces", goal: 50) { $0.symbols },
    ]
}

extension Species {
    static let all: [Species] = [
        Species(id: "fry", name: "首次记录", hint: "记录到第一次有效敲击", kind: .fish, dark: 0x9EF6D7, light: 0x4BD2B8, fin: 0x62BDD9, goal: 1) { $0.lifetime },
        Species(id: "space", name: "空格键", hint: "空格累计 200 次", kind: .ray, dark: 0x9EF6D7, light: 0x3FC4B0, fin: 0x62BDD9, goal: 200) { $0.career.keys[49] ?? 0 },
        Species(id: "enter", name: "回车键", hint: "回车累计 150 次", kind: .swordfish, dark: 0x91B6FF, light: 0x4164AD, fin: 0x62BDD9, goal: 150) { $0.enters },
        Species(id: "erase", name: "删除键", hint: "删除累计 150 次", kind: .turtle, dark: 0x8FE3A3, light: 0x3FA98F, fin: 0x62BDD9, goal: 150) { $0.deletes },
        Species(id: "shortcut", name: "组合键", hint: "组合键累计 150 次", kind: .fish, dark: 0xFFBF8E, light: 0xED905E, fin: 0xF08A5B, spots: true, goal: 150) { $0.career.shortcuts },
        Species(id: "jelly", name: "2,000 次", hint: "累计敲击 2,000 次", kind: .jelly, dark: 0xC9B6FF, light: 0x8E7BD6, fin: 0x9EF6D7, goal: 2000) { $0.lifetime },
        Species(id: "clown", name: "字母键", hint: "字母键累计 800 次", kind: .fish, dark: 0xFFB199, light: 0xE8785B, fin: 0xFFBF8E, spots: true, goal: 800) { $0.letters },
        Species(id: "arrow", name: "方向键", hint: "方向键累计 150 次", kind: .swordfish, dark: 0xBDEBFF, light: 0x318AB4, fin: 0x62BDD9, goal: 150) { $0.arrows },
        Species(id: "digit", name: "数字键", hint: "数字键累计 100 次", kind: .seahorse, dark: 0xF7D77A, light: 0xC99A2E, fin: 0xE0B85A, spots: true, goal: 100) { $0.digits },
        Species(id: "symbol", name: "符号键", hint: "符号键累计 100 次", kind: .puffer, dark: 0xF4B6C8, light: 0xC96A8A, fin: 0xFF9FB8, spots: true, goal: 100) { $0.symbols },
        Species(id: "lantern", name: "5,000 次", hint: "累计敲击 5,000 次", kind: .angler, dark: 0xA6F0C8, light: 0x2E9C86, fin: 0x4BD2B8, goal: 5000) { $0.lifetime },
        Species(id: "allkey", name: "全键位", hint: "累计用过 35 个不同键位", kind: .octopus, dark: 0xF4B6C8, light: 0xC96A8A, fin: 0xFF9FB8, goal: 35) { $0.distinctKeys },
        Species(id: "dolphin", name: "8,000 次", hint: "累计敲击 8,000 次", kind: .dolphin, dark: 0x9CD3FF, light: 0x5FA8E8, fin: 0x62BDD9, goal: 8000) { $0.lifetime },
        Species(id: "million", name: "50,000 次", hint: "累计 50,000 次", kind: .whale, dark: 0xDCE2F7, light: 0x9EF6D7, fin: 0x9EF6D7, goal: 50000) { $0.lifetime },
    ]
}

extension Species {
    /// 键帽式徽标，替代原来的鱼形插画。
    var badge: String {
        switch id {
        case "fry": return "A"
        case "space": return "␣"
        case "enter": return "↵"
        case "erase": return "⌫"
        case "shortcut": return "⌘"
        case "jelly": return "2k"
        case "clown": return "abc"
        case "arrow": return "↑"
        case "digit": return "123"
        case "symbol": return "{}"
        case "lantern": return "5k"
        case "allkey": return "全键"
        case "dolphin": return "8k"
        case "million": return "50k"
        default: return "·"
        }
    }
}

/// A listen-only session tap keeps counting while Caiyu is in the background.
/// NSEvent's global monitor needs Accessibility for key events on some systems;
/// Input Monitoring is enough for a passive CGEvent tap.
private let pondEventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let pond = Unmanaged<Pond>.fromOpaque(userInfo).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        pond.reenableTap()
    } else if type == .keyDown || type == .flagsChanged {
        pond.consumeTap(type: type, event: event)
    }
    return Unmanaged.passUnretained(event)
}

final class Pond: ObservableObject {
    static let storage = "caiyu.pond.v1"
    private static let recovery = "caiyu.pond.v1.unreadable"
    static let autoKey = "caiyu.pond.auto"

    /// 键盘监听默认开启：只有用户明确暂停（写入 false）才保持关闭。
    static func wantsAuto(in defaults: UserDefaults?) -> Bool {
        defaults?.object(forKey: autoKey) as? Bool ?? true
    }
    private let defaults: UserDefaults?
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var activationObserver: NSObjectProtocol?
    private var dirty = false
    private var pendingStart = false
    private var today = Calendar.current.startOfDay(for: Date())
    @Published private(set) var log = PondLog()
    @Published private(set) var enabled = false
    @Published private(set) var snoozeUntil: Date?
    private var snoozeTimer: Timer?
    private var snoozeWasActive = false
    @Published var needsPermission = false
    @Published private(set) var news: [String] = []
    @Published private(set) var wasPaused = false
    @Published private(set) var storageIssue: String?
    private var protectedArchive: Data?

    var isPreview: Bool { defaults == nil }
    /// The tap, not a local app-active monitor, is what keeps counting in the background.
    var isListeningSystemWide: Bool { enabled && tap != nil }
    func tapIsEnabledForCheck() -> Bool? { tap.map { CGEvent.tapIsEnabled(tap: $0) } }

    enum RecordingStatus {
        case idle, active, paused, needsPermission, preview
        case protected

        var title: String {
            switch self {
            case .idle: return "未开启"
            case .active: return "记录中"
            case .paused: return "已暂停"
            case .needsPermission: return "需输入监控权限"
            case .preview: return "示例 · 不记录"
            case .protected: return "原存档已保护"
            }
        }
    }

    var recordingStatus: RecordingStatus {
        if isPreview { return .preview }
        if storageIssue != nil { return .protected }
        if needsPermission { return .needsPermission }
        if enabled { return .active }
        if wasPaused || log.lifetime > 0 { return .paused }
        return .idle
    }

    static var launchesWithoutData: Bool {
        ["--check", "--demo", "--pond-preview", "--pond-check", "--pond-ui-check", "--pond-desktop-check", "--pond-snapshots"]
            .contains(where: CommandLine.arguments.contains)
            || Bundle.main.bundleIdentifier == "io.github.cykx-ok.caiyu-mac.pond-preview"
    }

    init(preview: Bool = Pond.launchesWithoutData, storageDefaults: UserDefaults? = nil, schedulesSaves: Bool = true) {
        defaults = preview ? nil : storageDefaults ?? .standard
        if let stored = defaults?.object(forKey: Self.storage) {
            do {
                guard let data = stored as? Data else { throw CocoaError(.fileReadCorruptFile) }
                log = try JSONDecoder().decode(PondLog.self, from: data)
                log.trim(Date())
                log.reconcileUnlocks(at: Date())
                dirty = true
            } catch {
                protectedArchive = stored as? Data ?? (try? PropertyListSerialization.data(fromPropertyList: [stored], format: .binary, options: 0))
                storageIssue = "原存档暂时无法读取，记录已停止。可在设置导出原档或恢复有效备份。"
            }
        }
        guard !preview else { return }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspaceObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.refreshAfterSystemEvent()
            })
        }
        activationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.refreshAfterSystemEvent()
        }
        guard schedulesSaves else { return }
        Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.save() }
    }

    deinit {
        stopTap()
        let workspace = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers { workspace.removeObserver(observer) }
        if let activationObserver { NotificationCenter.default.removeObserver(activationObserver) }
    }

    func save() {
        let date = Calendar.current.startOfDay(for: Date())
        if today != date {
            today = date
            log.trim(date)
            dirty = true
        }
        guard storageIssue == nil, dirty, let defaults, let data = try? JSONEncoder().encode(log) else { return }
        defaults.set(data, forKey: Self.storage)
        dirty = false
    }

    func reset() {
        pause()
        log = PondLog()
        news = []
        wasPaused = false
        protectedArchive = nil
        storageIssue = nil
        defaults?.removeObject(forKey: Self.storage)
        defaults?.removeObject(forKey: Self.recovery)
        dirty = false
    }

    func preview(_ sample: PondLog) {
        guard defaults == nil else { return }
        log = sample
    }

    var recoveryArchive: Data? {
        protectedArchive ?? defaults?.data(forKey: Self.recovery)
    }

    var backupData: Data? {
        guard storageIssue == nil else { return nil }
        return try? JSONEncoder().encode(log)
    }

    func exportBackup(to url: URL, original: Bool = false) throws {
        if original {
            guard let recoveryArchive else { throw CocoaError(.fileNoSuchFile) }
            try recoveryArchive.write(to: url, options: .atomic)
        } else {
            guard storageIssue == nil else { throw CocoaError(.fileReadCorruptFile) }
            try JSONEncoder().encode(log).write(to: url, options: .atomic)
        }
    }

    /// 导入备份并与现有记录合并，只增不减。
    func restoreBackup(from url: URL) throws {
        let maxBytes = 16 * 1024 * 1024
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let archive = try handle.read(upToCount: maxBytes + 1) ?? Data()
        guard archive.count <= maxBytes else { throw CocoaError(.fileReadTooLarge) }
        let saved = try JSONDecoder().decode(PondLog.self, from: archive)
        // 损坏的原字节留在独立键中，恢复有效备份后仍可找回。
        if let protectedArchive { defaults?.set(protectedArchive, forKey: Self.recovery) }
        protectedArchive = nil
        storageIssue = nil
        log = log.merged(with: saved)
        dirty = true
        save()
    }

    /// 默认开启；系统已授权时启动直接续上，不主动弹系统授权。
    /// 未授权时标记 needsPermission，等用户在权限向导或系统设置授权后自动开始。
    func resume() {
        guard defaults != nil else { return }
        guard storageIssue == nil, Self.wantsAuto(in: defaults), !enabled else { return }
        guard CGPreflightListenEventAccess() else { needsPermission = true; return }
        guard armTap() else { needsPermission = true; return }
        needsPermission = false
        enabled = true
    }

    func start() {
        snoozeUntil = nil
        snoozeTimer?.invalidate()
        snoozeTimer = nil
        guard !enabled, defaults != nil, storageIssue == nil else { return }
        if !CGPreflightListenEventAccess() {
            pendingStart = true
            needsPermission = true
            guard CGRequestListenEventAccess() else { return }
        }
        pendingStart = false
        guard armTap() else { needsPermission = true; return }
        needsPermission = false
        enabled = true
        defaults?.set(true, forKey: Self.autoKey)
    }

    /// 临时暂停记录，不修改「默认自动开启」偏好；时间到后若仍希望开启则自动续上。
    func snooze(minutes: Int) {
        guard minutes > 0, defaults != nil else { return }
        snoozeWasActive = enabled || Self.wantsAuto(in: defaults)
        snoozeUntil = Date().addingTimeInterval(Double(minutes) * 60)
        if enabled { enabled = false; stopTap() }
        snoozeTimer?.invalidate()
        snoozeTimer = Timer.scheduledTimer(withTimeInterval: Double(minutes) * 60, repeats: false) { [weak self] _ in
            self?.endSnooze()
        }
    }

    func endSnooze() {
        let shouldResume = snoozeWasActive
        snoozeUntil = nil
        snoozeTimer?.invalidate()
        snoozeTimer = nil
        snoozeWasActive = false
        if shouldResume, Self.wantsAuto(in: defaults), !enabled { resume() }
    }

    func pause() {
        snoozeUntil = nil
        snoozeTimer?.invalidate()
        snoozeTimer = nil
        snoozeWasActive = false
        if enabled { wasPaused = true }
        pendingStart = false
        enabled = false
        needsPermission = false
        defaults?.set(false, forKey: Self.autoKey)
        stopTap()
        save()
    }

    /// 用户从系统设置或权限向导返回后调用：只读预检，授权到位时续上之前请求的统计。
    func refreshPermissionState() { refreshAfterSystemEvent() }

    /// 睡眠唤醒、会话切换、权限变化或从系统设置返回时检查权限和 tap，不弹系统授权。
    private func refreshAfterSystemEvent() {
        guard defaults != nil, storageIssue == nil else { return }
        let allowed = CGPreflightListenEventAccess()
        guard allowed else {
            if enabled { enabled = false; stopTap() }
            if pendingStart || Self.wantsAuto(in: defaults) || needsPermission {
                needsPermission = true
            }
            return
        }
        if enabled {
            if let tap {
                if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            } else if !armTap() { enabled = false; needsPermission = true }
            return
        }
        if pendingStart || Self.wantsAuto(in: defaults) {
            guard armTap() else { needsPermission = true; return }
            if pendingStart {
                pendingStart = false
                defaults?.set(true, forKey: Self.autoKey)
            }
            enabled = true
            needsPermission = false
        } else if needsPermission {
            needsPermission = false
        }
    }

    private func armTap() -> Bool {
        guard tap == nil else { return true }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(mask),
            callback: pondEventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)
        tap = newTap
        tapSource = source
        return true
    }

    private func stopTap() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        CFMachPortInvalidate(tap)
        self.tap = nil
        tapSource = nil
    }

    fileprivate func reenableTap() {
        guard enabled, let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    fileprivate func consumeTap(type: CGEventType, event: CGEvent) {
        guard enabled else { return }
        let flagsChanged = type == .flagsChanged
        let accepted = Self.acceptedKey(
            code: Int(event.getIntegerValueField(.keyboardEventKeycode)),
            flagsChanged: flagsChanged,
            flags: event.flags,
            isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
            secureInput: IsSecureEventInputEnabled()
        )
        guard let accepted else { return }
        record(code: accepted.code, shortcut: accepted.shortcut)
    }

    /// Pure key filter used by the tap and diagnostics; no position or text is read.
    static func acceptedKey(code: Int, flagsChanged: Bool, flags: CGEventFlags, isRepeat: Bool,
                            secureInput: Bool = false) -> (code: Int, shortcut: Bool)? {
        guard !secureInput, (0...Int(UInt16.max)).contains(code) else { return nil }
        if flagsChanged {
            if code != 57 {
                guard let mask = modifierFlag(for: code), flags.contains(mask) else { return nil }
            }
            // Caps Lock 的 flagsChanged 只在每次按下时触发；按下和关闭各算一次。
            return (code, false)
        }
        guard !isRepeat else { return nil }
        let shortcut = flags.contains(.maskCommand) || flags.contains(.maskAlternate) || flags.contains(.maskControl)
        return (code, shortcut)
    }

    static func modifierFlag(for code: Int) -> CGEventFlags? {
        switch code {
        case 54, 55: return .maskCommand
        case 56, 60: return .maskShift
        case 58, 61: return .maskAlternate
        case 59, 62: return .maskControl
        case 63: return .maskSecondaryFn
        default: return nil
        }
    }

    private func record(code: Int, shortcut: Bool) {
        guard enabled, !IsSecureEventInputEnabled() else { return }
        let achievements = log.career.achievements.keys
        let species = log.career.species.keys
        log.add(code, at: Date(), shortcut: shortcut, app: NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown")
        dirty = true
        guard log.career.achievements.count != achievements.count || log.career.species.count != species.count else { return }
        let unlocked = Self.unlockFeedback(log, excludingAchievements: Set(achievements), excludingSpecies: Set(species))
        if !unlocked.isEmpty { news = unlocked }
    }

    static func unlockFeedback(_ log: PondLog, excludingAchievements achievements: Set<String>, excludingSpecies species: Set<String>) -> [String] {
        let badges = Achievement.all.filter { log.career.achievements[$0.id] != nil && !achievements.contains($0.id) }
        let milestones = Species.all.filter { log.career.species[$0.id] != nil && !species.contains($0.id) }
        return badges.map { "成就 · \($0.title)" } + milestones.map { "里程碑 · \($0.name)" }
    }

    static let names: [Int: String] = {
        let basic = "A S D F H G Z X C V § B Q W E R Y T 1 2 3 4 6 5 = 9 7 - 8 0 ] O U [ I P 回车 L J ' K ; \\ , / N M . Tab 空格 ` 删除".split(separator: " ")
        var names = Dictionary(uniqueKeysWithValues: basic.enumerated().map { ($0.offset, String($0.element)) })
        names.merge([53:"Esc",54:"右 ⌘",55:"左 ⌘",56:"左 ⇧",57:"Caps",58:"左 ⌥",59:"左 ⌃",60:"右 ⇧",61:"右 ⌥",62:"右 ⌃",63:"Fn",76:"数字回车",115:"Home",116:"PgUp",117:"Del",119:"End",121:"PgDn",123:"←",124:"→",125:"↓",126:"↑"]) { _, new in new }
        for (index, code) in [122,120,99,118,96,97,98,100,101,109,103,111,105,107,113,106,64,79,80,90].enumerated() { names[code] = "F\(index + 1)" }
        for (index, code) in [82,83,84,85,86,87,88,89,91,92].enumerated() { names[code] = "数字 \(index)" }
        return names
    }()

    /// 外接 Windows 键盘时，同一组键位码按 Win / Alt / Ctrl / Shift 叫。
    static var windowsKeyboard: Bool = !launchesWithoutData && UserDefaults.standard.string(forKey: "caiyu.keyboard") == "win" {
        didSet {
            if !launchesWithoutData { UserDefaults.standard.set(windowsKeyboard ? "win" : "mac", forKey: "caiyu.keyboard") }
        }
    }
    private static let windowsNames: [Int: String] = [54: "右 Win", 55: "左 Win", 56: "左 Shift", 60: "右 Shift", 58: "左 Alt", 61: "右 Alt", 59: "左 Ctrl", 62: "右 Ctrl", 63: "Fn", 57: "Caps", 51: "退格", 117: "Del"]

    static func name(_ code: Int) -> String {
        name(code, windows: windowsKeyboard)
    }

    static func name(_ code: Int, windows: Bool) -> String {
        if windows, let label = windowsNames[code] { return label }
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

    static func keyCategory(_ code: Int) -> String {
        if code == 24 || code == 27 { return "符号" }
        if (105...107).contains(code) || [64, 79, 80, 90, 113].contains(code) { return "功能键" }
        return names[code] == nil && !keypadCodes.contains(code) ? "其他" : group(code)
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

    /// 仅用于新统计视图；旧成就的累计门槛仍沿用 hand 的历史口径。
    static func keyZone(_ code: Int) -> Hand {
        switch code {
        case 6...9, 11...17, 0...3, 5, 18...23, 48, 50, 53, 55...59, 63, 99, 118, 120, 122: return .left
        case 36, 49: return .both
        case 4, 24...35, 37...47, 51, 54, 60...62, 64, 65, 67, 69, 71, 75, 76, 78...92, 96...98, 100, 101, 103, 105...107,
             109, 111, 113, 115...117, 119, 121, 123...126:
            return names[code] != nil || keypadCodes.contains(code) ? .right : .both
        default: return .both
        }
    }
}
