import AppKit
import CoreGraphics
import CoreVideo
import SwiftUI

/// System-wide mouse-down totals since the current session began. No location, button
/// target, timing granularity or event stream is stored.
struct ClickCounters: Equatable {
    var left: UInt32 = 0
    var right: UInt32 = 0
    var other: UInt32 = 0

    var total: UInt64 { UInt64(left) + UInt64(right) + UInt64(other) }

    static func read() -> ClickCounters {
        ClickCounters(
            left: CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseDown),
            right: CGEventSource.counterForEventType(.combinedSessionState, eventType: .rightMouseDown),
            other: CGEventSource.counterForEventType(.combinedSessionState, eventType: .otherMouseDown)
        )
    }
}

struct BrightnessPoint: Codable, Equatable {
    var date: Date
    var level: Int
}

/// Sparse, local-only brightness timeline. Values are sampled while the Device tab is
/// open, recorded on meaningful changes or every five minutes, and pruned after 24h.
struct BrightnessHistory: Codable, Equatable {
    static let storage = "local.device.brightness.v1"
    static let window: TimeInterval = 24 * 3600
    static let maxPoints = 512
    static let steadyInterval: TimeInterval = 300

    var points: [BrightnessPoint] = []

    init() {}
    init(points: [BrightnessPoint]) { self.points = points }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decoded = try container.decode([BrightnessPoint].self, forKey: .points)
        guard decoded.count <= Self.maxPoints,
              decoded.allSatisfy({ (0...100).contains($0.level) && $0.date > .distantPast && $0.date < .distantFuture }),
              zip(decoded, decoded.dropFirst()).allSatisfy({ $0.date <= $1.date }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        points = decoded
    }

    @discardableResult
    mutating func record(_ level: Int, at date: Date) -> Bool {
        guard (0...100).contains(level), date > .distantPast, date < .distantFuture else { return false }
        let cutoff = date.addingTimeInterval(-Self.window)
        points.removeAll { $0.date < cutoff || $0.date > date }
        if let last = points.last {
            let elapsed = date.timeIntervalSince(last.date)
            if elapsed < 1 { return false }
            let delta = abs(level - last.level)
            if delta == 0 || (delta == 1 && elapsed < Self.steadyInterval) { return false }
        }
        points.append(BrightnessPoint(date: date, level: level))
        if points.count > Self.maxPoints { points.removeFirst(points.count - Self.maxPoints) }
        return true
    }

    func recent(now: Date) -> [BrightnessPoint] {
        let cutoff = now.addingTimeInterval(-Self.window)
        return points.filter { $0.date >= cutoff && $0.date <= now }
    }

    static func preview(now: Date) -> BrightnessHistory {
        var history = BrightnessHistory()
        let base: [(Double, Int)] = [
            (-24, 74), (-23, 74), (-22.6, 94), (-22, 94), (-20, 68), (-18, 64),
            (-16, 88), (-13, 86), (-11, 58), (-9, 56), (-7, 80), (-5, 76),
            (-3, 52), (-1.5, 46), (-0.6, 66), (-0.1, 62), (0, 62),
        ]
        history.points = base.map { BrightnessPoint(date: now.addingTimeInterval($0.0 * 3600), level: $0.1) }
        return history
    }
}

enum BrightnessHistoryStore {
    static func load(from defaults: UserDefaults?) -> (history: BrightnessHistory, issue: String?) {
        guard let defaults, let stored = defaults.object(forKey: BrightnessHistory.storage) else {
            return (BrightnessHistory(), nil)
        }
        do {
            guard let data = stored as? Data else { throw CocoaError(.fileReadCorruptFile) }
            return (try JSONDecoder().decode(BrightnessHistory.self, from: data), nil)
        } catch {
            return (BrightnessHistory(), "亮度历史存档无法读取，已暂停写入。清除后可重新记录。")
        }
    }

