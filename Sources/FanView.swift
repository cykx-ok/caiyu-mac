import SwiftUI

final class FanControl: ObservableObject {
    private let sensor: FanSMC?
    @Published private(set) var readings: [FanReading] = []
    @Published private(set) var history: [Int] = []
    /// 正在等待管理员授权或切换状态（不是“手动调速中”）。
    @Published private(set) var busy = false
    @Published var message = "默认使用系统自动调速；手动调速授权一次后持续生效。"
    /// 截图 / 演示模式使用的示例读数，正常运行时为 nil。
    var preview: FanReading?
    var previewHistory: [Int]?
    private var helper: Process?
    private var controlURL: URL?
    private var timer: Timer?
    private let persists: Bool
    /// 温控曲线读取当前 CPU 温度（°C）；由 Monitor 注入，避免重复采样。
    var temperatureProvider: (() -> Double?)?
    /// 是否外接电源；交直流预设据此切换。
    var externalPowerProvider: (() -> Bool)?
    @Published var curve: FanCurveSettings {
        didSet {
            guard curve != oldValue else { return }
            if persists, let data = try? JSONEncoder().encode(curve) {
                UserDefaults.standard.set(data, forKey: FanCurveSettings.storageKey)
            }
        }
    }
    @Published private(set) var diagnosticLog: [FanLogEntry] = []
    private var lastCurveTick = Date.distantPast
    private var lastCurveTarget = -1

    init(readHardware: Bool = true) {
        persists = readHardware
        if readHardware, let data = UserDefaults.standard.data(forKey: FanCurveSettings.storageKey),
           let saved = try? JSONDecoder().decode(FanCurveSettings.self, from: data) {
            curve = saved
        } else {
            curve = FanCurveSettings()
        }
        if readHardware, let data = UserDefaults.standard.data(forKey: "caiyu.fan.log"),
           let saved = try? JSONDecoder().decode([FanLogEntry].self, from: data) {
            diagnosticLog = saved
        }
        sensor = readHardware ? FanSMC() : nil
        guard readHardware else { return }
        refresh()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let controlURL { try? FileManager.default.removeItem(at: controlURL) }
    }

    var reading: FanReading? { readings.first }
    /// 是否有风扇处于非系统自动模式。
    var active: Bool { readings.contains { !$0.automatic } }
    /// root 调速助手是否在运行（授权成功后持续保持手动目标转速）。
    var holding: Bool { helper?.isRunning == true }

    /// 所有风扇都允许的目标转速区间（取交集）；单风扇时就是它自己的区间。
    var controlRange: ClosedRange<Int>? {
        guard let first = readings.first else { return nil }
        let lower = readings.map(\.minimum).max() ?? first.minimum
        let upper = readings.map(\.maximum).min() ?? first.maximum
        return upper > lower ? lower...upper : nil
    }

    func allows(_ rpm: Int) -> Bool { controlRange?.contains(rpm) ?? false }

    func refresh() {
        if let preview {
            readings = [preview]
            if let previewHistory { history = previewHistory }
            return
        }
        guard let sample = sensor?.sample(), !sample.isEmpty else { return }
        if readings != sample { readings = sample }
        if let actual = sample.first?.actual {
            history.append(actual)
            if history.count > 40 { history.removeFirst(history.count - 40) }
        }
        if busy, holding, let manual = sample.first(where: { $0.manual }) {
            busy = false
            message = "手动调速中 · 目标 \(manual.target) RPM。可继续调节，或点「恢复自动」。"
        }
        evaluateCurveIfNeeded()
    }

    // MARK: 0.11 温控曲线与诊断日志

    func appendLog(_ text: String, target: Int? = nil) {
        let reading = readings.first
        diagnosticLog.insert(FanLogEntry(temperature: temperatureProvider?(), target: target ?? reading?.target,
                                         actual: reading?.actual, message: text), at: 0)
        if diagnosticLog.count > 60 { diagnosticLog.removeLast(diagnosticLog.count - 60) }
        if persists, let data = try? JSONEncoder().encode(diagnosticLog) {
            UserDefaults.standard.set(data, forKey: "caiyu.fan.log")
        }
    }

