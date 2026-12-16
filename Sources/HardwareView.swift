import AppKit
import SwiftUI

enum HardwareTab: String, CaseIterable {
    case kernel = "内核"
    case fan = "风扇"
    case temp = "温度"
    case screen = "屏幕"
    case clicks = "点击"
}

struct HardwareView: View {
    @ObservedObject var model: Monitor

    private var tab: Binding<HardwareTab> {
        Binding(get: { model.hardwareTab }, set: { model.hardwareTab = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("硬件与内核").font(.system(size: 18, weight: .bold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Text("本机只读 · 按需采样").font(.system(size: 11)).foregroundColor(model.muted)
            }
            CaiyuSegmented(model: model, options: HardwareTab.allCases.map { ($0.rawValue, $0) },
                           selection: tab, labelSize: 14)
                .accessibilityLabel("硬件工具")
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    switch model.hardwareTab {
                    case .kernel:
                        KernelTabView(model: model, active: isActive(.kernel))
                    case .fan:
                        FanView(model: model, fan: model.fan)
                    case .temp:
                        TemperatureView(model: model)
                    case .screen:
                        ScreenTabView(model: model, active: isActive(.screen))
                    case .clicks:
                        PointerTabView(model: model)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 2).padding(.bottom, 5)
            }
            .scrollIndicators(.visible)
            .id(model.hardwareTab)
        }
        .font(.system(size: 14))
        .accessibilityIdentifier("hardware.page")
    }

    private func isActive(_ item: HardwareTab) -> Bool {
        model.popoverVisible && model.page == AppPage.hardware && model.hardwareTab == item
    }
}

// MARK: - 内核与核心

@MainActor
final class KernelPanelModel: ObservableObject {
    @Published private(set) var summary = CoreSampler.Summary()
    @Published private(set) var info: KernelReading
    let preview: Bool
    private var sampler = CoreSampler()
    private var timer: Timer?

    init(preview: Bool) {
        self.preview = preview
        if preview {
            summary = CoreSampler.Summary(cores: [12, 8, 9, 6, 31, 24, 18, 9], kernel: 8, user: 18, idle: 74)
            info = .preview
        } else {
            info = .read()
            _ = sampler.sample()
        }
    }

    deinit { timer?.invalidate() }

    func coreKind(_ index: Int) -> String? {
        preview ? (index < 4 ? "E" : "P") : CoreSampler.kinds[index]
    }