    static func save(_ history: BrightnessHistory, to defaults: UserDefaults?) {
        guard let defaults, let data = try? JSONEncoder().encode(history) else { return }
        defaults.set(data, forKey: BrightnessHistory.storage)
    }

    static func clear(from defaults: UserDefaults?) {
        defaults?.removeObject(forKey: BrightnessHistory.storage)
    }
}

private let frameRateCallback: CVDisplayLinkOutputCallback = { _, _, outputTime, _, _, context in
    guard let context else { return kCVReturnSuccess }
    let probe = Unmanaged<FrameRateProbe>.fromOpaque(context).takeUnretainedValue()
    probe.tick(hostTime: outputTime.pointee.hostTime)
    return kCVReturnSuccess
}

/// Short on-demand frame callback measurement. It reflects the display link cadence
/// requested by macOS, not an app-specific benchmark or GPU load.
final class FrameRateProbe {
    struct Failure: Error { let message: String }

    private var link: CVDisplayLink?
    private var timer: Timer?
    private var context: UnsafeMutableRawPointer?
    private let lock = NSLock()
    private var count = 0
    private var first: UInt64 = 0
    private var last: UInt64 = 0
    private var timebase = mach_timebase_info_data_t()

    deinit { cancel() }

    static func builtInDisplayID() -> CGDirectDisplayID? {
        let screens = NSScreen.screens.compactMap { screen -> (NSScreen, CGDirectDisplayID)? in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return (screen, number.uint32Value)
        }
        return (screens.first { CGDisplayIsBuiltin($0.1) != 0 } ?? screens.first)?.1
    }

    func start(duration: TimeInterval = 2, completion: @escaping (Result<Double, Failure>) -> Void) {
        cancel()
        guard let id = Self.builtInDisplayID() else {
            completion(.failure(Failure(message: "没有可测试的屏幕")))
            return
        }
        var newLink: CVDisplayLink?
        guard CVDisplayLinkCreateWithCGDisplay(id, &newLink) == kCVReturnSuccess, let newLink else {
            completion(.failure(Failure(message: "无法连接屏幕刷新信号")))
            return
        }
        mach_timebase_info(&timebase)
        lock.lock()
        count = 0; first = 0; last = 0
        lock.unlock()
        let retained = Unmanaged.passRetained(self).toOpaque()
        context = retained
        link = newLink
        CVDisplayLinkSetOutputCallback(newLink, frameRateCallback, retained)
        guard CVDisplayLinkStart(newLink) == kCVReturnSuccess else {
            link = nil
            releaseContext()
            completion(.failure(Failure(message: "无法启动帧率测试")))
            return
        }
        let probeTimer = Timer(timeInterval: max(0.5, duration), repeats: false) { [weak self] _ in
            guard let self else { return }
            completion(self.finish())
        }
        timer = probeTimer
        RunLoop.main.add(probeTimer, forMode: .common)
    }

    fileprivate func tick(hostTime: UInt64) {
        lock.lock()
        if count == 0 { first = hostTime }
        last = hostTime
        count += 1
        lock.unlock()
    }

    func cancel() {
        if let link { CVDisplayLinkStop(link) }
        link = nil
        timer?.invalidate()
        timer = nil
        lock.lock(); count = 0; first = 0; last = 0; lock.unlock()
        releaseContext()
    }

    private func releaseContext() {
        guard let context else { return }
        self.context = nil
        Unmanaged<FrameRateProbe>.fromOpaque(context).release()
    }

    private func finish() -> Result<Double, Failure> {
        if let link { CVDisplayLinkStop(link) }
        link = nil
        timer?.invalidate()
        timer = nil
        lock.lock()
        let ticks = count, start = first, end = last, base = timebase
        lock.unlock()
        releaseContext()
        guard let rate = Self.estimate(count: ticks, firstHost: start, lastHost: end,
                                       numer: base.numer, denom: base.denom) else {
            return .failure(Failure(message: "没有收到足够的屏幕刷新回调"))
        }
        return Self.validated(rate)
    }

