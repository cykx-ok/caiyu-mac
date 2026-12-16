import SwiftUI

final class FanControl: ObservableObject {
    private let sensor: FanSMC?
    @Published var reading: FanReading?
    @Published private(set) var history: [Int] = []
    /// 截图 / 演示模式使用的示例读数，正常运行时为 nil。
    var preview: FanReading?
    var previewHistory: [Int]?
    @Published var busy = false
    @Published var message = "仅临时提高转速。首次操作需管理员确认。"
    private var lease: Process?
    private var timer: Timer?

    init(readHardware: Bool = true) {
        sensor = readHardware ? FanSMC() : nil
        guard readHardware else { return }
        refresh()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(stop), name: NSWorkspace.willSleepNotification, object: nil)
    }

    func refresh() {
        if let preview {
            reading = preview
            if let previewHistory { history = previewHistory }
            return
        }
        guard let sample = sensor?.sample() else { return }
        reading = sample
        history.append(sample.actual)
        if history.count > 40 { history.removeFirst(history.count - 40) }
    }

    func observe(_ visible: Bool) {
        timer?.invalidate()
        if visible {
            refresh()
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        }
    }

    @objc func stop() {
        if let lease, lease.isRunning {
            lease.terminate()
            message = "已请求停止，正在确认自动模式…"
        }
    }

    func run(rpm: Int?) {
        guard !busy, let path = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("FanSession").path else { return }
        refresh()
        guard let reading, reading.count == 1 else { return }
        var parameters = "auto"
        if let rpm {
            guard reading.allows(rpm) else { message = "当前转速已变化，请重新选择。"; return }
            let token = Process()
            token.executableURL = URL(fileURLWithPath: "/bin/sleep")
            token.arguments = ["330"]
            do { try token.run() } catch { message = "无法启动计时器"; return }
            lease = token
            parameters = "\(rpm) \(getpid()) \(token.processIdentifier)"
        }
        busy = true
        message = rpm.map { "请求 \($0) RPM，最多 5 分钟。以实时模式为准。" } ?? "正在请求系统自动控制…"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", "on run argv", "-e", "do shell script (quoted form of (item 1 of argv) & \" \" & item 2 of argv) with administrator privileges", "-e", "end run", path, parameters]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] _ in
            let result = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async { self?.complete(result) }
        }
        do { try process.run() } catch { complete("") }
    }

    private func complete(_ result: String) {
        stop()
        lease = nil
        busy = false
        refresh()
        if result == "finished", reading?.automatic == true { message = "已确认恢复系统自动调速。" }
        else if result == "restore-failed" || reading?.mode == 1 { message = "未确认恢复自动，请检查模式并重试「恢复自动」。" }
        else if result.isEmpty { message = "授权已取消或执行失败。" }
        else { message = "未能应用调速。请检查温度或使用 Macs Fan Control。" }
    }
}

