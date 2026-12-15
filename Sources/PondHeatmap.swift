import SwiftUI

/// ANSI 布局，每行总宽 15 个单位，功能行 13 个单位靠左。Mac 与 Windows 只差底行和几个键名。
enum KeyboardLayout {
    struct Key {
        let code: Int
        let units: CGFloat
        let label: String
    }

    private static func row(_ items: [(Int, CGFloat, String)]) -> [Key] {
        items.map { Key(code: $0.0, units: $0.1, label: $0.2) }
    }

    static func rows(windows: Bool) -> [[Key]] {
        let delete = windows ? "退格" : "删除"
        let shift = windows ? "Shift" : "⇧"
        return [
            row([(53, 1, "esc"), (122, 1, "F1"), (120, 1, "F2"), (99, 1, "F3"), (118, 1, "F4"), (96, 1, "F5"), (97, 1, "F6"),
                 (98, 1, "F7"), (100, 1, "F8"), (101, 1, "F9"), (109, 1, "F10"), (103, 1, "F11"), (111, 1, "F12")]),
            row([(50, 1, "`"), (18, 1, "1"), (19, 1, "2"), (20, 1, "3"), (21, 1, "4"), (22, 1, "5"), (23, 1, "6"), (24, 1, "7"),
                 (25, 1, "8"), (26, 1, "9"), (27, 1, "0"), (28, 1, "-"), (29, 1, "="), (51, 2, delete)]),
            row([(48, 1.5, "Tab"), (12, 1, "Q"), (13, 1, "W"), (14, 1, "E"), (15, 1, "R"), (16, 1, "Y"), (17, 1, "T"), (31, 1, "O"),
                 (32, 1, "U"), (34, 1, "I"), (35, 1, "P"), (33, 1, "["), (30, 1, "]"), (42, 1.5, "\\")]),
            row([(57, 1.75, "Caps"), (0, 1, "A"), (1, 1, "S"), (2, 1, "D"), (3, 1, "F"), (4, 1, "H"), (5, 1, "G"), (37, 1, "L"),
                 (38, 1, "J"), (39, 1, "'"), (40, 1, "K"), (41, 1, ";"), (36, 2.25, "回车")]),
            row([(56, 2.25, shift), (6, 1, "Z"), (7, 1, "X"), (8, 1, "C"), (9, 1, "V"), (11, 1, "B"), (45, 1, "N"), (46, 1, "M"),
                 (43, 1, ","), (47, 1, "."), (44, 1, "/"), (60, 2.75, shift)]),
            windows
                ? row([(59, 1.25, "Ctrl"), (55, 1.25, "Win"), (58, 1.25, "Alt"), (49, 4.5, "空格"), (61, 1.25, "Alt"), (63, 1.25, "Fn"),
                       (62, 1.25, "Ctrl"), (123, 1, "←"), (126, 1, "↑"), (124, 1, "→")])
                : row([(63, 1, "fn"), (59, 1, "⌃"), (58, 1.25, "⌥"), (55, 1.25, "⌘"), (49, 5, "空格"), (55, 1.25, "⌘"), (61, 1.25, "⌥"),
                       (123, 1, "←"), (126, 1, "↑"), (124, 1, "→")]),
        ]
    }
}

/// 整块键盘按次数点亮，最热的键换成杏色。
struct PondHeatmap: View {
    @ObservedObject var model: Monitor
    let log: PondLog
    let scope: PondLog.Range

    private var day: PondLog.Day { log.data(for: scope) }
    private var apricot: Color { Color(hex: model.light ? 0xED905E : 0xFFBF8E) }