    static func estimate(count: Int, firstHost: UInt64, lastHost: UInt64, numer: UInt32, denom: UInt32) -> Double? {
        guard count >= 2, lastHost > firstHost, numer > 0, denom > 0 else { return nil }
        let seconds = Double(lastHost - firstHost) * Double(numer) / Double(denom) / 1_000_000_000
        guard seconds > 0 else { return nil }
        let value = Double(count - 1) / seconds
        return value.isFinite && (1...360).contains(value) ? value : nil
    }

    static func validated(_ value: Double) -> Result<Double, Failure> {
        guard value.isFinite, (1...360).contains(value) else {
            return .failure(Failure(message: "帧率读数超出合理范围"))
        }
        return .success((value * 10).rounded() / 10)
    }
}

@MainActor
final class DevicePanelModel: ObservableObject {
    @Published private(set) var cores: [Int?] = []
    @Published private(set) var clicks = ClickCounters()
    @Published private(set) var display = DisplayReading()
    @Published private(set) var history: BrightnessHistory
    @Published private(set) var fps: Double?
    @Published private(set) var fpsFailure = ""
    @Published private(set) var measuringFPS = false
    @Published private(set) var storageIssue: String?

    let preview: Bool
    private let defaults: UserDefaults?
    private var sampler = CoreSampler()
    private var timer: Timer?
    private var probe: FrameRateProbe?

    init(preview: Bool, defaults: UserDefaults?, now: Date = Date()) {
        self.preview = preview
        self.defaults = defaults
        if preview {
            history = BrightnessHistory.preview(now: now)
            cores = [12, 8, 9, 6, 31, 24, 18, 9]
            display = DisplayReading(brightness: 62, modeHz: 120, maximumHz: 120, builtIn: true)
            clicks = ClickCounters(left: 12_842, right: 1_207, other: 86)
        } else {
            let loaded = BrightnessHistoryStore.load(from: defaults)
            history = loaded.history
            storageIssue = loaded.issue
            clicks = ClickCounters.read()
            display = DisplayReading.read()
            if display.brightness != nil, recordBrightness(at: Date()) {
                saveHistory()
            }
        }
    }

    func coreKind(_ index: Int) -> String? {
        if preview { return index < 4 ? "E" : "P" }
        return CoreSampler.kinds[index]
    }

    func start() {
        guard !preview, timer == nil else { return }
        _ = sampler.sample()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.sample() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        probe?.cancel()
        probe = nil
        measuringFPS = false
    }

    private func sample() {
        cores = sampler.sample()
        clicks = ClickCounters.read()
        display = DisplayReading.read()
        if display.brightness != nil, recordBrightness(at: Date()) {
            saveHistory()
        }
    }

    private func recordBrightness(at date: Date) -> Bool {
        guard storageIssue == nil, let level = display.brightness else { return false }
        return history.record(level, at: date)
    }

    private func saveHistory() {
        BrightnessHistoryStore.save(history, to: defaults)
    }

    func clearHistory() {
        history = BrightnessHistory()
        storageIssue = nil
        BrightnessHistoryStore.clear(from: defaults)
    }

    func measureFPS() {
        guard !preview, !measuringFPS else { return }
        measuringFPS = true
        fps = nil
        fpsFailure = ""
        let newProbe = FrameRateProbe()
        probe = newProbe
        newProbe.start(duration: 2) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.probe = nil
                self.measuringFPS = false
                switch result {
                case .success(let value): self.fps = value
                case .failure(let failure): self.fpsFailure = failure.message
                }
            }
        }
    }
}

struct DeviceTabView: View {
    @ObservedObject var model: Monitor
    @StateObject private var device: DevicePanelModel
    @State private var confirmClear = false