    func start() {
        guard !preview, timer == nil else { return }
        sample()
        let newTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.sample() }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func sample() {
        summary = sampler.sampleDetailed()
        info = .read()
    }
}

private struct HardwareReadout: View {
    @ObservedObject var model: Monitor
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
            Text(value).font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(tint).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct KernelTabView: View {
    @ObservedObject var model: Monitor
    let active: Bool
    @StateObject private var panel: KernelPanelModel

    init(model: Monitor, active: Bool) {
        self.model = model
        self.active = active
        _panel = StateObject(wrappedValue: KernelPanelModel(preview: model.pond.isPreview))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            kernelCard
            coresCard
            memoryCard
            Text("内核态为系统调用、驱动与内核线程占用的 CPU 时间；逐核归属由 IORegistry 的 cluster-type 实测映射，不按核数猜测。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { if active { panel.start() } }
        .onDisappear { panel.stop() }
        .onChange(of: active) { value in
            if value { panel.start() } else { panel.stop() }
        }
    }

    private var kernelCard: some View {
        let summary = panel.summary
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Label("内核与 CPU", systemImage: "cpu").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                Text(panel.info.releaseText).font(.system(size: 11, weight: .medium)).foregroundColor(model.mint).monospacedDigit()
            }
            HStack(spacing: 10) {
                HardwareReadout(model: model, title: "已运行", value: panel.info.uptimeText, tint: model.ink)
                HardwareReadout(model: model, title: "负载 1 / 5 / 15 分", value: panel.info.loadText, tint: model.sky)
            }
            if let kernel = summary.kernel, let user = summary.user, let idle = summary.idle {
                GeometryReader { proxy in
                    let width = max(1, proxy.size.width)
                    let total = max(1, kernel + user + idle)
                    HStack(spacing: 1) {
                        RoundedRectangle(cornerRadius: 2).fill(model.apricot)
                            .frame(width: width * CGFloat(kernel) / CGFloat(total))
                        RoundedRectangle(cornerRadius: 2).fill(model.mint)
                            .frame(width: width * CGFloat(user) / CGFloat(total))
                        RoundedRectangle(cornerRadius: 2).fill(model.muted.opacity(0.2))
                    }
                }
                .frame(height: 7)
                .accessibilityHidden(true)
                HStack(spacing: 8) {
                    splitLegend("内核态", "\(kernel)%", model.apricot)
                    splitLegend("用户态", "\(user)%", model.mint)
                    splitLegend("空闲", "\(idle)%", model.muted)
                }
            } else {
                Text(panel.preview ? "等待 CPU 时间片样本…" : "正在取得第一组 CPU 时间片…")
                    .font(.system(size: 11)).foregroundColor(model.muted)
            }
            Text("内核态与用户态来自两次 CPU tick 采样之差；采样只在本页打开时每秒进行。")
                .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private func splitLegend(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(title).font(.system(size: 10)).foregroundColor(model.muted)
            Text(value).font(.system(size: 10, weight: .semibold)).monospacedDigit()
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var coresCard: some View {
        let values = panel.summary.cores
        let known = values.compactMap { $0 }
        let average = known.isEmpty ? nil : Int((Double(known.reduce(0, +)) / Double(known.count)).rounded())
        let pValues = values.enumerated().compactMap { panel.coreKind($0.offset) == "P" ? $0.element : nil }
        let eValues = values.enumerated().compactMap { panel.coreKind($0.offset) == "E" ? $0.element : nil }
        func averageText(_ list: [Int]) -> String? {
            guard !list.isEmpty else { return nil }
            return "\(Int((Double(list.reduce(0, +)) / Double(list.count)).rounded()))%"
        }
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("逐核负载", systemImage: "square.grid.3x3.topleft.filled").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                Text(average.map { "平均 \($0)%" } ?? "采样中…")
                    .font(.system(size: 12, weight: .medium)).foregroundColor(model.muted).monospacedDigit()
            }
            if let p = averageText(pValues), let e = averageText(eValues) {
                HStack(spacing: 6) {
                    StatusChip(text: "P 性能核 \(p)", icon: "bolt.fill", color: model.apricot)
                    StatusChip(text: "E 能效核 \(e)", icon: "leaf.fill", color: model.mint)
                }
            } else if !values.isEmpty {
                Text("本机未提供可验证的 P/E 归属，按核心编号显示。")
                    .font(.system(size: 11)).foregroundColor(model.muted)
            }
            if values.isEmpty {
                Text("正在读取逐核占用…").font(.system(size: 12)).foregroundColor(model.muted)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 40), spacing: 5), count: 4), spacing: 6) {
                    ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                        coreCell(index: index, value: value)
                    }
                }
            }
            Text("P 为性能核、E 为能效核；读不到的归属会保留编号，不伪造核型。")
                .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private func coreCell(index: Int, value: Int?) -> some View {
        let kind = panel.coreKind(index)
        let label = kind.map { "\($0)\(index)" } ?? "#\(index)"
        let fraction = CGFloat(value ?? 0) / 100
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) {
                Text(label).font(.system(size: 10.5, weight: .semibold, design: .rounded)).foregroundColor(model.mint)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 1)
                Text(value.map { "\($0)%" } ?? "…").font(.system(size: 10.5, weight: .medium)).monospacedDigit()
                    .foregroundColor(value == nil ? model.muted : model.ink)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(model.muted.opacity(0.16))
                    Capsule().fill(model.mint.opacity(0.82)).frame(width: geometry.size.width * max(0.03, fraction))
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 5).padding(.vertical, 5)
        .background(model.mint.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.map { $0 == "P" ? "性能核" : "能效核" } ?? "核心") \(index)")
        .accessibilityValue(value.map { "\($0)%" } ?? "采样中")
    }

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("内存与热状态", systemImage: "memorychip").font(.system(size: 15, weight: .semibold))
            HStack(spacing: 10) {
                HardwareReadout(model: model, title: "常驻内存", value: KernelReading.bytes(panel.info.wiredBytes), tint: model.sky)
                HardwareReadout(model: model, title: "压缩内存", value: KernelReading.bytes(panel.info.compressedBytes), tint: model.mint)
            }
            HStack(spacing: 10) {
                HardwareReadout(model: model, title: "交换空间", value: panel.info.swapText, tint: model.apricot)
                HardwareReadout(model: model, title: "热状态", value: panel.info.thermal + (panel.info.lowPower ? " · 低电量" : ""), tint: model.ink)
            }
            Text("内存来自 host_statistics64，交换来自 vm.swapusage，热状态来自系统 thermalState。")
                .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }
}

// MARK: - 屏幕、帧率与亮度时间流

@MainActor
final class ScreenMetricsModel: ObservableObject {
    @Published private(set) var display: DisplayReading
    @Published private(set) var fps: Double?
    @Published private(set) var failure = ""
    @Published private(set) var running = false
    let preview: Bool
    private var probe: FrameRateProbe?
    private var generation = 0
    private var keepAlive = false