    func clearDiagnosticLog() { diagnosticLog = [] }

    func diagnosticLogData() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(diagnosticLog)) ?? Data("[]".utf8)
    }

    private func presetFraction(_ index: Int) -> Double {
        switch index {
        case 0: return 0.18
        case 1: return 0.50
        case 2: return 0.78
        default: return 1.0
        }
    }

    func setCurveEnabled(_ enabled: Bool) {
        var updated = curve
        updated.enabled = enabled
        curve = updated
        lastCurveTick = .distantPast
        lastCurveTarget = -1
        if enabled {
            if holding || active { evaluateCurveIfNeeded(force: true) }
            else { message = "温控曲线已开启；点「启动温控曲线」后授权一次即可自动调速。" }
        } else {
            message = "温控曲线已关闭。"
            if active { restoreAuto() }
        }
    }

    func startCurve() {
        guard curve.enabled else { return }
        lastCurveTick = .distantPast
        lastCurveTarget = -1
        evaluateCurveIfNeeded(force: true)
    }

    /// 按当前温度与交直流预设计算每分钟一次的温和目标；变化小于 60 RPM 时不重复写入。
    func evaluateCurveIfNeeded(force: Bool = false) {
        guard curve.enabled, let range = controlRange else { return }
        let now = Date()
        if !force, now.timeIntervalSince(lastCurveTick) < 5 { return }
        lastCurveTick = now
        guard let temperature = temperatureProvider?(), temperature.isFinite, temperature > 20, temperature < 120 else { return }
        let external = externalPowerProvider?() ?? true
        let fraction: Double
        if curve.linkToPower {
            fraction = presetFraction(external ? curve.acPreset : curve.dcPreset)
        } else {
            fraction = curve.fraction(at: temperature)
        }
        let span = Double(range.upperBound - range.lowerBound)
        let target = Int((Double(range.lowerBound) + span * fraction).rounded())
        let clamped = min(range.upperBound, max(range.lowerBound, target))
        if holding {
            guard force || lastCurveTarget < 0 || abs(clamped - lastCurveTarget) >= 60 else { return }
            lastCurveTarget = clamped
            appendLog("温控曲线：\(String(format: "%.1f", temperature))°C → \(clamped) RPM", target: clamped)
            setTarget(clamped)
        } else if force && !busy {
            lastCurveTarget = clamped
            appendLog("温控曲线启动：\(String(format: "%.1f", temperature))°C → \(clamped) RPM", target: clamped)
            setTarget(clamped)
        }
    }

    func observe(_ visible: Bool) {
        timer?.invalidate()
        if visible {
            refresh()
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        }
    }

    // MARK: - 手动调速（管理员授权一次，助手常驻保持目标转速）

    private func write(_ text: String, to url: URL) {
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    private func makeControlFile(initial: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-fan-\(getpid()).control")
        do { try initial.write(to: url, atomically: true, encoding: .utf8); return url } catch { return nil }
    }

    /// 有权限即可调速：首次会弹一次管理员授权，之后改目标只改控制文件，不再重复授权。
    func setTarget(_ rpm: Int) {
        guard !busy else { return }
        refresh()
        guard allows(rpm) else { message = "目标转速超出当前风扇允许范围，请重新选择。"; return }
        if holding, let controlURL {
            write(String(rpm), to: controlURL)
            message = "手动调速中 · 目标 \(rpm) RPM。可继续调节，或点「恢复自动」。"
            if !curve.enabled || lastCurveTarget != rpm { appendLog("更新目标 \(rpm) RPM", target: rpm) }
            return
        }
        guard let url = makeControlFile(initial: String(rpm)) else { message = "无法创建调速控制文件。"; return }
        controlURL = url
        busy = true
        message = "等待管理员授权…授权后持续生效，直到恢复自动或退出应用。"
        appendLog("请求手动调速 \(rpm) RPM", target: rpm)
        startHelper(arguments: ["hold", String(getpid()), url.path]) { [weak self] result in
            self?.complete(result)
        }
    }

    func restoreAuto() {
        guard !busy else { return }
        refresh()
        if holding, let controlURL {
            write("auto", to: controlURL)
            message = "正在恢复系统自动调速…"
            return
        }
        guard active else { return }
        busy = true
        message = "等待管理员授权…"
        startHelper(arguments: ["auto"]) { [weak self] result in self?.complete(result) }
    }

    /// 系统睡眠前请求恢复自动：助手会在 1 秒内恢复并退出。
    @objc func willSleep() {
        if holding, let controlURL {
            write("auto", to: controlURL)
            message = "系统即将睡眠，已请求恢复自动调速。"
        }
    }

    /// 退出应用前尽量让助手先恢复自动再离开。
    func prepareForQuit() {
        guard let controlURL else { return }
        write("auto", to: controlURL)
        for _ in 0..<8 {
            usleep(120_000)
            refresh()
            if !active || !holding { break }
        }
    }

    private func startHelper(arguments: [String], completion: @escaping (String) -> Void) {
        guard let helperPath = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("FanSession").path else {
            busy = false
            message = "找不到 FanSession 助手。"
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = [
            "-e", "on run argv",
            "-e", "set cmd to quoted form of (item 1 of argv)",
            "-e", "repeat with i from 2 to (count of argv)",
            "-e", "set cmd to cmd & \" \" & quoted form of (item i of argv)",
            "-e", "end repeat",
            "-e", "do shell script cmd with administrator privileges",
            "-e", "end run",
            helperPath,
        ] + arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in
            let result = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { completion(result) }
        }
        helper = process
        do { try process.run() } catch {
            helper = nil
            busy = false
            message = "无法启动管理员授权。"
        }
    }

    private func complete(_ result: String) {
        appendLog("助手结束：\(result.isEmpty ? "已取消" : result)")
        if let controlURL { try? FileManager.default.removeItem(at: controlURL) }
        controlURL = nil
        helper = nil
        busy = false
        refresh()
        switch result {
        case "finished":
            message = active ? "手动调速已结束，请重新应用或点「恢复自动」。" : "已恢复系统自动调速。"
        case "thermal":
            message = "检测到机身温度偏高，已自动恢复系统自动调速。"
        case "restore-failed":
            message = "未确认恢复自动，请再点一次「恢复自动」。"
        case "refused":
            message = "系统拒绝了调速请求，请稍后重试。"
        case "":
            message = "已取消管理员授权，未更改转速。"
        default:
            message = "未能应用调速，请稍后重试。"
        }
    }
}