    init(model: Monitor) {
        self.model = model
        _device = StateObject(wrappedValue: DevicePanelModel(
            preview: model.pond.isPreview,
            defaults: model.pond.isPreview ? nil : model.localDataDefaults,
            now: model.activityDate
        ))
    }

    private var active: Bool { model.popoverVisible && model.page == 6 && model.insightTab == .device }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            coresCard
            screenCard
            clicksCard
            Text("设备页的逐核负载、亮度与帧率只在打开时采样；点击数为系统累计值，不记录点击位置。")
                .font(.system(size: 12)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { if active { device.start() } }
        .onDisappear { device.stop() }
        .onChange(of: active) { value in
            if value { device.start() } else { device.stop() }
        }
    }

    private var coresCard: some View {
        let values = device.cores.compactMap { $0 }
        let average = values.isEmpty ? nil : Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("逐核负载", systemImage: "cpu").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                Text(average.map { "平均 \($0)%" } ?? (device.preview ? "" : "采样中…"))
                    .font(.system(size: 12, weight: .medium)).foregroundColor(model.muted).monospacedDigit()
            }
            if device.cores.isEmpty {
                Text("正在读取逐核占用…").font(.system(size: 12)).foregroundColor(model.muted)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 6), count: 4), spacing: 7) {
                    ForEach(Array(device.cores.enumerated()), id: \.offset) { index, value in
                        coreCell(index: index, value: value)
                    }
                }
            }
            Text("P 为性能核、E 为能效核；只在本页打开时每 2 秒读取一次。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
        .accessibilityElement(children: .contain)
    }

    private func coreCell(index: Int, value: Int?) -> some View {
        let kind = device.coreKind(index)
        let label = kind.map { "\($0)\(index)" } ?? "\(index)"
        let fraction = CGFloat(value ?? 0) / 100
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                Text(label).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundColor(model.mint)
                Spacer(minLength: 0)
                Text(value.map { "\($0)%" } ?? "…").font(.system(size: 11, weight: .medium)).monospacedDigit()
                    .foregroundColor(value == nil ? model.muted : model.ink)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(model.muted.opacity(0.16))
                    Capsule().fill(model.mint.opacity(0.82)).frame(width: geometry.size.width * max(0.03, fraction))
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 6).padding(.vertical, 5)
        .background(model.mint.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.map { $0 == "P" ? "性能核" : "能效核" } ?? "核心") \(index)")
        .accessibilityValue(value.map { "\($0)%" } ?? "采样中")
    }

    private var screenCard: some View {
        let brightness = device.display.brightness.map { "\($0)%" } ?? "不可用"
        let refresh = device.display.frequency
        let measured: String = device.measuringFPS ? "测试中…" : device.fps.map { String(format: "%.1f fps", $0) } ?? "未测试"
        let visible = device.history.recent(now: model.activityDate)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("屏幕与帧率", systemImage: "display").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                Button(device.measuringFPS ? "测试中…" : "测试帧率") { device.measureFPS() }
                    .buttonStyle(PondActionStyle(model: model))
                    .disabled(device.measuringFPS || device.preview)
                    .help(device.preview ? "示例数据不访问真实屏幕" : "测量约 2 秒的屏幕刷新回调频率")
            }
            HStack(spacing: 8) {
                readout("亮度", brightness, tint: model.mint)
                readout("刷新率", refresh, tint: model.sky)
                readout("实测帧率", measured, tint: model.apricot)
            }
            if !device.fpsFailure.isEmpty {
                Text(device.fpsFailure).font(.system(size: 12)).foregroundColor(model.pondWarmInk)
            }
            Text(device.display.builtIn ? "亮度来自内置屏；刷新率为当前显示模式，实测帧率需主动运行。" : "未识别到内置屏；亮度不可用，刷新率取当前屏幕。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack {
                Text("亮度时间流").fontWeight(.semibold)
                Spacer(minLength: 4)
                if !visible.isEmpty {
                    Text("最近 \(visible.count) 个点").font(.system(size: 11)).foregroundColor(model.muted)
                    if !device.preview {
                        Button("清除") { confirmClear = true }
                            .buttonStyle(.plain).font(.system(size: 11, weight: .medium))
                            .foregroundColor(model.mint)
                    }
                }
            }
            BrightnessTimeline(model: model, points: visible, now: model.activityDate)
                .frame(height: 78)
            if let issue = device.storageIssue {
                Text(issue).font(.system(size: 12)).foregroundColor(model.pondWarmInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("仅在本页打开时采样，记录亮度百分比变化或每 5 分钟的样本；最多保留 24 小时，间断处不补值。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
        .alert("清除亮度历史？", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) { device.clearHistory() }
        } message: {
            Text("只删除本机保存的亮度时间点，不影响其他记录。")
        }
    }

    private func readout(_ title: String, _ value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
            Text(value).font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(tint).monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var clicksCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("鼠标与触控板点击", systemImage: "computermouse").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 4)
                Text("本次会话累计").font(.system(size: 11)).foregroundColor(model.muted)
            }
            HStack(spacing: 8) {
                readout("左键", device.clicks.left.formatted(), tint: model.mint)
                readout("右键", device.clicks.right.formatted(), tint: model.apricot)
                readout("其他键", device.clicks.other.formatted(), tint: model.sky)
            }
            Text("合计 \(device.clicks.total.formatted()) 次 · 使用系统累计计数器，不读取点击位置或内容。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }
}