    init(preview: Bool) {
        self.preview = preview
        display = preview ? DisplayReading(brightness: 62, modeHz: 120, maximumHz: 120, builtIn: true) : .read()
        if preview { fps = 119.8 }
    }

    deinit { probe?.cancel() }

    func start() {
        guard !preview, !running else { return }
        running = true
        keepAlive = true
        generation += 1
        display = .read()
        schedule(generation)
    }

    func stop() {
        keepAlive = false
        running = false
        generation += 1
        probe?.cancel()
        probe = nil
    }

    func toggle() {
        if running || keepAlive { stop() } else { start() }
    }

    private func schedule(_ token: Int) {
        guard keepAlive, token == generation else { return }
        let newProbe = FrameRateProbe()
        probe = newProbe
        newProbe.start(duration: 1.0) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, token == self.generation, self.keepAlive else { return }
                self.probe = nil
                switch result {
                case .success(let value):
                    self.fps = value
                    self.failure = ""
                case .failure(let error):
                    self.fps = nil
                    self.failure = error.message
                }
                self.display = .read()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    self?.schedule(token)
                }
            }
        }
    }

    var frameTimeText: String {
        guard let fps, fps > 0 else { return "—" }
        return String(format: "%.1f ms", 1000 / fps)
    }
}

struct ScreenTabView: View {
    @ObservedObject var model: Monitor
    let active: Bool
    @StateObject private var metrics: ScreenMetricsModel
    @State private var confirmClear = false

    init(model: Monitor, active: Bool) {
        self.model = model
        self.active = active
        _metrics = StateObject(wrappedValue: ScreenMetricsModel(preview: model.pond.isPreview))
    }