    var body: some View {
        let day = self.day
        let habits = log.habits(for: scope)
        let peak = day.counts.values.max() ?? 0
        let hottest = day.counts.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
        return VStack(spacing: 7) {
            HStack {
                Text("键盘布局").font(.caption).foregroundColor(model.muted)
                CaiyuSegmented(
                    model: model,
                    options: [("Mac", 0), ("Windows", 1)],
                    selection: $model.keyboardLayout,
                    compact: true
                )
                .frame(width: 132)
                Spacer()
                Text("共 \(day.total) 次").font(.caption).monospacedDigit().foregroundColor(model.muted)
            }
            keyboard(counts: day.counts, peak: peak)
            HStack(spacing: 6) {
                HStack(spacing: 3) {
                    Text("少").font(.caption2).foregroundColor(model.muted)
                    ForEach(0..<5) { level in
                        RoundedRectangle(cornerRadius: 2).fill((model.mint).opacity(0.2 + 0.2 * Double(level))).frame(width: 12, height: 8)
                    }
                    Text("多").font(.caption2).foregroundColor(model.muted)
                }
                Spacer()
                if let hottest { Text("最热 \(Pond.name(hottest)) · \(peak) 次").font(.caption).monospacedDigit().foregroundColor(apricot) }
            }
            HStack {
                stat("覆盖", "\(day.counts.count)/\(Pond.names.count)")
                stat("左手", habits.left + habits.right > 0 ? "\(Int(habits.percent(habits.left)))%" : "—")
                stat("右手", habits.left + habits.right > 0 ? "\(Int(habits.percent(habits.right)))%" : "—")
                stat("共用", "\(Int(habits.percent(max(0, habits.total - habits.left - habits.right))))%")
                stat("偏爱", habits.row == "行排待观察" ? "—" : habits.row)
            }
            ranking(day.counts)
            Text("颜色按当前范围内的次数点亮；左右 ⌘ / Win 共用一个键位码，无法区分。")
                .font(.caption2).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 前五名键位的柱状排行，补足热力图下方的空间。
    private func ranking(_ counts: [Int: Int]) -> some View {
        let top = counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(5)
        let peak = max(1, top.first?.value ?? 1)
        return Group {
            if top.isEmpty {
                EmptyView()
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("键位排行 · 前 5").font(.caption).foregroundColor(model.muted)
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(top.enumerated()), id: \.offset) { _, item in
                            VStack(spacing: 4) {
                                Text("\(item.value)").font(.caption2).monospacedDigit().foregroundColor(model.ink).lineLimit(1).minimumScaleFactor(0.7)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(item.value == peak ? apricot : model.mint)
                                    .frame(height: 8 + 30 * CGFloat(item.value) / CGFloat(peak))
                                Text(Pond.name(item.key)).font(.caption2).foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.6)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .caiyuCard(model, radius: 14, padding: 10, shadow: false)
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(title).foregroundColor(model.muted)
            Text(value).fontWeight(.semibold).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }.frame(maxWidth: .infinity)
    }

    private func keyboard(counts: [Int: Int], peak: Int) -> some View {
        let rows = KeyboardLayout.rows(windows: model.keyboardLayout == 1)
        return GeometryReader { proxy in
            let unit = (proxy.size.width - 2 * 14) / 15
            VStack(spacing: 3) {
                ForEach(rows.indices, id: \.self) { index in
                    HStack(spacing: 2) {
                        ForEach(Array(rows[index].enumerated()), id: \.offset) { _, key in
                            if key.code == 126 {
                                VStack(spacing: 1) {
                                    cell(KeyboardLayout.Key(code: 126, units: 1, label: "↑"), counts: counts, peak: peak, unit: unit, height: 11)
                                    cell(KeyboardLayout.Key(code: 125, units: 1, label: "↓"), counts: counts, peak: peak, unit: unit, height: 11)
                                }
                            } else {
                                cell(key, counts: counts, peak: peak, unit: unit, height: 23)
                            }
                        }
                    }
                }
            }
        }
        .frame(height: 6 * 23 + 5 * 3)
    }

    private func cell(_ key: KeyboardLayout.Key, counts: [Int: Int], peak: Int, unit: CGFloat, height: CGFloat) -> some View {
        let count = counts[key.code] ?? 0
        let level = count == 0 || peak == 0 ? 0 : 0.2 + 0.8 * (Double(count) / Double(peak)).squareRoot()
        let hot = count > 0 && count == peak
        let fill: Color = count == 0 ? model.muted.opacity(0.12) : (hot ? apricot : model.mint).opacity(level)
        let text: Color = count == 0 ? model.muted : level > 0.55 ? (model.light ? .white : Color(hex: 0x10273D)) : model.ink
        let percent = counts.values.reduce(0, +) == 0 ? 0 : Double(count) / Double(counts.values.reduce(0, +)) * 100
        return ZStack {
            RoundedRectangle(cornerRadius: 4).fill(fill)
            VStack(spacing: 0) {
                Text(key.label).font(.system(size: key.units > 1.5 ? 8.5 : 8, weight: hot ? .bold : .regular)).foregroundColor(text).lineLimit(1).minimumScaleFactor(0.6)
                if height > 15 {
                    Text(count == 0 ? "" : abbreviated(count)).font(.system(size: 7)).monospacedDigit().foregroundColor(text.opacity(0.85))
                }
            }
        }
        .frame(width: key.units * unit - 2, height: height)
        .help("\(Pond.name(key.code)) · \(count) 次\(percent > 0 ? String(format: "（%.1f%%）", percent) : "")")
        .accessibilityLabel("\(Pond.name(key.code)) \(count) 次")
    }

    private func abbreviated(_ count: Int) -> String {
        if count >= 10000 { return String(format: "%.1f万", Double(count) / 10000) }
        if count >= 1000 { return String(format: "%.1fk", Double(count) / 1000) }
        return "\(count)"
    }
}

struct AchievementList: View {
    @ObservedObject var model: Monitor
    let log: PondLog

    private var apricot: Color { Color(hex: model.light ? 0xED905E : 0xFFBF8E) }
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日解锁"
        return formatter
    }()

    var body: some View {
        let unlocked = Achievement.all.filter { log.career.achievements[$0.id] != nil }.count
        return VStack(spacing: 6) {
            HStack {
                Text("已解锁 \(unlocked) / \(Achievement.all.count)").font(.caption).foregroundColor(model.muted)
                Spacer()
                Text("按累计记录，不随 7 天窗口清零").font(.caption2).foregroundColor(model.muted)
            }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Achievement.all) { item in row(item) }
                }
            }
        }
    }

    private func row(_ item: Achievement) -> some View {
        let value = min(item.goal, item.value(log))
        let date = log.career.achievements[item.id]
        return HStack(spacing: 10) {
            Image(systemName: item.icon).font(.system(size: 15, weight: .semibold))
                .foregroundColor(date == nil ? model.muted : apricot).frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.title).fontWeight(date == nil ? .regular : .semibold)
                    Spacer()
                    Text(date.map { Self.formatter.string(from: $0) } ?? "\(value) / \(item.goal)")
                        .font(.caption).monospacedDigit().foregroundColor(model.muted)
                }
                CaiyuProgress(model: model, value: Double(value), total: Double(item.goal), color: date == nil ? model.mint : apricot, height: 5)
                Text(item.detail).font(.caption2).foregroundColor(model.muted)
            }
        }
        .caiyuCard(model, radius: 12, padding: 8, shadow: false)
        .opacity(date == nil ? 0.85 : 1)
        .accessibilityElement(children: .combine)
    }
}

