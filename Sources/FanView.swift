import SwiftUI

final class FanControl: ObservableObject {
    private let sensor = FanSMC()
    @Published var reading: FanReading?
    @Published var busy = false
    @Published var message = "仅临时提高转速。首次操作需管理员确认。"
    private var lease: Process?
    private var timer: Timer?

    init() {
        refresh()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(stop), name: NSWorkspace.willSleepNotification, object: nil)
    }

    func refresh() { reading = sensor?.sample() }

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

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let reading = fan.reading {
                HStack {
                    Image(systemName: "fanblades").font(.system(size: 32)).foregroundColor(model.mint)
                    VStack(alignment: .leading) {
                        Text("\(String(reading.actual)) RPM").font(.system(size: 24, weight: .semibold)).monospacedDigit()
                        Text("风扇 1 · \(String(reading.minimum))–\(String(reading.maximum)) RPM").foregroundColor(model.muted).font(.caption)
                    }
                    Spacer()
                    Text(reading.automatic ? "系统自动" : reading.mode == 1 ? "手动调速" : "其他模式").foregroundColor(model.mint)
                }.padding(15).background(model.surface, in: RoundedRectangle(cornerRadius: 16))
                if reading.count == 1, reading.maximum > 3000 {
                    HStack {
                        Text("临时加速 · 5 分钟").font(.headline)
                        Spacer()
                        Text("\(String(Int(rpm))) RPM").monospacedDigit()
                    }
                    Slider(value: $rpm, in: 3000...Double(reading.maximum), step: 1).accessibilityLabel("目标转速")
                        .disabled(fan.busy).onAppear { rpm = min(rpm, Double(reading.maximum)) }
                    HStack {
                        Button("开始加速") { fan.run(rpm: Int(rpm)) }
                            .disabled(fan.busy || !reading.allows(Int(rpm))).keyboardShortcut("b")
                        Button("恢复自动") { if fan.busy { fan.stop() } else { fan.run(rpm: nil) } }
                            .disabled(!fan.busy && reading.automatic)
                        Spacer()
                        Button("最高转速") { rpm = Double(reading.maximum) }.disabled(fan.busy)
                    }
                    Text(!fan.busy && reading.automatic && Int(rpm) < reading.floorRPM ? "目标不能低于当前或系统目标转速。" : fan.message)
                        .foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                } else { Text("此机型仅显示第一台风扇的读数。") }
            } else { Text("未检测到可读取的风扇。无风扇机型不支持调速。") }
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.crystalidea.macsfancontrol") {
                Button("打开 Macs Fan Control ↗") { NSWorkspace.shared.open(url) }.buttonStyle(.link).disabled(fan.busy)
            }
        }
        .onAppear { fan.observe(true) }.onDisappear { fan.observe(false) }
    }
}