    private var visiblePoints: [BrightnessPoint] {
        model.brightnessHistory.recent(now: model.activityDate)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            screenCard
            timelineCard
        }
        .onAppear {
            if let level = metrics.display.brightness, !metrics.preview { model.recordBrightness(level, at: model.activityDate) }
            if active && !metrics.preview { metrics.start() }
        }
        .onDisappear { metrics.stop() }
        .onChange(of: active) { value in
            if metrics.preview { return }
            if value { metrics.start() } else { metrics.stop() }
        }
        .onReceive(metrics.$display) { reading in
            guard !metrics.preview, let level = reading.brightness else { return }
            model.display = reading
            model.recordBrightness(level, at: model.activityDate)
        }
        .alert("清除亮度历史？", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) { model.clearBrightnessHistory() }
        } message: {
            Text("只删除本机保存的亮度时间点，不影响其他记录。")
        }
    }

    private var screenCard: some View {
        let display = metrics.display
        let brightness = display.brightness.map { "\($0)%" } ?? "不可用"
        let fpsText: String = {
            if metrics.preview { return metrics.fps.map { String(format: "%.1f fps", $0) } ?? "—" }
            if metrics.running && metrics.fps == nil { return "测试中…" }
            return metrics.fps.map { String(format: "%.1f fps", $0) } ?? "未开始"
        }()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Label("显示与帧率", systemImage: "display").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                if metrics.preview {
                    Text("示例数据").font(.system(size: 11)).foregroundColor(model.muted)
                } else {
                    Button(metrics.running ? "暂停帧率" : "开始帧率") { metrics.toggle() }
                        .buttonStyle(PondActionStyle(model: model))
                        .help("连续采样约 1 秒的屏幕刷新回调；只在本页打开时运行")
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 9) {
                HardwareReadout(model: model, title: "当前亮度", value: brightness, tint: model.mint)
                HardwareReadout(model: model, title: "显示模式", value: display.frequency, tint: model.sky)
                HardwareReadout(model: model, title: "实时帧率", value: fpsText, tint: model.apricot)
                HardwareReadout(model: model, title: "帧间隔", value: metrics.frameTimeText, tint: model.ink)
            }
            if !metrics.failure.isEmpty && !metrics.preview {
                Text(metrics.failure).font(.system(size: 11)).foregroundColor(model.pondWarmInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(metrics.preview ? "示例显示 120 Hz 与 119.8 fps。" : "亮度来自内置屏；实时帧率是 CVDisplayLink 的显示刷新回调节奏，随系统自适应刷新率变化，不等于某个 App 的渲染帧率。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var timelineCard: some View {
        let points = visiblePoints
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("亮度时间流", systemImage: "chart.xyaxis.line").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                if !points.isEmpty {
                    Text("最近 \(points.count) 个点").font(.system(size: 11)).foregroundColor(model.muted).monospacedDigit()
                    if !metrics.preview {
                        Button("清除") { confirmClear = true }
                            .buttonStyle(.plain).font(.system(size: 11, weight: .medium))
                            .foregroundColor(model.mint)
                    }
                }
            }
            BrightnessTimeline(model: model, points: points, now: model.activityDate)
                .frame(height: 78)
            if let issue = model.brightnessIssue {
                Text(issue).font(.system(size: 12)).foregroundColor(model.pondWarmInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("应用运行期间每 60 秒与进入本页时采样；亮度变化即刻记录，平稳时每 5 分钟留点，最多保留 24 小时 / 512 点，断档不补值。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }
}

// MARK: - 触控板 / 鼠标点击

struct PointerTabView: View {
    @ObservedObject var model: Monitor

    private var today: PointerDay { model.pointerHistory.today(now: model.activityDate) }
    private var week: [PointerDay] { model.pointerHistory.week(ending: model.activityDate) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            todayCard
            sessionCard
            weekCard
            Text("macOS 只提供全局点击累计，不区分触控板与鼠标；只保存每日左/右/其他键次数，不记录坐标、时间细目或点击对象。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var todayCard: some View {
        let day = today
        let total = max(1, day.total)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Label("今日点击", systemImage: "hand.tap").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                Text("每 5 秒累计 · 仅本机").font(.system(size: 11)).foregroundColor(model.muted)
            }
            HStack(spacing: 8) {
                HardwareReadout(model: model, title: "左键", value: day.left.formatted(), tint: model.mint)
                HardwareReadout(model: model, title: "右键", value: day.right.formatted(), tint: model.apricot)
                HardwareReadout(model: model, title: "其他键", value: day.other.formatted(), tint: model.sky)
            }
            GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                HStack(spacing: 1) {
                    RoundedRectangle(cornerRadius: 2).fill(model.mint)
                        .frame(width: width * CGFloat(day.left) / CGFloat(total))
                    RoundedRectangle(cornerRadius: 2).fill(model.apricot)
                        .frame(width: width * CGFloat(day.right) / CGFloat(total))
                    RoundedRectangle(cornerRadius: 2).fill(model.sky.opacity(0.55))
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
            Text("今日合计 \(day.total.formatted()) 次 · 应用运行时按系统累计计数器增量记账。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var sessionCard: some View {
        let session = model.pointerSession
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("本次会话", systemImage: "computermouse").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                Text("系统累计基线").font(.system(size: 11)).foregroundColor(model.muted)
            }
            HStack(spacing: 8) {
                HardwareReadout(model: model, title: "左键", value: session.left.formatted(), tint: model.mint)
                HardwareReadout(model: model, title: "右键", value: session.right.formatted(), tint: model.apricot)
                HardwareReadout(model: model, title: "其他键", value: session.other.formatted(), tint: model.sky)
            }
            Text("合计 \(session.total.formatted()) 次 · 首次启动只建立基线，不把系统历史点击算入今日。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var weekCard: some View {
        let days = week
        let peak = max(1, days.map(\.total).max() ?? 1)
        let total = days.reduce(0) { $0 + $1.total }
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("近 7 天", systemImage: "chart.bar.fill").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                Text("合计 \(total.formatted()) 次").font(.system(size: 11)).foregroundColor(model.muted).monospacedDigit()
            }
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(days) { day in
                    let leftHeight = day.total == 0 ? 0 : max(1.5, 44 * CGFloat(day.left) / CGFloat(peak))
                    let rightHeight = day.total == 0 ? 0 : max(1.5, 44 * CGFloat(day.right) / CGFloat(peak))
                    let otherHeight = day.total == 0 ? 0 : max(1.5, 44 * CGFloat(day.other) / CGFloat(peak))
                    VStack(spacing: 4) {
                        VStack(spacing: 1) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 2).fill(model.sky.opacity(0.6)).frame(height: otherHeight)
                            RoundedRectangle(cornerRadius: 2).fill(model.apricot).frame(height: rightHeight)
                            RoundedRectangle(cornerRadius: 2).fill(model.mint).frame(height: leftHeight)
                        }
                        .frame(height: 44, alignment: .bottom)
                        Text("\(Calendar.current.component(.day, from: day.day))")
                            .font(.system(size: 10).monospacedDigit()).foregroundColor(model.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Calendar.current.component(.day, from: day.day)) 日，左键 \(day.left) 次，右键 \(day.right) 次，其他 \(day.other) 次")
                }
            }
            HStack(spacing: 10) {
                legendDot(model.mint, "左键")
                legendDot(model.apricot, "右键")
                legendDot(model.sky.opacity(0.6), "其他键")
                Spacer(minLength: 0)
                Text("按日期显示").font(.system(size: 10)).foregroundColor(model.muted)
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(title).font(.system(size: 10)).foregroundColor(model.muted)
        }
    }
}