struct SpeciesGrid: View {
    @ObservedObject var model: Monitor
    let log: PondLog
    @Binding var selected: String?
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日解锁"
        return formatter
    }()

    var body: some View {
        let unlocked = Species.all.filter { log.career.species[$0.id] != nil }.count
        return VStack(spacing: 6) {
            Text("已解锁 \(unlocked) / \(Species.all.count) · 不同习惯吸引不同鱼种，点卡片看解锁条件")
                .font(.caption).foregroundColor(model.muted).frame(maxWidth: .infinity, alignment: .leading)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Species.all) { item in card(item) }
            }
            if let id = selected, let item = Species.all.first(where: { $0.id == id }) {
                detail(item)
            }
        }
    }

    private func card(_ item: Species) -> some View {
        let date = log.career.species[item.id]
        return Button { selected = item.id } label: {
            VStack(spacing: 3) {
                FishGlyph(kind: item.kind, skin: Color(hex: model.light ? item.light : item.dark), fin: Color(hex: item.fin), size: 46, spots: item.spots)
                    .saturation(date == nil ? 0 : 1).opacity(date == nil ? 0.3 : 1)
                Text(date == nil ? "？？？" : item.name).font(.system(size: 10)).lineLimit(1).minimumScaleFactor(0.7).foregroundColor(model.ink)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .caiyuCard(model, radius: 12, padding: 0, shadow: false)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(selected == item.id ? model.mint : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.name)，\(date == nil ? "未解锁，" + item.hint : "已解锁")")
    }

    private func detail(_ item: Species) -> some View {
        let date = log.career.species[item.id]
        let value = min(item.goal, item.value(log))
        return VStack(alignment: .leading, spacing: 4) {
            Text(date.map { "\(item.name) · \(Self.formatter.string(from: $0)) 解锁" } ?? "\(item.name) · \(item.hint)")
                .font(.caption).fontWeight(.semibold)
            if date == nil {
                CaiyuProgress(model: model, value: Double(value), total: Double(item.goal), height: 5)
                Text("\(value) / \(item.goal)").font(.caption2).monospacedDigit().foregroundColor(model.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 12, padding: 8, shadow: false)
    }
}
