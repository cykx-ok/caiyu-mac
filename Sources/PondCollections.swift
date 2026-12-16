import SwiftUI

// MARK: - 只读展示数据

private struct PondCollectionProgress {
    let current: Int
    let goal: Int
    let unlockedAt: Date?

    init(current: Int, goal: Int, unlockedAt: Date?) {
        self.current = max(0, current)
        self.goal = goal
        self.unlockedAt = unlockedAt
    }

    // 数字和推荐使用实际计量；进度条最多填满。没有解锁记录就仍算待解锁。
    var ratio: Double { goal > 0 ? Double(current) / Double(goal) : 0 }
    var fraction: Double { min(1, ratio) }
    var percentLabel: String {
        let format = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(0...2))
        if ratio > 0 && ratio < 0.0001 { return "< \(0.0001.formatted(format))" }
        return ratio.formatted(format.rounded(rule: .down))
    }
    var remaining: Int { goal > current ? goal - current : 0 }
    var isUnlocked: Bool { unlockedAt != nil }
}

private struct PondCollectionEntry<Item: Identifiable>: Identifiable {
    let item: Item
    let progress: PondCollectionProgress
    var id: Item.ID { item.id }
}

private enum PondCollectionFilter: Int, CaseIterable, Hashable {
    case all, unlocked, pending

    func title(unlocked: String) -> String {
        switch self {
        case .all: return "全部"
        case .unlocked: return unlocked
        case .pending: return "待解锁"
        }
    }

    func matching<Item>(_ entries: [PondCollectionEntry<Item>]) -> [PondCollectionEntry<Item>] {
        switch self {
        case .all: return entries
        case .unlocked: return entries.filter { $0.progress.isUnlocked }
        case .pending: return entries.filter { !$0.progress.isUnlocked }
        }
    }
}

private enum PondCollectionData {
    static func achievements(_ log: PondLog) -> [PondCollectionEntry<Achievement>] {
        Achievement.all.map { item in
            PondCollectionEntry(item: item, progress: .init(
                current: item.value(log), goal: item.goal, unlockedAt: log.career.achievements[item.id]
            ))
        }
    }

    static func species(_ log: PondLog) -> [PondCollectionEntry<Species>] {
        Species.all.map { item in
            PondCollectionEntry(item: item, progress: .init(
                current: item.value(log), goal: item.goal, unlockedAt: log.career.species[item.id]
            ))
        }
    }

    static func rankedPending(_ entries: [PondCollectionEntry<Achievement>]) -> [PondCollectionEntry<Achievement>] {
        PondCollectionFilter.pending.matching(entries).enumerated().sorted { lhs, rhs in
            let left = lhs.element.progress.ratio, right = rhs.element.progress.ratio
            return left == right ? lhs.offset < rhs.offset : left > right
        }.map(\.element)
    }

    static func visibleSelection(_ id: String?, in entries: [PondCollectionEntry<Species>]) -> PondCollectionEntry<Species>? {
        guard let id else { return nil }
        return entries.first { $0.id == id }
    }
}