/// 24-hour brightness plot. Missing intervals are left blank rather than interpolated.
struct BrightnessTimeline: View {
    @ObservedObject var model: Monitor
    let points: [BrightnessPoint]
    let now: Date

    var body: some View {
        let start = now.addingTimeInterval(-BrightnessHistory.window)
        VStack(spacing: 4) {
            GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                let height = max(1, geometry.size.height)
                let coords: [(Date, CGPoint)] = points.map { point in
                    let x = CGFloat(point.date.timeIntervalSince(start) / BrightnessHistory.window) * width
                    let y = height - 5 - CGFloat(point.level) / 100 * max(1, height - 10)
                    return (point.date, CGPoint(x: min(width, max(0, x)), y: y))
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 9).fill(model.muted.opacity(0.07))
                    ForEach([0.5, 1.0], id: \.self) { fraction in
                        Path { path in
                            let y = height - 5 - CGFloat(fraction) * max(1, height - 10)
                            path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: width, y: y))
                        }.stroke(model.hairline, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    }
                    Path { path in
                        var last: (Date, CGPoint)?
                        for item in coords {
                            if let previous = last, item.0.timeIntervalSince(previous.0) <= 40 * 60 {
                                path.move(to: previous.1); path.addLine(to: item.1)
                            }
                            last = item
                        }
                    }.stroke(model.mint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    ForEach(Array(coords.enumerated()), id: \.offset) { _, item in
                        Circle().fill(model.mint).frame(width: 3.5, height: 3.5).position(item.1)
                    }
                    if let last = coords.last {
                        Circle().fill(model.apricot).frame(width: 6, height: 6).position(last.1)
                    }
                    if coords.isEmpty {
                        Text("打开本页后开始采样").font(.system(size: 11)).foregroundColor(model.muted)
                    }
                }
            }
            HStack {
                Text("24 小时前"); Spacer(); Text("12 小时前"); Spacer(); Text("现在")
            }.font(.system(size: 10).monospacedDigit()).foregroundColor(model.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("亮度时间流")
        .accessibilityValue(points.isEmpty ? "暂无样本" : "最近 24 小时 \(points.count) 个样本，最新 \(points.last?.level ?? 0)%")
    }
}

