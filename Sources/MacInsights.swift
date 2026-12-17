import AppKit
import SwiftUI

struct MacInsightsView: View {
    @ObservedObject var model: Monitor
    @ObservedObject private var pond: Pond
    @State private var appRange = InsightRange.today
    @State private var networkRange = InsightRange.today
    @State private var bySwitches = false
    @State private var query = ""
    @State private var hoverAge: TimeInterval?
    @State private var reviewExportMessage = ""

    init(model: Monitor) {
        _model = ObservedObject(wrappedValue: model)
        _pond = ObservedObject(wrappedValue: model.pond)
    }

    var body: some View {
        VStack(spacing: 10) {
            CaiyuSegmented(model: model, options: InsightTab.allCases.map { ($0.rawValue, $0) },
                           selection: $model.insightTab, labelSize: 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    switch model.insightTab {
                    case .today:
                        if model.recordsActivity {
                            todayCard(model.activity.dayFor(model.activityDate))
                            weekCard
                            reviewCard
                        } else { activityPrompt }
                        resources
                    case .apps:
                        if model.recordsActivity { applications } else { activityPrompt }
                    case .network:
                        liveNetwork
                        networkTotals
                        if model.networkConnection.available && model.networkConnection.interface == "Wi‑Fi" {
                            WiFiSignalCard(model: model)
                        }
                        networkOptions
                    }
                    utilities
                    note("记录只留在本机，最多保留 30 天。可在设置中暂停、导出或清除。")
                }
                .padding(.horizontal, 2).padding(.bottom, 4)
            }
            .scrollIndicators(.visible)
            .id(model.insightTab)
        }
        .font(.system(size: 14))
        .accessibilityIdentifier("insights.page")
    }

    private func heading(_ title: String, icon: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon).foregroundColor(model.mint).accessibilityHidden(true)
            Text(title).font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundColor(model.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func metric(_ title: String, _ value: String, tint: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundColor(tint ?? model.muted)
            Text(value).font(.system(size: model.insightTab == .network ? 15 : 17, weight: .semibold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func toggle(_ title: String, _ binding: Binding<Bool>) -> some View {
        HStack {
            Text(title).fontWeight(.medium)
            Spacer()
            CaiyuSwitch(model: model, label: title, isOn: binding)
        }
    }

    private func period(_ binding: Binding<InsightRange>) -> some View {
        CaiyuSegmented(model: model, options: InsightRange.allCases.map { ($0.label, $0) },
                       selection: binding, compact: true, labelSize: 13)
    }

    private var activityPrompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading("用机记录", icon: "clock")
            if let issue = model.activityStorageIssue {
                note(issue + " 请打开设置 → 活动与网络。")
            } else {
                Text("看看时间花在哪些应用上，以及一天里最活跃的时段。")
                    .fixedSize(horizontal: false, vertical: true)
                note("从开启起统计前台用时、切换、空闲和屏幕唤醒。不读窗口标题、网页地址或输入内容。")
                toggle("应用与屏幕统计", $model.trackingActivity)
                    .accessibilityIdentifier("insights.enableActivity")
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private func todayCard(_ day: DailyActivity) -> some View {
        let switches = day.apps.values.reduce(0) { $0 + $1.activations }
        let peak = day.hourlyActive.max() ?? 0
        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                heading("今日用机", icon: "macbook")
                Spacer()
                note(model.pond.isPreview ? "示例数据" : "仅本机")
            }
            HStack(spacing: 8) {
                metric("活跃时长", ActivityFormatting.duration(day.activeSeconds), tint: model.mint)
                metric("空闲时长", ActivityFormatting.duration(day.idleSeconds))
            }
            HStack(spacing: 8) {
                metric("开屏次数", "\(day.screenWakes) 次", tint: model.pondWarmInk)
                metric("应用切换", "\(switches) 次")
            }
            if !model.workApps.isEmpty {
                workTime(day.apps.workSeconds(for: model.workApps))
            }
            Divider()
            HStack {
                Text("活跃时段").fontWeight(.medium)
                Spacer(minLength: 4)
                if peak > 0, let hour = day.hourlyActive.firstIndex(of: peak) {
                    note("最活跃 \(hour) 时 · \(ActivityFormatting.duration(peak))")
                } else { note("等待首次活跃记录") }
            }
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(day.hourlyActive.indices, id: \.self) { hour in
                    let seconds = day.hourlyActive[hour]
                    let label = "\(hour) 时 · \(ActivityFormatting.duration(seconds))"
                    bar(seconds, max: peak, highlight: seconds == peak, height: 44)
                        .help(label).accessibilityLabel(label)
                }
            }.frame(height: 44, alignment: .bottom)
            HStack {
                Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("23")
            }.font(.system(size: 11).monospacedDigit()).foregroundColor(model.muted).accessibilityHidden(true)
            if let top = day.appRanking.first {
                Button {
                    appRange = .today
                    query = ""
                    bySwitches = false
                    model.insightTab = .apps
                } label: {
                    HStack(spacing: 5) {
                        Text("用时最多 · \(top.name)").lineLimit(1)
                        Spacer(minLength: 4)
                        Text("全部 \(day.apps.count) 款").fixedSize()
                        Image(systemName: "chevron.right")
                    }.foregroundColor(model.mint).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private func bar(_ value: Int, max peak: Int, highlight: Bool, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(value == 0 ? model.hairline : highlight ? model.apricot : model.mint)
            .frame(maxWidth: .infinity)
            .frame(height: value == 0 ? 2 : max(4, height * CGFloat(value) / CGFloat(max(1, peak))))
    }

    private var weekCard: some View {
        let days = model.activity.week(ending: model.activityDate)
        let peak = days.map(\.activeSeconds).max() ?? 0
        let total = days.reduce(0) { $0 + $1.activeSeconds }
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                heading("近 7 天活跃", icon: "chart.bar.fill")
                Spacer(minLength: 3)
                note(ActivityFormatting.duration(total))
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days) { day in
                    let label = "\(day.id.formatted(date: .abbreviated, time: .omitted)) · 活跃 \(ActivityFormatting.duration(day.activeSeconds)) · 开屏 \(day.screenWakes) 次"
                    VStack(spacing: 4) {
                        bar(day.activeSeconds, max: peak, highlight: day.id == days.last?.id, height: 38)
                        note(day.id == days.last?.id ? "今天" : day.id.formatted(.dateTime.day()))
                    }
                    .help(label).accessibilityElement(children: .ignore).accessibilityLabel(label)
                }
            }
            note("开屏按屏幕唤醒计。连续 5 分钟无输入后计为空闲，息屏和睡眠不计入用机时长。")
        }
        .caiyuCard(model, shadow: false)
    }

    private struct ReviewDay: Identifiable {
        let id: Date
        let label: String
        let keys: Int
        let activeSeconds: Int
        let appCounts: [String: Int]
    }

    private var reviewDays: [ReviewDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.activityDate)
        return (0..<7).reversed().compactMap { offset -> ReviewDay? in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let day = pond.log.days[date]
            let active = model.activity.dayFor(date).activeSeconds
            return ReviewDay(id: date, label: offset == 0 ? "今天" : date.formatted(.dateTime.day()),
                             keys: day?.total ?? 0, activeSeconds: active, appCounts: day?.appCounts ?? [:])
        }
    }

    private var reviewCard: some View {
        let days = reviewDays
        let total = days.reduce(0) { $0 + $1.keys }
        let activeDays = days.filter { $0.keys > 0 }.count
        let peak = days.max { $0.keys < $1.keys }
        let peakValue = max(1, days.map(\.keys).max() ?? 1)
        let wpm = model.keyboardWPM
        let lifetime = pond.log.lifetime
        let streak = pond.log.career.streak
        let appTotals = days.reduce(into: [String: Int]()) { result, day in
            for (bundle, count) in day.appCounts { result[bundle, default: 0] += count }
        }
        let names = Dictionary(uniqueKeysWithValues: model.activity.dayFor(model.activityDate).apps.map { ($0.key, $0.value.name) })
        let topApps = appTotals.map { (names[$0.key] ?? $0.key, $0.value) }.sorted { $0.1 > $1.1 }.prefix(3)
        let summary = total == 0
            ? "本周还没有键盘记录。开启键盘监听并敲几个字后，这里会出现周报。"
            : "本周共敲 \(fmt(total)) 次，\(activeDays) 天有记录" +
              (peak.map { "，最活跃是\($0.label)（\(fmt($0.keys)) 次）" } ?? "") +
              (wpm.map { "；今日约 \($0) WPM" } ?? "") + "。"
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                heading("回顾 2.0 · 本周输入", icon: "sparkles")
                Spacer(minLength: 3)
                StatusChip(text: "连续 \(streak) 天", icon: "flame.fill", color: model.apricot)
            }
            HStack(alignment: .bottom, spacing: 7) {
                ForEach(days) { day in
                    VStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(day.keys > 0 ? model.mint.opacity(0.18 + 0.62 * Double(day.keys) / Double(peakValue)) : model.muted.opacity(0.12))
                            .frame(height: max(3, 34 * Double(day.keys) / Double(peakValue)))
                        Text(day.label).font(.system(size: 9, weight: .medium)).foregroundColor(day.label == "今天" ? model.mint : model.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .help("\(day.label)：\(fmt(day.keys)) 次按键")
                }
            }
            Text(summary).font(.system(size: 11.5)).foregroundColor(model.ink.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            if !topApps.isEmpty {
                HStack(spacing: 5) {
                    Text("键盘最常用").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    ForEach(Array(topApps.enumerated()), id: \.offset) { _, item in
                        StatusChip(text: "\(item.0) \(fmt(item.1))", icon: "keyboard", color: model.mint)
                    }
                    Spacer(minLength: 0)
                }
            }
            HStack(spacing: 6) {
                Button("导出周报 JSON") { exportReview(days: days) }
                    .buttonStyle(PondActionStyle(model: model, prominent: true))
                    .disabled(pond.isPreview)
                Spacer(minLength: 0)
                Text("累计 \(fmt(lifetime)) 次 · 只含计数").font(.system(size: 9.5)).foregroundColor(model.muted)
            }
            if !reviewExportMessage.isEmpty {
                Text(reviewExportMessage).font(.system(size: 10)).foregroundColor(model.muted).lineLimit(1)
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private func fmt(_ value: Int) -> String {
        NumberFormatter.localizedString(from: NSNumber(value: value), number: .decimal)
    }

    private func exportReview(days: [ReviewDay]) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Caiyu-Weekly-Review.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let df = ISO8601DateFormatter()
        let report: [String: Any] = [
            "format": "caiyu-weekly-review",
            "version": 1,
            "generatedAt": df.string(from: Date()),
            "lifetimeKeys": pond.log.lifetime,
            "streakDays": pond.log.career.streak,
            "todayWPM": model.keyboardWPM ?? NSNull(),
            "days": days.map { day in
                ["date": df.string(from: day.id), "keys": day.keys,
                 "activeSeconds": day.activeSeconds,
                 "apps": day.appCounts.mapValues { $0 }] as [String: Any]
            },
            "notes": ["只包含按键次数与活跃秒数，不包含输入内容。", "仅本机生成，不上传。"],
        ]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
            reviewExportMessage = "已导出：\(url.lastPathComponent)"
        }
    }

    private var resources: some View {
        let usage = model.usage
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                heading("系统资源", icon: "cpu")
                Spacer(minLength: 4)
                Button {
                    CommandCenterController.shared.show()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "rectangle.3.group.fill").font(.system(size: 9.5, weight: .semibold))
                        Text("全景调度台").font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundColor(model.mint)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(model.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(model.pond.isPreview)
                .help("全屏查看所有窗口与 CPU / 内存排行（⌥Space）")
            }
            HStack {
                metric("CPU", usage.cpu.map { "\($0)%" } ?? "—")
                metric("内存", usage.memory.map { "\($0)%" } ?? "—")
                metric("磁盘已用", usage.disk.map { "\($0)%" } ?? "—")
            }
            if usage.cpuHistory.count >= 2 || usage.memoryHistory.count >= 2 {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("CPU 近 1 分钟").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                        CaiyuSparkline(model: model, values: usage.cpuHistory, color: model.mint).frame(height: 24)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("内存近 1 分钟").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                        CaiyuSparkline(model: model, values: usage.memoryHistory, color: model.sky).frame(height: 24)
                    }
                }
                .padding(.top, 2)
            }
            if let free = usage.diskFreeBytes {
                note("数据卷可用空间  \(ActivityFormatting.bytes(free))")
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private var applications: some View {
        let summary = InsightSummary(model.activity, ending: model.activityDate, range: appRange)
        let ranked = summary.ranked(bySwitches: bySwitches)
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = ranked.filter { term.isEmpty || $0.name.localizedCaseInsensitiveContains(term) }
        let total = ranked.reduce(0) { $0 + (bySwitches ? $1.activations : $1.seconds) }
        return VStack(alignment: .leading, spacing: 11) {
            period($appRange)
            HStack(spacing: 6) {
                Text("\(ranked.count) 款应用").fontWeight(.semibold)
                Spacer(minLength: 0)
                CaiyuSegmented(model: model, options: [("用时", false), ("切换", true)],
                               selection: $bySwitches, compact: true, labelSize: 13).frame(width: 136)
            }
            if !model.workApps.isEmpty {
                workTime(summary.apps.workSeconds(for: model.workApps))
            }
            if ranked.isEmpty {
                note("还没有前台应用记录。切换到其他应用，用机一会儿后再来看。")
            } else {
                note("点公文包标记工作应用，按当前标记汇总所选时段。")
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundColor(model.muted)
                    TextField("搜索应用", text: $query).textFieldStyle(.plain)
                        .accessibilityIdentifier("insights.search")
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).accessibilityLabel("清空搜索")
                    }
                }
                .padding(8).background(model.muted.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                if filtered.isEmpty { note("没有匹配的应用，试试其他名称。") }
                LazyVStack(spacing: 14) {
                    ForEach(filtered) { app in
                        applicationRow(app, total: total)
                    }
                }
            }
            note("切换次数指进入前台的次数。用时只计活跃时间，不含后台、空闲或菜鱼自身。")
        }
        .caiyuCard(model, shadow: false)
    }

    private func workTime(_ seconds: Int) -> some View {
        HStack(spacing: 6) {
            Label("工作应用", systemImage: "briefcase.fill").foregroundColor(model.mint)
            Spacer(minLength: 2)
            Text(ActivityFormatting.duration(seconds)).fontWeight(.semibold).monospacedDigit()
        }
        .padding(8)
        .background(model.mint.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        .help("仅合计你标记的应用在前台活跃的时间，不是考勤或工作效率。")
    }

    private func applicationRow(_ app: AppActivity, total: Int) -> some View {
        let weight = CGFloat(bySwitches ? app.activations : app.seconds) / CGFloat(max(1, total))
        let duration = ActivityFormatting.duration(app.seconds)
        let selected = model.workApps.contains(app.id)
        return HStack(spacing: 10) {
            ApplicationIcon(id: app.id).frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(app.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 2)
                    Text(bySwitches ? "\(app.activations) 次" : duration)
                        .fontWeight(.semibold).monospacedDigit().fixedSize()
                }
                GeometryReader { geometry in
                    Capsule().fill(model.hairline).overlay(alignment: .leading) {
                        Capsule().fill(model.mint).frame(width: geometry.size.width * weight)
                    }
                }.frame(height: 4)
                HStack {
                    note(bySwitches ? "前台 \(duration)" : "切换 \(app.activations) 次")
                    Spacer()
                    note(String(format: "%.1f%%", Double(weight * 100)))
                }
            }.accessibilityElement(children: .combine)
            Button { model.toggleWorkApp(app.id) } label: {
                Image(systemName: selected ? "briefcase.fill" : "briefcase")
                    .foregroundColor(selected ? model.mint : model.muted)
                    .frame(width: 26, height: 32).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(selected ? "取消工作标记" : "标记为工作应用")
            .accessibilityLabel("\(app.name) 设为工作应用").accessibilityValue(selected ? "是" : "否")
        }
        .help("\(app.name) · \(app.id)\n前台 \(duration) · 切换 \(app.activations) 次")
    }

    private var liveNetwork: some View {
        let samples = model.networkHistory
        let path = model.networkConnection
        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                heading("实时网速", icon: "waveform.path")
                Spacer()
                Text(path.title).font(.system(size: 12, weight: .medium))
                    .foregroundColor(path.available ? model.mint : model.pondWarmInk)
            }
            HStack {
                metric("↓ 下载", model.speedText(model.usage.networkDown), tint: model.mint)
                metric("↑ 上传", model.speedText(model.usage.networkUp), tint: model.sky)
            }
            if samples.count > 1 {
                let end = model.activityDate
                let selected = hoverAge.flatMap { age in
                    samples.first { abs(end.timeIntervalSince($0.id) - age) <= 1.1 }
                }
                NetworkHistoryGraph(samples: samples, end: end, tint: model.mint, secondary: model.sky)
                    .overlay {
                        GeometryReader { proxy in
                            Color.clear.contentShape(Rectangle())
                                .onContinuousHover { phase in
                                    if case .active(let point) = phase {
                                        hoverAge = 120 * Double(1 - point.x / max(1, proxy.size.width))
                                    } else { hoverAge = nil }
                                }
                            if let selected {
                                Rectangle().fill(model.muted.opacity(0.65)).frame(width: 1)
                                    .offset(x: proxy.size.width * CGFloat(1 - end.timeIntervalSince(selected.id) / 120))
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                    .frame(height: 58)
                    .onDisappear { hoverAge = nil }
                NetworkReadout(model: model, label: selected?.id.formatted(date: .omitted, time: .standard) ?? "近 2 分钟峰值",
                               down: selected?.down ?? samples.map(\.down).max() ?? 0,
                               up: selected?.up ?? samples.map(\.up).max() ?? 0)
            } else {
                note(model.pathOffline ? "系统报告网络路径不可用。恢复后将重新采样。" : "正在采样，每 2 秒更新一次。")
            }
            Divider()
            toggle("菜单栏显示实时网速", $model.menuBarNetwork)
                .accessibilityIdentifier("insights.menuRate")
        }
        .caiyuCard(model, shadow: false)
    }

    private var networkOptions: some View {
        VStack(alignment: .leading, spacing: 10) {
            toggle("断网时通知", $model.networkAlerts)
            if !model.networkAlertMessage.isEmpty { note(model.networkAlertMessage) }
            note("曲线显示流量变化，零流量不代表断网。断连由 macOS 报告，不主动探测外网。")
        }
        .caiyuCard(model, shadow: false)
    }

    private var networkTotals: some View {
        VStack(alignment: .leading, spacing: 11) {
            if let issue = model.activityStorageIssue {
                heading("网络历史已暂停", icon: "pause.circle")
                note(issue + " 请打开设置 → 活动与网络。")
            } else {
                toggle("保存网络历史", $model.trackingNetwork)
                if model.recordsNetwork {
                    let summary = InsightSummary(model.activity, ending: model.activityDate, range: networkRange)
                    period($networkRange)
                    if summary.hasTraffic {
                        HStack {
                            metric("累计下载", ActivityFormatting.bytes(summary.downloaded))
                            metric("累计上传", ActivityFormatting.bytes(summary.uploaded))
                        }
                        if let down = summary.peakDown, let up = summary.peakUp {
                            NetworkReadout(model: model, label: "区间峰值", down: down, up: up)
                        }
                    } else { note("还没有有效的流量样本。") }
                    HStack {
                        metric("路径断开", "\(summary.disconnected) 次")
                        metric("不可用时长", ActivityFormatting.duration(summary.offlineSeconds))
                    }
                } else {
                    note("开启后按天汇总上下行流量、断连次数和时长。仅看实时网速无需开启。")
                }
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private var utilities: some View {
        HStack(spacing: 8) {
            Button {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            } label: { Label("活动监视器", systemImage: "waveform.path.ecg").frame(maxWidth: .infinity) }
            Button {
                if let url = URL(string: "x-apple.systempreferences:com.apple.Network") { NSWorkspace.shared.open(url) }
            } label: { Label("网络设置", systemImage: "wifi").frame(maxWidth: .infinity) }
        }
        .buttonStyle(PondActionStyle(model: model))
    }
}

private struct WiFiSignalCard: View {
    @ObservedObject var model: Monitor
    @State private var window = WiFiWindow()

    var body: some View {
        let visible = model.popoverVisible && !model.pond.isPreview
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Wi-Fi 信号", systemImage: "wifi").fontWeight(.medium)
                Spacer()
                Text(window.current.map { "\($0) dBm" } ?? "—").monospacedDigit().foregroundColor(model.mint)
            }
            Text(window.swing.map { "近 2 分钟信号波幅 \($0) dB · 仅反映无线信号变化" }
                ?? "仅在此页采样，信号越接近 0 越强。")
                .font(.system(size: 12)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
        .task(id: visible) {
            window = WiFiWindow()
            guard visible else { return }
            while !Task.isCancelled {
                let value = await Task.detached(priority: .utility) { WiFiWindow.readSignal() }.value
                guard !Task.isCancelled else { return }
                window.add(value, now: Date())
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }
}

// Keep Launch Services and icon lookups out of the two-second refresh path.
private struct ApplicationIcon: View {
    let id: String
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image { Image(nsImage: image).resizable() }
            else { Image(systemName: "app.fill").resizable() }
        }
        .accessibilityHidden(true)
        .onAppear {
            guard image == nil, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
            image = NSWorkspace.shared.icon(forFile: url.path)
        }
    }
}

struct NetworkReadout: View {
    @ObservedObject var model: Monitor
    let label: String
    let down: Double
    let up: Double

    private var pair: some View {
        HStack(spacing: 12) {
            Text("↓ \(Usage.rate(down))").foregroundColor(model.mint)
            Text("↑ \(Usage.rate(up))").foregroundColor(model.sky)
        }.lineLimit(1).minimumScaleFactor(0.86)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { Text(label); Spacer(minLength: 0); pair }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 4) { Text(label); pair }
        }
        .font(.system(size: 11.5, weight: .medium)).monospacedDigit()
        .foregroundColor(model.muted).accessibilityElement(children: .combine)
    }
}

struct NetworkHistoryGraph: View {
    let samples: [NetworkSample]
    let end: Date
    let tint: Color
    let secondary: Color

    var body: some View {
        Canvas { context, size in
            let maximum = max(1, samples.map { max($0.down, $0.up) }.max() ?? 1)
            for (key, color) in [(\NetworkSample.down, tint), (\NetworkSample.up, secondary)] {
                var path = Path()
                var previous: Date?
                for sample in samples {
                    let age = end.timeIntervalSince(sample.id)
                    guard (0...120).contains(age) else { continue }
                    let x = size.width * CGFloat(1 - age / 120)
                    let y = size.height - 2 - (size.height - 4) * CGFloat(sample[keyPath: key] / maximum)
                    let point = CGPoint(x: x, y: y)
                    // A missed tick is a gap, not a measured drop to zero.
                    if let previous, sample.id.timeIntervalSince(previous) < 3.5 { path.addLine(to: point) }
                    else { path.move(to: point) }
                    previous = sample.id
                }
                let style = StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round,
                                        dash: key == \NetworkSample.up ? [5, 3] : [])
                context.stroke(path, with: .color(color), style: style)
            }
        }
        .background(tint.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityLabel("近两分钟吞吐变化，实线为下载，虚线为上传")
    }
}