struct FanView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var fan: FanControl
    @State private var rpm = 4500.0

    private func presets(for reading: FanReading) -> [(title: String, rpm: Int)] {
        let upper = reading.maximum
        let floor = min(upper, max(3000, reading.minimum, reading.floorRPM))
        guard upper > floor else { return [("最高", upper)] }
        let span = Double(upper - floor)
        return [
            ("安静", Int((Double(floor) + span * 0.18).rounded())),
            ("均衡", Int((Double(floor) + span * 0.48).rounded())),
            ("强劲", Int((Double(floor) + span * 0.78).rounded())),
            ("最高", upper),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let reading = fan.reading {
                VStack(spacing: 8) {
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
                            Text("风扇 1 · \(reading.minimum)–\(reading.maximum) RPM").font(.system(size: 10.5)).foregroundColor(model.muted).monospacedDigit()
                        }
                        Spacer(minLength: 4)
                        StatusChip(
                            text: reading.automatic ? "系统自动" : reading.mode == 1 ? "手动调速" : "其他模式",
                            icon: reading.automatic ? "leaf.fill" : "hand.raised.fill",
                            color: reading.automatic ? model.mint : model.apricot
                        )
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

                if reading.count == 1, reading.maximum > 3000 {
                    let floor = max(3000, reading.floorRPM)
                    let lower = Double(min(reading.maximum, floor))
                    let upper = Double(max(reading.maximum, 3000))
                    let targets = presets(for: reading)
                    let canRun = !fan.busy && reading.allows(Int(rpm.rounded()))
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(spacing: 6) {
                            Text("临时加速").font(.system(size: 13, weight: .semibold, design: .rounded))
                            StatusChip(text: "5 分钟", icon: "timer", color: model.apricot)
                            Spacer()
                            Text("\(String(Int(rpm.rounded()))) RPM").font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                        }
                        HStack(spacing: 6) {
                            ForEach(Array(targets.enumerated()), id: \.offset) { _, target in
                                let selected = abs(rpm - Double(target.rpm)) < 8
                                Button(target.title) {
                                    withAnimation(.easeOut(duration: 0.15)) { rpm = Double(target.rpm) }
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
                                .help("\(target.rpm) RPM")
                            }
                        }
                        FanSpeedSlider(model: model, rpm: $rpm, range: lower...max(lower, upper), enabled: !fan.busy)
                            .onAppear { rpm = min(max(rpm, lower), max(lower, upper)) }
                        HStack(spacing: 7) {
                            Button { fan.run(rpm: Int(rpm.rounded())) } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: fan.busy ? "hourglass" : "bolt.fill").font(.system(size: 10, weight: .semibold))
                                    Text(fan.busy ? "正在应用…" : "开始加速 · 5 分钟").font(.system(size: 11.5, weight: .semibold))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .foregroundColor(model.light ? .white : Color(hex: 0x0E2C34))
                                .background(model.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .opacity(canRun ? 1 : 0.45)
                            }
                            .buttonStyle(.plain)
                            .disabled(!canRun)
                            .keyboardShortcut("b")
                            Button {
                                if fan.busy { fan.stop() } else { fan.run(rpm: nil) }
                            } label: {
                                Text("恢复自动").font(.system(size: 11, weight: .medium))
                                    .padding(.horizontal, 10).padding(.vertical, 8)
                                    .foregroundColor(model.ink.opacity(fan.busy || !reading.automatic ? 0.9 : 0.4))
                                    .background(model.muted.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(!fan.busy && reading.automatic)
                        }
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "info.circle").font(.system(size: 10)).padding(.top, 1)
                            Text(!fan.busy && reading.automatic && Int(rpm) < reading.floorRPM ? "目标不能低于当前或系统目标转速。" : fan.message)
                                .font(.system(size: 10.5)).fixedSize(horizontal: false, vertical: true)
                        }.foregroundColor(model.muted)
                    }
                    .caiyuCard(model, radius: 18, padding: 12)
                    HStack(spacing: 6) {
                        StatusChip(text: "5 分钟自动恢复", icon: "timer", color: model.muted)
                        StatusChip(text: "升温自动停止", icon: "thermometer.high", color: model.muted)
                        StatusChip(text: "需管理员授权", icon: "lock.shield", color: model.muted)
                    }
                } else {
                    Text("此机型仅显示第一台风扇的读数。").font(.system(size: 11)).foregroundColor(model.muted)
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "fanblades").font(.system(size: 30)).foregroundColor(model.muted)
                    Text("未检测到可读取的风扇").font(.system(size: 13, weight: .medium))
                    Text("无风扇机型不支持调速。").font(.system(size: 11)).foregroundColor(model.muted)
                }
                .frame(maxWidth: .infinity)
                .caiyuCard(model, radius: 18, padding: 20)
            }
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.crystalidea.macsfancontrol") {
                Button("打开 Macs Fan Control ↗") { NSWorkspace.shared.open(url) }
                    .buttonStyle(.link).font(.system(size: 11)).disabled(fan.busy)
            }
            Spacer(minLength: 0)
        }
        .onAppear { fan.observe(true) }.onDisappear { fan.observe(false) }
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