enum DeviceTabCheck {
    @MainActor
    static func run() {
        let suite = "io.github.cykx-ok.caiyu-mac.device-check.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var history = BrightnessHistory()
        precondition(history.record(60, at: now.addingTimeInterval(-25 * 3600)))
        precondition(history.record(62, at: now) && history.points.count == 1)
        precondition(!history.record(61, at: now.addingTimeInterval(30)))
        precondition(history.record(64, at: now.addingTimeInterval(40)))
        precondition(!history.record(64, at: now.addingTimeInterval(400)))
        precondition(history.points.count == 2)
        precondition(!history.record(101, at: now))
        precondition(!history.record(50, at: .distantPast))
        history = BrightnessHistory()
        for index in 0..<600 {
            _ = history.record(index % 2 == 0 ? 10 : 90, at: now.addingTimeInterval(Double(index) * 120))
        }
        precondition(history.points.count == BrightnessHistory.maxPoints)
        let encoded = try! JSONEncoder().encode(history)
        let decoded = try! JSONDecoder().decode(BrightnessHistory.self, from: encoded)
        precondition(decoded == history)
        let bad = Data(#"{"points":[{"date":0,"level":200}]}"#.utf8)
        precondition((try? JSONDecoder().decode(BrightnessHistory.self, from: bad)) == nil)
        BrightnessHistoryStore.save(history, to: defaults)
        precondition(BrightnessHistoryStore.load(from: defaults).history == history)
        defaults.set(Data("broken".utf8), forKey: BrightnessHistory.storage)
        let broken = BrightnessHistoryStore.load(from: defaults)
        precondition(broken.history.points.isEmpty && broken.issue != nil)
        BrightnessHistoryStore.clear(from: defaults)
        precondition(defaults.object(forKey: BrightnessHistory.storage) == nil)

        precondition(BatteryReading.signed(NSNumber(value: Int64(-30_000))) == -30_000)
        precondition(BatteryReading.signed(NSNumber(value: UInt32.max - 31_999)) == -32_000)
        precondition(BatteryReading.signed(NSNumber(value: UInt32.max)) == -1)
        precondition(BatteryReading.signed(NSNumber(value: 0)) == 0)
        precondition(BatteryReading.signed(NSNumber(value: Int64(Int32.min))) == nil)
        let battery = BatteryReading(voltage: 12_800, current: 0, adapter: 68, capacity: 5500, design: 6075,
                                     charge: 100, minutes: nil, external: true, charging: false)
        precondition(battery.watts == 0 && battery.flow == "电池净功率" && battery.adapter == 68)
        precondition(ClickCounters(left: UInt32.max, right: 1, other: 0).total == UInt64(UInt32.max) + 1)

        let nsPerSecond: UInt64 = 1_000_000_000
        let measured = FrameRateProbe.estimate(count: 121, firstHost: 0, lastHost: nsPerSecond, numer: 1, denom: 1)
        precondition(measured != nil && abs(measured! - 120) < 0.001)
        precondition(FrameRateProbe.estimate(count: 1, firstHost: 0, lastHost: nsPerSecond, numer: 1, denom: 1) == nil)
        precondition(FrameRateProbe.estimate(count: 100, firstHost: 10, lastHost: 10, numer: 1, denom: 1) == nil)
        precondition(FrameRateProbe.estimate(count: 3, firstHost: 0, lastHost: 1_000_000, numer: 1, denom: 1) == nil)
        if case .success(let value) = FrameRateProbe.validated(59.94) { precondition(abs(value - 59.9) < 0.001) } else { preconditionFailure() }
        if case .success = FrameRateProbe.validated(500) { preconditionFailure() } else {}

        let preview = DevicePanelModel(preview: true, defaults: nil, now: now)
        precondition(preview.cores.count == 8 && preview.coreKind(0) == "E" && preview.coreKind(7) == "P")
        precondition(preview.history.points.allSatisfy { (0...100).contains($0.level) })
        precondition(preview.display.brightness == 62 && preview.clicks.total == 14_135)
        print("Device checks passed: brightness timeline, battery watts, click totals, frame-rate math, isolated preview")
    }
}
