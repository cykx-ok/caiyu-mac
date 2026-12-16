import SwiftUI

struct PondView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var pond: Pond
    @Binding var tab: Int
    var fixedDate: Date?
    var onHeatmapInteraction: ((Bool, Int?) -> Void)?

    @State private var showingSample = false
    @State private var sampleDate = Date()
    @State private var sampleLog: PondLog?
    @State private var selectedSpecies: String?
    @State private var selectedHour: Int?
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.pondStaticPreview) private var staticPreview
    private var reduced: Bool { systemReduced || staticPreview }

    private var scope: PondLog.Range { PondLog.Range(rawValue: model.pondRange) ?? .today }
    private var log: PondLog { showingSample ? sampleLog ?? PondLog() : pond.log }
    private var isSample: Bool { showingSample || (pond.isPreview && pond.log.lifetime > 0) }

    private static let tabs = [("概览", 0), ("热力图", 1), ("成就", 2), ("里程碑", 3), ("报告", 4)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            toolbar
            if tab <= 1 { rangeControls }
            if let fixedDate {
                scrollContents(now: showingSample ? sampleDate : fixedDate)
            } else {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    scrollContents(now: showingSample ? sampleDate : context.date)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .transaction { if reduced { $0.animation = nil; $0.disablesAnimations = true } }
        .onChange(of: model.pondRange) { _ in selectedHour = nil }
        .onReceive(model.openPond) { _ in
            if !pond.isPreview { showingSample = false }
        }
        .onAppear {
            if !pond.isPreview { pond.refreshPermissionState() }
        }
    }

    private var toolbar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("键盘记录").font(.system(size: 18, weight: .bold, design: .rounded)).accessibilityAddTraits(.isHeader)
                    Label(isSample ? "示例 · 不记录" : pond.recordingStatus.title, systemImage: statusIcon)
                        .font(.system(size: 10, weight: .medium)).foregroundColor(statusInk)
                        .accessibilityIdentifier("pond.recording-status")
                }
                Spacer(minLength: 3)
                if !pond.isPreview {
                    Button {
                        toggleSample()
                    } label: {
                        Image(systemName: showingSample ? "arrow.uturn.backward" : "eye")
                    }
                    .buttonStyle(PondActionStyle(model: model))
                    .accessibilityLabel(showingSample ? "返回我的记录" : "查看示例数据")
                    .help(showingSample ? "返回我的记录" : "浏览独立样本，不需要授权")
                    if !showingSample {
                        Button {
                            toggleRecording()
                        } label: {
                            Label(recordingAction, systemImage: pond.enabled ? "pause.fill" : "play.fill")
                        }
                        .buttonStyle(PondActionStyle(model: model, prominent: !pond.enabled))
                        .keyboardShortcut("k", modifiers: [.command, .shift])
                        .accessibilityHint("只在你主动开启时申请输入监控。")
                    }
                }
            }
            if showingSample && pond.enabled {
                Text("这是独立示例。你已开启的真实统计仍在后台运行。")
                    .font(.caption2).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            if pond.needsPermission && !showingSample {
                Button("打开「输入监控」设置 ↗") {
                    guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") else { return }
                    NSWorkspace.shared.open(url)
                }
                .buttonStyle(.link).font(.caption)
            }
            CaiyuSegmented(model: model, options: Self.tabs, selection: $tab)
                .accessibilityLabel("键盘记录页面")
        }
    }

    private var rangeControls: some View {
        HStack(spacing: 8) {
            Text("查看范围").font(.caption).foregroundColor(model.muted)
            Spacer(minLength: 4)
            CaiyuSegmented(model: model, options: PondLog.Range.allCases.map { ($0.title, $0.rawValue) }, selection: $model.pondRange, compact: true)
                .frame(maxWidth: 194)
                .accessibilityLabel("统计范围")
        }
    }

    private var statusIcon: String {
        if isSample || pond.isPreview { return "testtube.2" }
        switch pond.recordingStatus {
        case .active: return "circle.fill"
        case .paused: return "pause.circle"
        case .needsPermission: return "lock"
        default: return "circle.dashed"
        }
    }

    private var statusInk: Color {
        isSample || pond.needsPermission ? model.pondWarmInk : pond.enabled ? model.mint : model.muted
    }

    private var recordingAction: String {
        if pond.enabled { return "暂停" }
        return pond.recordingStatus == .paused || pond.needsPermission ? "继续统计" : "开启统计"
    }

    private func toggleRecording() {
        if pond.enabled { pond.pause() } else { pond.start() }
    }

    private func toggleSample() {
        if !showingSample {
            sampleDate = fixedDate ?? Date()
            sampleLog = PondLog.workspaceSample(now: sampleDate)
        }
        showingSample.toggle()
        selectedSpecies = nil
        selectedHour = nil
    }

    private func scrollContents(now: Date) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    Color.clear.frame(height: 0).accessibilityHidden(true).id("pond-top")
                    switch tab {
                    case 1: PondHeatmap(model: model, log: log, scope: scope, now: now, onInteraction: onHeatmapInteraction)
                    case 2: PondAchievementView(model: model, log: log)
                    case 3: PondSpeciesView(model: model, log: log, selected: $selectedSpecies)
                    case 4: PondReportView(model: model, log: log, now: now, sample: isSample || pond.isPreview)
                    default: overview(now: now)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 2).padding(.bottom, 7)
            }
            .scrollIndicators(.visible)
            .onChange(of: tab) { _ in proxy.scrollTo("pond-top", anchor: .top) }
            .onReceive(model.openPond) { _ in proxy.scrollTo("pond-top", anchor: .top) }
        }
    }

    private func overview(now: Date) -> some View {
        let data = log.data(for: scope, now: now)
        let count = scope == .lifetime ? log.lifetime : data.total
        let habits = Habits(day: data, career: scope == .lifetime ? log.career : nil)
        return VStack(alignment: .leading, spacing: 11) {
            summaryCard(count: count, data: data, habits: habits)
            if count == 0 { emptyCard }
            if count > 0 && data.total == 0 {
                Text("这份旧记录只有累计总数，没有键位或时段明细。")
                    .font(.caption).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            if habits.peakHour != nil { rhythm(hours: data.hours, now: now) }
            if count > 0 { composition(habits) }
            if !isSample && !pond.news.isEmpty { unlocks }
            if let storageIssue = pond.storageIssue {
                Label(storageIssue, systemImage: "externaldrive.badge.exclamationmark")
                    .font(.caption).foregroundColor(model.pondWarmInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(9).background(model.apricot.opacity(0.10), in: RoundedRectangle(cornerRadius: 9))
            }
            Text("只在本机保存键位与时段汇总；不保存输入内容、顺序或应用名。")
                .font(.caption).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func summaryCard(count: Int, data: PondLog.Day, habits: Habits) -> some View {
        let leader = data.counts.max { $0.value < $1.value }?.key
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("KEYBOARD LOG  ·  \(scope.title.uppercased())")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.15).foregroundColor(model.mint)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(count.formatted()).font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.58)
                        Text("次记录").font(.caption).foregroundColor(model.muted)
                    }.accessibilityElement(children: .combine)
                    Text(leader.map { "最常用 · \(Pond.name($0, windows: model.keyboardLayout == 1))" } ?? "开始记录后，这里会出现你的键盘画像")
                        .font(.caption.weight(.medium)).foregroundColor(model.muted)
                }
                Spacer(minLength: 0)
                KeyboardLogMotif(model: model)
                    .frame(width: 91, height: 67)
                    .background(model.mint.opacity(model.light ? 0.07 : 0.08), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
            }
            HStack(spacing: 5) {
                summaryMetric("键位覆盖", value: "\(habits.distinct) 键")
                summaryMetric("常见类别", value: habits.parts.filter { $0.count > 0 }.max(by: { $0.count < $1.count })?.name ?? "—")
                summaryMetric("阶段", value: "Lv.\(log.stage + 1)")
            }
            HStack(spacing: 7) {
                CaiyuProgress(model: model, value: log.progress, total: 1, height: 4).accessibilityHidden(true)
                Text(log.next.map { "距 Lv.\(log.stage + 2) 还差 \(($0 - log.lifetime).formatted())" } ?? "已达最高等级")
                    .font(.system(size: 9, weight: .medium)).foregroundColor(model.muted).fixedSize()
            }
            Button { tab = 1 } label: { Label("查看键盘热力图", systemImage: "keyboard") }
                .buttonStyle(PondActionStyle(model: model))
                .accessibilityIdentifier("pond.open-heatmap")
        }
        .padding(12)
        .background {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 16).fill(model.surface.opacity(model.light ? 0.96 : 0.92))
                RadialGradient(colors: [model.mint.opacity(model.light ? 0.12 : 0.15), .clear],
                               center: .topTrailing, startRadius: 2, endRadius: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(model.mint.opacity(0.18), lineWidth: 1))
        .accessibilityIdentifier("pond.overview.summary")
    }

    private func summaryMetric(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 9)).foregroundColor(model.muted)
            Text(value).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 7).padding(.vertical, 6)
        .background(model.mint.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label("这个范围暂无记录", systemImage: "chart.bar.xaxis").font(.subheadline.weight(.semibold))
            Text(pond.isPreview ? "当前显示空记录示例；可从试用选项恢复样本。" :
                    pond.enabled ? "有效敲击会累计成记录；长按重复和系统安全输入不计。" :
                    "没记录不等于没敲过。你可以先看示例，再决定是否授权统计。")
                .font(.caption).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            if !pond.isPreview && !showingSample {
                Button("查看示例") { toggleSample() }.buttonStyle(PondActionStyle(model: model))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 13, padding: 11, shadow: false)
    }

    private func composition(_ habits: Habits) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label("按键构成", systemImage: "circle.grid.2x2").font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(habits.distinct) 个不同键位").font(.caption).foregroundColor(model.muted)
            }
            ForEach(habits.parts.filter { $0.count > 0 }.sorted { $0.count > $1.count }.prefix(4)) { part in
                VStack(spacing: 3) {
                    HStack {
                        Text(part.name)
                        Spacer()
                        Text("\(part.count.formatted()) · \(habits.percent(part.count).formatted(.number.precision(.fractionLength(0...1))))%")
                            .monospacedDigit().foregroundColor(model.muted)
                    }.font(.caption)
                    GeometryReader { proxy in
                        Capsule().fill(model.hairline)
                            .overlay(alignment: .leading) {
                                Capsule().fill(Color(hex: model.light ? part.light : part.dark))
                                    .frame(width: max(2, proxy.size.width * min(1, CGFloat(part.count) / CGFloat(max(1, habits.total)))))
                            }
                    }.frame(height: 4).accessibilityHidden(true)
                }
            }
        }
        .caiyuCard(model, radius: 13, padding: 10, shadow: false)
    }

    private var unlocks: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("刚刚解锁").font(.caption.weight(.semibold))
            ForEach(Array(pond.news.enumerated()), id: \.offset) { _, text in
                Label(text, systemImage: "checkmark.seal").font(.caption).foregroundColor(model.pondWarmInk)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 13, padding: 10, shadow: false)
    }

    private func rhythm(hours: [Int], now: Date) -> some View {
        let high = hours.max() ?? 1
        let peaks = hours.indices.filter { hours[$0] == high }
        let shown = selectedHour ?? peaks.first
        let shownNote: String = {
            guard let shown else { return "暂无时段记录" }
            if scope == .today && shown > Calendar.current.component(.hour, from: now) { return "\(shown) 时 · 尚未到达" }
            if hours[shown] == 0 { return "\(shown) 时 · 无记录" }
            if selectedHour == nil && peaks.count > 1 { return "\(peaks.count) 个时段并列峰值" }
            return "\(shown) 时 · \(hours[shown].formatted()) 次"
        }()
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label(scope == .today ? "今日时段分布" : "时段分布", systemImage: "chart.bar.xaxis").font(.subheadline.weight(.semibold))
                Spacer(minLength: 3)
                Text(shownNote).font(.caption).monospacedDigit().foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.75)
            }
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(hours.indices, id: \.self) { hour in
                    let count = hours[hour]
                    Button { selectedHour = selectedHour == hour ? nil : hour } label: {
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(hour == selectedHour || selectedHour == nil && peaks.contains(hour) ? model.apricot : count > 0 ? model.mint : model.hairline)
                                .frame(height: count == 0 ? 2 : 4 + 24 * CGFloat(count) / CGFloat(high))
                                .overlay(alignment: .top) {
                                    if hour == shown { Capsule().fill(model.ink).frame(height: 1) }
                                }
                        }
                        .frame(maxWidth: .infinity).frame(height: 30).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help("\(hour) 时 · \(count.formatted()) 次")
                    .accessibilityLabel("\(hour) 时，\(count.formatted()) 次")
                    .accessibilityAddTraits(hour == shown ? .isSelected : [])
                }
            }
            HStack { Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("23") }
                .font(.caption2).monospacedDigit().foregroundColor(model.muted).accessibilityHidden(true)
        }
        .caiyuCard(model, radius: 13, padding: 11, shadow: false)
    }
}