struct FanView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var fan: FanControl
    @State private var target = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(model: Monitor) {
        self.model = model
        _fan = ObservedObject(wrappedValue: model.fan)
    }

    private var range: ClosedRange<Int>? { fan.controlRange }

    private func presets(_ range: ClosedRange<Int>) -> [(title: String, rpm: Int)] {
        let lower = Double(range.lowerBound), upper = Double(range.upperBound)
        let span = upper - lower
        guard span > 0 else { return [("最高", range.upperBound)] }
        return [
            ("安静", Int((lower + span * 0.18).rounded())),
            ("均衡", Int((lower + span * 0.50).rounded())),
            ("强劲", Int((lower + span * 0.78).rounded())),
            ("最高", range.upperBound),
        ]
    }

    private func syncTarget() {
        guard let range else { return }
        let base: Int
        if let reading = fan.reading, reading.manual, reading.target > 0 {
            base = reading.target
        } else {
            base = fan.reading?.actual ?? range.lowerBound
        }
        target = Double(min(range.upperBound, max(range.lowerBound, base)))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if fan.readings.isEmpty {
                    emptyCard
                } else {
                    readingCard
                    if let range {
                        controlCard(range)
                    } else {
                        Text("此机型的风扇未提供可写的转速区间，只能查看读数。")
                            .font(.system(size: 11)).foregroundColor(model.muted)
                    }
                    FanCurveCard(model: model)
                    safetyRow
                }
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.crystalidea.macsfancontrol") {
                    Button("打开 Macs Fan Control ↗") { NSWorkspace.shared.open(url) }
                        .buttonStyle(.link).font(.system(size: 11))
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.horizontal, 2).padding(.bottom, 5)
        }
        .scrollIndicators(.visible)
        .onAppear {
            fan.observe(true)
            syncTarget()
        }
        .onDisappear { fan.observe(false) }
        .onChange(of: fan.reading?.target) { _ in
            if fan.reading?.manual == true { syncTarget() }
        }
        .accessibilityIdentifier("fan.page")
    }

    private var readingCard: some View {
        VStack(spacing: 10) {
            ForEach(Array(fan.readings.enumerated()), id: \.element.index) { position, reading in
                if position > 0 { Divider().opacity(0.4) }
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(model.mint.opacity(0.12)).frame(width: 52, height: 52)
                        FanBlades(color: model.mint)
                            .frame(width: 26, height: 26)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\(String(reading.actual))").font(.system(size: 27, weight: .bold, design: .rounded)).monospacedDigit()
                            Text("RPM").font(.system(size: 10, weight: .semibold)).foregroundColor(model.muted)
                        }
                        Text("\(reading.name) · \(reading.minimum)–\(reading.maximum) RPM")
                            .font(.system(size: 10.5)).foregroundColor(model.muted).monospacedDigit()
                    }
                    Spacer(minLength: 4)
                    StatusChip(
                        text: reading.automatic ? "系统自动" : reading.manual ? "手动调速" : "其他模式",
                        icon: reading.automatic ? "leaf.fill" : "hand.raised.fill",
                        color: reading.automatic ? model.mint : model.apricot
                    )
                }
            }
            if fan.history.count >= 2 {
                HStack(spacing: 7) {
                    Text("转速趋势").font(.system(size: 9.5, weight: .medium)).foregroundColor(model.muted)
                    CaiyuSparkline(model: model, values: fan.history.map { Double($0) }, color: model.mint)
                        .frame(height: 20)
                    Text("近 \(fan.history.count) 秒").font(.system(size: 9)).foregroundColor(model.muted).monospacedDigit().frame(width: 46, alignment: .trailing)
                }
            }
        }
        .caiyuCard(model, radius: 18, padding: 14)
    }

    private func controlCard(_ range: ClosedRange<Int>) -> some View {
        let lower = Double(range.lowerBound)
        let upper = Double(range.upperBound)
        let targets = presets(range)
        let wanted = Int(target.rounded())
        let canApply = !fan.busy && fan.allows(wanted)
        let holding = fan.holding && fan.active
        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Text("手动调速").font(.system(size: 13, weight: .semibold, design: .rounded))
                StatusChip(
                    text: fan.busy ? "等授权" : fan.active ? "持续生效" : "系统自动",
                    icon: fan.busy ? "lock.shield" : fan.active ? "hand.raised.fill" : "leaf.fill",
                    color: fan.active ? model.apricot : model.mint
                )
                Spacer(minLength: 4)
                Text("\(wanted) RPM").font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
            }
            HStack(spacing: 6) {
                ForEach(Array(targets.enumerated()), id: \.offset) { _, item in
                    let selected = abs(target - Double(item.rpm)) < 8
                    Button(item.title) {
                        withAnimation(reduced ? nil : .easeOut(duration: 0.15)) { target = Double(item.rpm) }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .foregroundColor(selected ? model.mint : model.muted)
                    .background(
                        (selected ? model.mint.opacity(0.15) : model.muted.opacity(0.08)),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(selected ? model.mint.opacity(0.30) : .clear, lineWidth: 1)
                    )
                    .disabled(fan.busy)
                    .help("\(item.rpm) RPM")
                }
            }
            FanSpeedSlider(model: model, rpm: $target, range: lower...max(lower, upper), enabled: !fan.busy)
            HStack(spacing: 7) {
                Button { fan.setTarget(wanted) } label: {
                    HStack(spacing: 5) {
                        Image(systemName: fan.busy ? "hourglass" : "fanblades.fill").font(.system(size: 10, weight: .semibold))
                        Text(fan.busy ? "等待管理员授权…" : holding ? "更新到 \(wanted) RPM" : "开始调速 · \(wanted) RPM")
                            .font(.system(size: 11.5, weight: .semibold))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundColor(model.light ? .white : Color(hex: 0x0E2C34))
                    .background(model.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .opacity(canApply ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .disabled(!canApply)
                Button { fan.restoreAuto() } label: {
                    Text("恢复自动").font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 10).padding(.vertical, 8)
                        .foregroundColor(model.ink.opacity(fan.active && !fan.busy ? 0.9 : 0.4))
                        .background(model.muted.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(fan.busy || !fan.active)
            }
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle").font(.system(size: 10)).padding(.top, 1)
                Text(fan.message).font(.system(size: 10.5)).fixedSize(horizontal: false, vertical: true)
            }.foregroundColor(model.muted)
        }
        .caiyuCard(model, radius: 18, padding: 12)
    }

    private var safetyRow: some View {
        HStack(spacing: 6) {
            StatusChip(text: "管理员授权一次", icon: "lock.shield", color: model.muted)
            StatusChip(text: "睡眠 / 退出恢复", icon: "moon.zzz", color: model.muted)
            StatusChip(text: "过热保护", icon: "thermometer.high", color: model.muted)
        }
    }

    private var emptyCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "fanblades").font(.system(size: 30)).foregroundColor(model.muted)
            Text("未检测到可读取的风扇").font(.system(size: 13, weight: .medium))
            Text("无风扇机型不支持调速。").font(.system(size: 11)).foregroundColor(model.muted)
        }
        .frame(maxWidth: .infinity)
        .caiyuCard(model, radius: 18, padding: 20)
    }
}