/// 供主程序的诊断入口调用；不实例化 Monitor 或 Pond。
enum PondCollectionCheck {
    static func run() {
        let stamp = Date(timeIntervalSince1970: 1_700_000_001)
        var log = PondLog()
        log.lifetime = 600
        log.career.shortcuts = 30
        log.career.keys = [0: 250]
        log.career.achievements = ["first": stamp, "hundred": stamp, "retired": stamp]
        log.career.species = ["fry": stamp]

        let achievements = PondCollectionData.achievements(log)
        let pending = PondCollectionData.rankedPending(achievements)
        // 进度按自然累计值计算；相同比例沿用目录顺序。
        precondition(pending.prefix(3).map(\.id) == ["voyage", "thousand", "letters"])
        precondition(pending.first?.progress.remaining == 0)
        precondition(PondCollectionFilter.unlocked.matching(achievements).map(\.id) == ["first", "hundred"])
        precondition(PondCollectionFilter.unlocked.matching(PondCollectionData.achievements(PondLog())).isEmpty)

        log.lifetime = 3_000
        let reached = PondCollectionData.achievements(log).first { $0.id == "lagoon" }
        precondition(reached?.progress.current == 3_000 && reached?.progress.fraction == 1)
        precondition(reached?.progress.unlockedAt == nil && reached?.progress.remaining == 0)
        log.career.achievements = Dictionary(uniqueKeysWithValues: Achievement.all.map { ($0.id, stamp) })
        precondition(PondCollectionData.rankedPending(PondCollectionData.achievements(log)).isEmpty)

        let species = PondCollectionData.species(log)
        let collected = PondCollectionFilter.unlocked.matching(species)
        let unseen = PondCollectionFilter.pending.matching(species)
        precondition(PondCollectionFilter.all.matching(species).map(\.id) == species.map(\.id))
        precondition(collected.map(\.id) == ["fry"] && unseen.count == species.count - 1)
        precondition(PondCollectionData.visibleSelection("fry", in: collected)?.progress.unlockedAt == stamp)
        precondition(PondCollectionData.visibleSelection("fry", in: unseen) == nil)
        precondition(PondCollectionData.visibleSelection("unknown", in: species) == nil)
    }
}

private enum PondAchievementCategory: String, CaseIterable {
    case milestones = "累计航程"
    case keys = "键位探索"
    case rhythm = "键区与类别"

    init(_ item: Achievement) {
        switch item.id {
        case "first", "hundred", "thousand", "tenk", "hundredk", "million", "lagoon", "voyage": self = .milestones
        case "zones", "symbols": self = .rhythm
        default: self = .keys
        }
    }
}

private struct PondCollectionMetric {
    let label: String
    let unit: String

    init(_ label: String, _ unit: String = "次") {
        self.label = label
        self.unit = unit
    }

    static func achievement(_ item: Achievement) -> Self {
        switch item.id {
        case "shortcuts": return Self("组合键")
        case "letters": return Self("字母键")
        case "digits": return Self("数字键")
        case "enter": return Self("回车")
        case "erase": return Self("删除键")
        case "arrows": return Self("方向键")
        case "allkey": return Self("不同键位", "个")
        case "zones": return Self("较少键区")
        case "symbols": return Self("符号键")
        default: return Self("累计敲击")
        }
    }

    static func species(_ item: Species) -> Self {
        switch item.id {
        case "allkey": return Self("不同键位", "个")
        default: return Self("敲击次数")
        }
    }
}

// MARK: - 工作台入口

struct PondAchievementView: View {
    @ObservedObject var model: Monitor
    let log: PondLog

    var body: some View {
        PondAchievementPage(palette: .init(model), log: log)
    }
}

struct PondSpeciesView: View {
    @ObservedObject var model: Monitor
    let log: PondLog
    @Binding var selected: String?

    var body: some View {
        PondSpeciesPage(palette: .init(model), log: log, selected: $selected)
    }
}

// MARK: - 成就

private struct PondAchievementPage: View {
    let palette: PondCollectionPalette
    let log: PondLog
    @State private var filter = PondCollectionFilter.all
    @State private var groupByCategory = false
    @FocusState private var focus: PondCollectionFocus?