/// 键盘记录与桌面卡上的中性键帽图案：不沿用已下线的鱼缸插画。
struct KeyboardLogMotif: View {
    @ObservedObject var model: Monitor
    var compact = false

    var body: some View {
        GeometryReader { geometry in
            let pad: CGFloat = compact ? 6 : 8
            let gap: CGFloat = compact ? 3 : 4
            let width = max(6, (geometry.size.width - pad * 2 - gap * 2) / 3)
            let height = max(6, (geometry.size.height - pad * 2 - gap) / 2)
            VStack(spacing: gap) {
                HStack(spacing: gap) {
                    keycap("⌘", width: width, height: height, accent: true)
                    keycap("A", width: width, height: height)
                    keycap("S", width: width, height: height)
                }
                HStack(spacing: gap) {
                    keycap("⌥", width: width, height: height)
                    keycap("空格", width: width, height: height)
                    keycap("↵", width: width, height: height, accent: true)
                }
            }
            .padding(pad)
        }
    }

    private func keycap(_ text: String, width: CGFloat, height: CGFloat, accent: Bool = false) -> some View {
        let radius = compact ? 4.0 : 5.0
        return Text(text)
            .font(.system(size: max(6.5, height * 0.44), weight: .semibold, design: .rounded))
            .foregroundColor(accent ? model.mint : model.ink.opacity(0.76))
            .lineLimit(1).minimumScaleFactor(0.55)
            .frame(width: width, height: height)
            .background(accent ? model.mint.opacity(model.light ? 0.14 : 0.17)
                               : model.surface.opacity(model.light ? 0.9 : 0.76),
                        in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(accent ? model.mint.opacity(0.38) : model.hairline, lineWidth: 1))
    }
}

/// 键盘记录操作按钮：实心前景对比、独立于选中态的键盘描边和减弱动态。
struct PondActionStyle: ButtonStyle {
    let model: Monitor
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        ActionLabel(model: model, prominent: prominent, configuration: configuration)
    }

    private struct ActionLabel: View {
        @ObservedObject var model: Monitor
        let prominent: Bool
        let configuration: Configuration
        @Environment(\.isFocused) private var focused

        var body: some View {
            configuration.label
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 8).frame(minHeight: 27)
                .foregroundColor(prominent && model.light ? .white : prominent ? Color(hex: 0x10273D) : model.mint)
                .background(prominent ? model.mint : model.mint.opacity(configuration.isPressed ? 0.16 : 0.08), in: RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(focused ? model.ink : prominent ? .clear : model.hairline, lineWidth: focused ? 2 : 1))
                .contentShape(RoundedRectangle(cornerRadius: 7))
        }
    }
}