/// 会随转速轻轻转动的风扇图标；静态截图、减少动态效果或弹窗隐藏时保持静止。
private struct FanBlades: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let still = reduce || CommandLine.arguments.contains("--check")
        TimelineView(.animation(minimumInterval: 1 / 20, paused: still)) { timeline in
            let angle = still ? 0 : timeline.date.timeIntervalSinceReferenceDate * 90
            Image(systemName: "fanblades.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(color)
                .rotationEffect(.degrees(angle))
        }
    }
}

/// 自绘转速滑杆：渐变轨道、白色滑块、支持拖动与辅助功能微调。
private struct FanSpeedSlider: View {
    @ObservedObject var model: Monitor
    @Binding var rpm: Double
    let range: ClosedRange<Double>
    let enabled: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = max(1, proxy.size.width)
            let span = max(1, range.upperBound - range.lowerBound)
            let fraction = max(0, min(1, (rpm - range.lowerBound) / span))
            ZStack(alignment: .leading) {
                Capsule().fill(model.muted.opacity(0.18)).frame(height: 6)
                Capsule().fill(model.accent).frame(width: max(6, width * fraction), height: 6)
                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(model.mint.opacity(0.65), lineWidth: 1))
                    .shadow(color: .black.opacity(0.18), radius: 3, x: 0, y: 1)
                    .offset(x: max(0, min(width - 16, width * fraction - 8)))
            }
            .frame(height: 20)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                guard enabled else { return }
                let ratio = Double(max(0, min(width, value.location.x)) / width)
                rpm = min(range.upperBound, max(range.lowerBound, range.lowerBound + ratio * span))
            })
        }
        .frame(height: 20)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityElement()
        .accessibilityLabel("目标转速")
        .accessibilityValue("\(Int(rpm.rounded())) RPM")
        .accessibilityAdjustableAction { direction in
            guard enabled else { return }
            switch direction {
            case .increment: rpm = min(range.upperBound, rpm + 50)
            case .decrement: rpm = max(range.lowerBound, rpm - 50)
            @unknown default: break
            }
        }
    }
}