    var body: some View {
        let entries = PondCollectionData.achievements(log)
        let unlocked = PondCollectionFilter.unlocked.matching(entries)
        let pending = PondCollectionData.rankedPending(entries)
        let visible = filter.matching(pending + unlocked)

        PondCollectionPage(palette: palette) {
            PondCollectionHeader(palette: palette, title: "成就", status: "已解锁", count: unlocked.count, total: entries.count)
            PondCollectionFilters(palette: palette, unlocked: "已解锁", selection: $filter, focus: $focus)

            if filter != .unlocked, let next = pending.first {
                recommendation(next)
            } else if filter == .all, !unlocked.isEmpty {
                Text("全部成就已解锁。").font(.callout).foregroundColor(palette.muted)
            }

            if visible.isEmpty {
                PondCollectionEmpty(
                    palette: palette,
                    title: filter == .unlocked ? "还没有解锁的成就" : "没有待解锁的成就",
                    message: filter == .unlocked ? "切到「待解锁」查看下一项目标。" : "切到「已解锁」回看解锁时间。"
                )
            } else {
                Button { groupByCategory.toggle() } label: {
                    Label("按类型分组", systemImage: groupByCategory ? "checkmark.square.fill" : "square")
                        .font(.callout)
                        .foregroundColor(groupByCategory ? palette.mint : palette.ink)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 28)
                }
                .buttonStyle(PondCollectionButtonStyle(palette: palette, selected: false, focused: focus == .grouping))
                .focused($focus, equals: .grouping)
                .accessibilityValue(Text(groupByCategory ? "已开启" : "已关闭"))
                .accessibilityHint(Text("关闭时按解锁状态分组"))

                if groupByCategory {
                    ForEach(PondAchievementCategory.allCases, id: \.self) { category in
                        section(category.rawValue, entries: visible.filter { PondAchievementCategory($0.item) == category })
                    }
                } else {
                    section("待解锁", entries: PondCollectionFilter.pending.matching(visible))
                    section("已解锁", entries: PondCollectionFilter.unlocked.matching(visible))
                }
            }
        }
    }

    private func recommendation(_ entry: PondCollectionEntry<Achievement>) -> some View {
        let progress = entry.progress
        let metric = PondCollectionMetric.achievement(entry.item)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("下一项推荐").font(.callout.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 6)
                Text(progress.percentLabel).font(.callout.weight(.semibold)).monospacedDigit()
            }
            .foregroundColor(palette.mint)
            Text(entry.item.title).font(.system(size: 16, weight: .semibold))
            Text(entry.item.detail).font(.callout).foregroundColor(palette.muted)
            PondCollectionMeasure(palette: palette, metric: metric, progress: progress)
            PondCollectionMeter(palette: palette, fraction: progress.fraction)
            Text(progress.remaining > 0 ? "还差 \(progress.remaining.formatted()) \(metric.unit)" : "已达标，暂无解锁时间记录")
                .font(.callout.weight(.medium))
                .monospacedDigit()
            Text("按待解锁成就的当前值 ÷ 目标值推荐；进度相同按目录顺序。")
                .font(.caption)
                .foregroundColor(palette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder private func section(_ title: String, entries: [PondCollectionEntry<Achievement>]) -> some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(title) · \(entries.count)")
                    .font(.callout.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 4)
                ForEach(entries) { entry in
                    Rectangle().fill(palette.hairline).frame(height: 1).accessibilityHidden(true)
                    achievementRow(entry)
                }
            }
        }
    }

    private func achievementRow(_ entry: PondCollectionEntry<Achievement>) -> some View {
        let progress = entry.progress
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: entry.item.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(progress.isUnlocked ? palette.apricot : palette.muted)
                .frame(width: 21)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(entry.item.title).fontWeight(.semibold)
                    Spacer(minLength: 4)
                    Text(progress.isUnlocked ? "已解锁" : "待解锁")
                        .font(.caption.weight(.medium))
                        .foregroundColor(progress.isUnlocked ? palette.mint : palette.muted)
                        .fixedSize()
                }
                Text(entry.item.detail).font(.callout).foregroundColor(palette.muted)
                PondCollectionMeasure(palette: palette, metric: .achievement(entry.item), progress: progress)
                if let date = progress.unlockedAt {
                    PondCollectionUnlockTime(palette: palette, date: date)
                } else if progress.remaining == 0 {
                    Text("已达标，暂无解锁时间记录").font(.caption).foregroundColor(palette.muted)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 里程碑

private struct PondSpeciesPage: View {
    let palette: PondCollectionPalette
    let log: PondLog
    @Binding var selected: String?
    @State private var filter = PondCollectionFilter.all
    @FocusState private var focus: PondCollectionFocus?

    var body: some View {
        let entries = PondCollectionData.species(log)
        let unlocked = PondCollectionFilter.unlocked.matching(entries).count
        let visible = filter.matching(entries)
        let visibleIDs = visible.map(\.id)
        let selection = PondCollectionData.visibleSelection(selected, in: visible)

        PondCollectionPage(palette: palette) {
            PondCollectionHeader(palette: palette, title: "里程碑", status: "已解锁", count: unlocked, total: entries.count)
            PondCollectionFilters(palette: palette, unlocked: "已解锁", selection: $filter, focus: $focus)

            if visible.isEmpty {
                PondCollectionEmpty(
                    palette: palette,
                    title: filter == .unlocked ? "还没有解锁的里程碑" : "没有待解锁的里程碑",
                    message: filter == .unlocked ? "切到「待解锁」查看解锁条件。" : "切到「已解锁」回看解锁时间。"
                )
            } else {
                Text("选择一个里程碑查看条件，再选一次收起。")
                    .font(.caption).foregroundColor(palette.muted)
                PondSpeciesShelf {
                    ForEach(visible) { entry in
                        let isSelected = selection?.id == entry.id
                        tile(entry, isSelected: isSelected)
                        if isSelected {
                            detail(entry).layoutValue(key: PondSpeciesDetailSlot.self, value: true)
                        }
                    }
                }
                .accessibilityElement(children: .contain)
            }
        }
        // 渲染时已经按可见集合取详情；同时清理绑定，避免切回筛选后恢复一条已隐藏的选择。
        .onAppear { clearHiddenSelection(visibleIDs) }
        .onChange(of: selected) { _ in clearHiddenSelection(visibleIDs) }
        .onChange(of: visibleIDs) { ids in
            clearHiddenSelection(ids)
            if case let .species(id)? = focus, !ids.contains(id) { focus = .filter(filter) }
        }
    }

    private func clearHiddenSelection(_ ids: [String]) {
        if let selected, !ids.contains(selected) { self.selected = nil }
    }

    private func tile(_ entry: PondCollectionEntry<Species>, isSelected: Bool) -> some View {
        let item = entry.item
        let unlocked = entry.progress.isUnlocked
        return Button {
            focus = .species(item.id)
            selected = isSelected ? nil : item.id
        } label: {
            let tint = Color(hex: palette.light ? item.light : item.dark)
            VStack(spacing: 4) {
                Text(item.badge)
                    .font(.system(size: item.badge.count >= 3 ? 10.5 : 14, weight: .bold, design: .rounded))
                    .foregroundColor(tint)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 43, height: 43)
                    .background(tint.opacity(palette.light ? 0.12 : 0.17),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(tint.opacity(0.34), lineWidth: 1))
                    .saturation(unlocked ? 1 : 0.18)
                    .opacity(unlocked ? 1 : 0.68)
                    .accessibilityHidden(true)
                Text(item.name).font(.system(size: 13, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(unlocked ? "已解锁" : "待解锁")
                    .font(.caption2.weight(.medium)).foregroundColor(unlocked ? palette.mint : palette.muted)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(PondCollectionButtonStyle(palette: palette, selected: isSelected, focused: focus == .species(item.id)))
        .focused($focus, equals: .species(item.id))
        .accessibilityLabel(Text(item.name))
        .accessibilityValue(Text("\(unlocked ? "已解锁" : "待解锁")，\(isSelected ? "详情已展开" : "详情已收起")"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(Text(isSelected ? "收起详情" : "显示解锁条件与进度"))
    }

    private func detail(_ entry: PondCollectionEntry<Species>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(entry.item.name).font(.headline).accessibilityAddTraits(.isHeader)
            Text("解锁条件：\(entry.item.hint)").font(.callout)
            PondCollectionMeasure(palette: palette, metric: .species(entry.item), progress: entry.progress)
            if let date = entry.progress.unlockedAt {
                PondCollectionUnlockTime(palette: palette, date: date)
            } else {
                Text(entry.progress.remaining == 0 ? "已达标，暂无解锁时间记录" : "尚未解锁")
                    .font(.caption).foregroundColor(palette.muted)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct PondSpeciesDetailSlot: LayoutValueKey {
    static let defaultValue = false
}

/// 详情跨整行，紧跟所选里程碑所在行；不需要知道或驱动外层滚动位置。
private struct PondSpeciesShelf: Layout {
    private let spacing: CGFloat = 6
    private let minimumTileWidth: CGFloat = 80

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? max(0, $0) : nil } ?? 4 * minimumTileWidth + 3 * spacing
        return CGSize(width: width, height: frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, rect) in frames(width: bounds.width, subviews: subviews).enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY), anchor: .topLeading,
                proposal: ProposedViewSize(width: rect.width, height: rect.height)
            )
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let detailIndex = subviews.indices.first { subviews[$0][PondSpeciesDetailSlot.self] }
        let tiles = subviews.indices.filter { $0 != detailIndex }
        let columns = Int(min(4, max(1, (width + spacing) / (minimumTileWidth + spacing))))
        let tileWidth = (width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        let tileProposal = ProposedViewSize(width: tileWidth, height: nil)
        var result = Array(repeating: CGRect.zero, count: subviews.count)
        var y: CGFloat = 0
        for start in stride(from: 0, to: tiles.count, by: columns) {
            let row = tiles[start..<min(start + columns, tiles.count)]
            let height = row.map { subviews[$0].sizeThatFits(tileProposal).height }.max() ?? 0
            for (column, index) in row.enumerated() {
                result[index] = CGRect(x: CGFloat(column) * (tileWidth + spacing), y: y, width: tileWidth, height: height)
            }
            y += height + spacing
            // 详情在源顺序里紧跟其里程碑按钮，VoiceOver 无须遍历完整个网格。
            if let detailIndex, row.contains(detailIndex - 1) {
                let height = subviews[detailIndex].sizeThatFits(.init(width: width, height: nil)).height
                result[detailIndex] = CGRect(x: 0, y: y, width: width, height: height)
                y += height + spacing
            }
        }
        return result
    }
}

// MARK: - 共用呈现

/// 从工作台取色，子视图不直接依赖应用服务。
private struct PondCollectionPalette {
    let light: Bool
    let surface: Color
    let ink: Color
    let muted: Color
    let mint: Color
    let apricot: Color
    let focus: Color
    let hairline: Color

    init(_ model: Monitor) {
        light = model.light
        surface = model.surface
        ink = model.ink
        muted = model.muted
        mint = model.mint
        apricot = model.apricot
        focus = model.sky
        hairline = model.hairline
    }
}

private struct PondCollectionPage<Content: View>: View {
    let palette: PondCollectionPalette
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 11, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .font(.body)
            .foregroundColor(palette.ink)
            .environment(\.colorScheme, palette.light ? .light : .dark)
            .transaction {
                if reducedMotion {
                    $0.animation = nil
                    $0.disablesAnimations = true
                }
            }
    }
}

private struct PondCollectionHeader: View {
    let palette: PondCollectionPalette
    let title: String
    let status: String
    let count: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 20, weight: .semibold, design: .rounded))
                Spacer(minLength: 6)
                Text("\(status) \(count) / \(total)")
                    .font(.callout.weight(.semibold)).monospacedDigit().foregroundColor(palette.mint)
            }
            PondCollectionMeter(palette: palette, fraction: total > 0 ? Double(count) / Double(total) : 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text("\(status) \(count) 项，共 \(total) 项"))
        .accessibilityAddTraits(.isHeader)
    }
}

private struct PondCollectionMeter: View {
    let palette: PondCollectionPalette
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(palette.hairline)
                Capsule().fill(palette.mint).frame(width: proxy.size.width * CGFloat(fraction))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

private struct PondCollectionMeasure: View {
    let palette: PondCollectionPalette
    let metric: PondCollectionMetric
    let progress: PondCollectionProgress

    var body: some View {
        let current = progress.current.formatted(), goal = progress.goal.formatted()
        return Text("\(metric.label) · \(current) / \(goal) \(metric.unit)")
            .font(.callout).monospacedDigit().foregroundColor(palette.muted)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text("\(metric.label)，当前 \(current) \(metric.unit)，目标 \(goal) \(metric.unit)"))
    }
}

private struct PondCollectionUnlockTime: View {
    let palette: PondCollectionPalette
    let date: Date
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    var body: some View {
        Text("解锁于 \(Self.formatter.string(from: date))")
            .font(.caption).monospacedDigit().foregroundColor(palette.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct PondCollectionEmpty: View {
    let palette: PondCollectionPalette
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(message).font(.callout).foregroundColor(palette.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 8)
    }
}

private enum PondCollectionFocus: Hashable {
    case filter(PondCollectionFilter), grouping, species(String)
}

private struct PondCollectionFilters: View {
    let palette: PondCollectionPalette
    let unlocked: String
    @Binding var selection: PondCollectionFilter
    let focus: FocusState<PondCollectionFocus?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 3) {
                ForEach(PondCollectionFilter.allCases, id: \.self) { option in
                    let title = option.title(unlocked: unlocked)
                    let active = selection == option
                    Button {
                        selection = option
                        focus.wrappedValue = .filter(option)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .semibold))
                                .opacity(active ? 1 : 0)
                                .accessibilityHidden(true)
                            Text(title).font(.callout.weight(active ? .semibold : .medium))
                        }
                        .foregroundColor(active ? palette.mint : palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(PondCollectionButtonStyle(palette: palette, selected: active, focused: focus.wrappedValue == .filter(option)))
                    .focused(focus, equals: .filter(option))
                    .keyboardShortcut(KeyEquivalent(Character(String(option.rawValue + 1))), modifiers: [.command, .option])
                    .accessibilityLabel(Text("筛选：\(title)"))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .help(Text("\(title)（⌘⌥\(option.rawValue + 1)）"))
                }
            }
            .padding(3)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
            Text("Tab 移动焦点 · 空格操作 · ⌘⌥1–3 筛选")
                .font(.caption2).foregroundColor(palette.muted)
        }
    }
}

private struct PondCollectionButtonStyle: ButtonStyle {
    let palette: PondCollectionPalette
    let selected: Bool
    let focused: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        return configuration.label
            .background(selected ? palette.mint.opacity(0.10) : .clear, in: shape)
            .overlay {
                shape.strokeBorder(focused ? palette.focus : selected ? palette.mint : .clear, lineWidth: focused ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.78 : 1)
    }
}

// MARK: - 无用户数据的双色预览

struct PondCollections_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            PondCollectionsPreview(light: false, width: 276, showsSpecies: false).previewDisplayName("深海 · 成就 · 276 pt")
            PondCollectionsPreview(light: true, width: 356, showsSpecies: false).previewDisplayName("日间 · 成就 · 356 pt")
            PondCollectionsPreview(light: false, width: 356, showsSpecies: true).previewDisplayName("深海 · 里程碑 · 356 pt")
            PondCollectionsPreview(light: true, width: 276, showsSpecies: true).previewDisplayName("日间 · 里程碑 · 276 pt")
        }
    }
}

private struct PondCollectionsPreview: View {
    let width: CGFloat
    let showsSpecies: Bool
    @StateObject private var model: Monitor
    @State private var selected: String? = "fry"

    init(light: Bool, width: CGFloat, showsSpecies: Bool) {
        self.width = width
        self.showsSpecies = showsSpecies
        let model = Monitor(preview: true)
        model.light = light
        _model = StateObject(wrappedValue: model)
    }

    private static let fixture: PondLog = {
        let stamp = Date(timeIntervalSince1970: 1_700_000_001)
        var log = PondLog()
        log.lifetime = 1_618
        log.career.keys = [49: 1_010, 36: 420, 0: 188]
        log.career.shortcuts = 390
        log.career.bestStreak = 5
        log.career.achievements = ["first": stamp, "hundred": stamp, "thousand": stamp]
        log.career.species = ["fry": stamp]
        return log
    }()

    var body: some View {
        // 与工作台相同：由外层提供滚动，两页内容都没有自己的滚动容器。
        ScrollView {
            Group {
                if showsSpecies {
                    PondSpeciesView(model: model, log: Self.fixture, selected: $selected)
                } else {
                    PondAchievementView(model: model, log: Self.fixture)
                }
            }
            .padding(8)
        }
        .frame(width: width, height: 520)
        .background(model.background)
        .previewLayout(.sizeThatFits)
    }
}
