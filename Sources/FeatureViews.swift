import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 0.11 可复用小组件

struct MiniSparkline: View {
    let values: [Double]
    var color: Color

    var body: some View {
        GeometryReader { geometry in
            let low = values.min() ?? 0
            let high = values.max() ?? 1
            let span = max(0.01, high - low)
            Path { path in
                for (index, value) in values.enumerated() {
                    let x = values.count > 1 ? geometry.size.width * CGFloat(index) / CGFloat(values.count - 1) : geometry.size.width / 2
                    let y = geometry.size.height * (1 - CGFloat((value - low) / span))
                    if index == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
    }
}

private func planBinding<T>(_ model: Monitor, _ keyPath: WritableKeyPath<BatteryCarePlan, T>) -> Binding<T> {
    Binding(get: { model.batteryPlan[keyPath: keyPath] },
            set: { var value = model.batteryPlan; value[keyPath: keyPath] = $0; model.batteryPlan = value })
}

private func ruleBinding<T>(_ model: Monitor, _ keyPath: WritableKeyPath<AlertRules, T>) -> Binding<T> {
    Binding(get: { model.alertRules[keyPath: keyPath] },
            set: { var value = model.alertRules; value[keyPath: keyPath] = $0; model.alertRules = value })
}

private func curveBinding<T>(_ fan: FanControl, _ keyPath: WritableKeyPath<FanCurveSettings, T>) -> Binding<T> {
    Binding(get: { fan.curve[keyPath: keyPath] },
            set: { var value = fan.curve; value[keyPath: keyPath] = $0; fan.curve = value })
}

// MARK: - 电池养护计划与健康趋势

struct BatteryCareCard: View {
    @ObservedObject var model: Monitor
    @State private var showPlan = false

    private var planLimits: [Int] { [80, 85, 90, 95] }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Label("电池养护计划", systemImage: "heart.text.square")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "电池养护计划", isOn: planBinding(model, \.enabled))
            }
            if let temp = model.batteryTemperature {
                HStack(spacing: 6) {
                    Text(String(format: "电池温度 %.1f °C", temp)).font(.system(size: 11, weight: .semibold)).monospacedDigit()
                    if model.batteryPlan.tempWarnEnabled && (temp >= model.batteryPlan.highTemp || temp <= model.batteryPlan.lowTemp) {
                        StatusChip(text: "超出养护区间", icon: "thermometer.alert", color: model.coral)
                    } else {
                        StatusChip(text: "养护区间 \(Int(model.batteryPlan.lowTemp))–\(Int(model.batteryPlan.highTemp))°C", icon: "thermometer", color: model.mint)
                    }
                    Spacer(minLength: 0)
                }
            }
            if model.batteryPlan.enabled {
                VStack(alignment: .leading, spacing: 4) {
                    Text("日常上限 \(model.batteryPlan.limit)%").font(.system(size: 11, weight: .medium))
                    CaiyuSegmented(model: model, options: planLimits.map { ("\($0)%", $0) },
                                   selection: planBinding(model, \.limit), compact: true, labelSize: 10.5)
                }
                HStack(spacing: 7) {
                    CaiyuSwitch(model: model, label: "定时应用充电上限", isOn: planBinding(model, \.scheduled))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("每天 \(model.batteryPlan.scheduleSummary) 自动设为 \(model.batteryPlan.limit)%").font(.system(size: 11, weight: .medium))
                        Text("需要辅助功能权限；到点仅应用一次，不反复改写系统").font(.system(size: 9.5)).foregroundColor(model.muted)
                    }
                    Spacer(minLength: 0)
                    if model.batteryPlan.scheduled {
                        Picker("应用时间", selection: planBinding(model, \.scheduledHour)) {
                            ForEach(0..<24, id: \.self) { hour in Text(String(format: "%02d:00", hour)).tag(hour) }
                        }.labelsHidden().pickerStyle(.menu).frame(width: 68)
                    }
                }
                if showPlan {
                    VStack(alignment: .leading, spacing: 6) {
                        Divider().opacity(0.4)
                        HStack(spacing: 6) {
                            CaiyuSwitch(model: model, label: "电池温度提醒", isOn: planBinding(model, \.tempWarnEnabled))
                            Text("温度超出区间时提醒").font(.system(size: 11, weight: .medium))
                            Spacer(minLength: 0)
                            Picker("低温阈值", selection: planBinding(model, \.lowTemp)) {
                                ForEach([0.0, 5.0, 10.0, 15.0], id: \.self) { Text("\(Int($0))°").tag($0) }
                            }.labelsHidden().pickerStyle(.menu).frame(width: 48)
                            Text("–").foregroundColor(model.muted)
                            Picker("高温阈值", selection: planBinding(model, \.highTemp)) {
                                ForEach([35.0, 38.0, 40.0, 45.0], id: \.self) { Text("\(Int($0))°").tag($0) }
                            }.labelsHidden().pickerStyle(.menu).frame(width: 48)
                        }
                        Button("立即应用 \(model.batteryPlan.limit)% 充电上限") { model.applyBatteryPlanNow() }
                            .buttonStyle(PondActionStyle(model: model, prominent: true))
                            .disabled(model.applying || model.power.charge == "—")
                        Text("仅适用于支持充电上限的 Apple 芯片 Mac（macOS 26.4 起）；不会自动放电或校准。")
                            .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button(showPlan ? "收起养护选项" : "更多养护选项") {
                    withAnimation(.easeOut(duration: 0.16)) { showPlan.toggle() }
                }
                .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundColor(model.mint)
            } else {
                Text("设定日常 80% 上限、定时应用与电池温度提醒；只在你主动开启后生效。")
                    .font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            Divider().opacity(0.4)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Label("健康趋势", systemImage: "chart.xyaxis.line").font(.system(size: 11, weight: .semibold))
                    Spacer(minLength: 3)
                    if let delta = model.batteryHealthDelta {
                        Text(String(format: "%+.1f%% · %d 天", delta, model.batteryHealthHistory.count))
                            .font(.system(size: 10, weight: .semibold)).monospacedDigit().foregroundColor(delta < 0 ? model.apricot : model.mint)
                    } else {
                        Text("每日自动记录 · 最多 90 天").font(.system(size: 9.5)).foregroundColor(model.muted)
                    }
                }
                if model.batteryHealthHistory.count > 1 {
                    MiniSparkline(values: model.batteryHealthHistory.map(\.health), color: model.mint)
                        .frame(height: 28)
                    HStack {
                        Text(model.batteryHealthHistory.first?.day ?? "").font(.system(size: 9)).foregroundColor(model.muted)
                        Spacer(minLength: 0)
                        Text(model.batteryHealthHistory.last?.day ?? "").font(.system(size: 9)).foregroundColor(model.muted)
                    }
                } else {
                    Text("继续使用一段时间后，这里会显示健康度与循环次数变化。")
                        .font(.system(size: 10)).foregroundColor(model.muted)
                }
            }
        }
        .caiyuCard(model, radius: 16, padding: 12, shadow: false)
    }
}

// MARK: - 风扇多段温控曲线与交直流预设

struct FanCurveCard: View {
    @ObservedObject var model: Monitor
    @ObservedObject private var fan: FanControl
    @State private var showEditor = false
    @State private var exportMessage = ""

    init(model: Monitor) {
        self.model = model
        _fan = ObservedObject(wrappedValue: model.fan)
    }

    private var sortedPoints: [FanCurvePoint] { fan.curve.points.sorted { $0.temp < $1.temp } }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Label("多段温控曲线", systemImage: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                Spacer(minLength: 4)
                if fan.curve.enabled {
                    StatusChip(text: fan.active ? "曲线生效中" : "等待启动", icon: "waveform.path.ecg", color: fan.active ? model.mint : model.apricot)
                }
                CaiyuSwitch(model: model, label: "多段温控曲线", isOn: Binding(get: { fan.curve.enabled }, set: { fan.setCurveEnabled($0) }))
            }
            Text(sortedPoints.map { "\(Int($0.temp))° \(Int($0.fraction * 100))%" }.joined(separator: " → "))
                .font(.system(size: 10.5, weight: .medium, design: .rounded)).foregroundColor(model.mint).monospacedDigit()
            if fan.curve.enabled {
                HStack(spacing: 7) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("跟随电源自动切换").font(.system(size: 11, weight: .medium))
                        Text("插电 / 电池使用不同强度预设").font(.system(size: 9.5)).foregroundColor(model.muted)
                    }
                    Spacer(minLength: 0)
                    CaiyuSwitch(model: model, label: "跟随电源自动切换", isOn: curveBinding(fan, \.linkToPower))
                }
                if fan.curve.linkToPower {
                    HStack(spacing: 6) {
                        presetPicker("插电", selection: curveBinding(fan, \.acPreset))
                        presetPicker("电池", selection: curveBinding(fan, \.dcPreset))
                    }
                }
                HStack(spacing: 6) {
                    if fan.active {
                        Button("恢复自动") { fan.restoreAuto() }.buttonStyle(PondActionStyle(model: model))
                    } else {
                        Button("启动温控曲线") { fan.startCurve() }
                            .buttonStyle(PondActionStyle(model: model, prominent: true))
                            .disabled(fan.busy || fan.controlRange == nil || model.temperatures["CPU"] == nil)
                    }
                    Button(showEditor ? "收起编辑" : "编辑曲线") { withAnimation(.easeOut(duration: 0.16)) { showEditor.toggle() } }
                        .buttonStyle(PondActionStyle(model: model))
                    Spacer(minLength: 0)
                }
                if fan.controlRange == nil {
                    Text("当前机型未检测到可调风扇，曲线只展示不写入。").font(.system(size: 9.5)).foregroundColor(model.muted)
                }
                if showEditor {
                    VStack(spacing: 4) {
                        ForEach(Array(fan.curve.points.enumerated()), id: \.element.id) { index, point in
                            HStack(spacing: 5) {
                                Text("温度").font(.system(size: 9.5)).foregroundColor(model.muted)
                                Slider(value: Binding(get: { fan.curve.points.indices.contains(index) ? fan.curve.points[index].temp : point.temp },
                                                      set: { value in
                                    var curve = fan.curve
                                    if curve.points.indices.contains(index) { curve.points[index].temp = value; fan.curve = curve }
                                }), in: 30...95, step: 1).frame(width: 62)
                                Text("\(Int(point.temp))°").font(.system(size: 9.5, weight: .semibold)).monospacedDigit().frame(width: 24)
                                Slider(value: Binding(get: { fan.curve.points.indices.contains(index) ? fan.curve.points[index].fraction : point.fraction },
                                                      set: { value in
                                    var curve = fan.curve
                                    if curve.points.indices.contains(index) { curve.points[index].fraction = value; fan.curve = curve }
                                }), in: 0.1...1, step: 0.05).frame(width: 62)
                                Text("\(Int(point.fraction * 100))%").font(.system(size: 9.5, weight: .semibold)).monospacedDigit().frame(width: 30)
                            }
                        }
                        Text("安全边界：不低于系统最低转速、不高于最高转速；温度过高仍由系统保护接管。")
                            .font(.system(size: 9)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text("开启后按 CPU 温度分四段平滑调节；可切换为插电 / 电池预设，所有写入都需要管理员授权一次。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            Divider().opacity(0.4)
            HStack(spacing: 5) {
                Text("诊断日志 \(fan.diagnosticLog.count) 条").font(.system(size: 10, weight: .semibold))
                Spacer(minLength: 2)
                Button("导出") { exportLog() }.buttonStyle(.plain).font(.system(size: 10, weight: .medium)).foregroundColor(model.mint)
                Button("清空") { fan.clearDiagnosticLog() }.buttonStyle(.plain).font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
            }
            if let entry = fan.diagnosticLog.first {
                Text("\(timeString(entry.date)) · \(entry.message)")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).lineLimit(1)
            }
            if !exportMessage.isEmpty {
                Text(exportMessage).font(.system(size: 9.5)).foregroundColor(model.muted)
            }
        }
        .caiyuCard(model, radius: 16, padding: 12, shadow: false)
    }

    private func presetPicker(_ title: String, selection: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 9.5, weight: .medium)).foregroundColor(model.muted)
            Picker(title, selection: selection) {
                Text("安静 18%").tag(0)
                Text("均衡 50%").tag(1)
                Text("强劲 78%").tag(2)
                Text("满速 100%").tag(3)
            }.labelsHidden().pickerStyle(.menu)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func exportLog() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Caiyu-Fan-Diagnostics.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try fan.diagnosticLogData().write(to: url, options: .atomic)
            exportMessage = "已导出：\(url.lastPathComponent)"
        } catch {
            exportMessage = "导出失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 统一提醒中心

struct AlertRulesCard: View {
    @ObservedObject var model: Monitor
    @State private var showRules = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Label("统一提醒中心", systemImage: "bell.badge")
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                Spacer(minLength: 4)
                StatusChip(text: model.alertRules.quietEnabled ? "安静 \(model.alertRules.quietSummary)" : "\(model.alertLog.count) 条记录",
                           icon: model.alertRules.quietEnabled ? "moon.zzz" : "tray.full", color: model.apricot)
            }
            Text("CPU、内存、磁盘、低电量、电池温度、热状态与风扇恢复系统调速集中管理；通知权限关闭时仍记录在下方。")
                .font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            Button(showRules ? "收起阈值与静音" : "阈值、静音与冷却") {
                withAnimation(.easeOut(duration: 0.16)) { showRules.toggle() }
            }
            .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundColor(model.mint)
            if showRules {
                VStack(alignment: .leading, spacing: 5) {
                    thresholdRow("CPU 占用", enabled: ruleBinding(model, \.cpuEnabled), value: ruleBinding(model, \.cpuThreshold), range: 50...99, unit: "%")
                    thresholdRow("内存占用", enabled: ruleBinding(model, \.memoryEnabled), value: ruleBinding(model, \.memoryThreshold), range: 60...99, unit: "%")
                    thresholdRow("磁盘已用", enabled: ruleBinding(model, \.diskEnabled), value: ruleBinding(model, \.diskThreshold), range: 70...99, unit: "%")
                    thresholdRow("使用电池低于", enabled: ruleBinding(model, \.batteryLowEnabled), value: ruleBinding(model, \.batteryLowThreshold), range: 5...50, unit: "%")
                    thresholdRow("电池温度高于", enabled: ruleBinding(model, \.batteryTempEnabled), value: ruleBinding(model, \.batteryTempThreshold), range: 30...55, unit: "°C")
                    HStack(spacing: 6) {
                        CaiyuSwitch(model: model, label: "系统热状态提醒", isOn: ruleBinding(model, \.thermalEnabled))
                        Text("系统热状态提醒").font(.system(size: 10.5))
                        Spacer(minLength: 2)
                        CaiyuSwitch(model: model, label: "风扇恢复提醒", isOn: ruleBinding(model, \.fanFallbackEnabled))
                        Text("风扇恢复提醒").font(.system(size: 10.5))
                    }
                    HStack(spacing: 6) {
                        Text("冷却 \(Int(model.alertRules.cooldownSeconds / 60)) 分钟").font(.system(size: 10.5))
                        Spacer(minLength: 2)
                        Picker("冷却", selection: ruleBinding(model, \.cooldownSeconds)) {
                            Text("1 分钟").tag(60.0)
                            Text("5 分钟").tag(300.0)
                            Text("15 分钟").tag(900.0)
                        }.labelsHidden().pickerStyle(.menu).frame(width: 86)
                    }
                    HStack(spacing: 6) {
                        CaiyuSwitch(model: model, label: "安静时段", isOn: ruleBinding(model, \.quietEnabled))
                        Text("安静时段").font(.system(size: 10.5))
                        Spacer(minLength: 2)
                        if model.alertRules.quietEnabled {
                            Picker("开始", selection: ruleBinding(model, \.quietStartHour)) {
                                ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                            }.labelsHidden().pickerStyle(.menu).frame(width: 62)
                            Text("–").foregroundColor(model.muted)
                            Picker("结束", selection: ruleBinding(model, \.quietEndHour)) {
                                ForEach(0..<24, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                            }.labelsHidden().pickerStyle(.menu).frame(width: 62)
                            Text("时").font(.system(size: 10)).foregroundColor(model.muted)
                        }
                    }
                }
                .padding(8)
                .background(model.muted.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            if let event = model.alertLog.first {
                HStack(spacing: 5) {
                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 9.5)).foregroundColor(model.muted)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(event.title).font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
                        Text(event.detail).font(.system(size: 9.5)).foregroundColor(model.muted).lineLimit(1)
                    }
                    Spacer(minLength: 2)
                }
            }
            HStack(spacing: 6) {
                Button("测试提醒") { model.testAlert() }.buttonStyle(PondActionStyle(model: model))
                Button("清空记录") { model.clearAlertLog() }.buttonStyle(PondActionStyle(model: model)).disabled(model.alertLog.isEmpty)
                Spacer(minLength: 0)
                Text("日志最多 80 条").font(.system(size: 9.5)).foregroundColor(model.muted)
            }
        }
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    private func thresholdRow(_ title: String, enabled: Binding<Bool>, value: Binding<Double>, range: ClosedRange<Double>, unit: String) -> some View {
        HStack(spacing: 6) {
            CaiyuSwitch(model: model, label: title, isOn: enabled)
            Text(title).font(.system(size: 10.5)).frame(width: 82, alignment: .leading)
            Slider(value: value, in: range, step: 1).disabled(!enabled.wrappedValue)
            Text("\(Int(value.wrappedValue))\(unit)").font(.system(size: 9.5, weight: .semibold)).monospacedDigit().frame(width: 36, alignment: .trailing)
        }
        .opacity(enabled.wrappedValue ? 1 : 0.6)
    }
}

// MARK: - 设置页 0.11 扩展区（搜索、场景、备份、诊断、更新、无障碍）

enum SettingsExtraExport {
    case settingsBackup, history, diagnostics

    var filename: String {
        switch self {
        case .settingsBackup: return "Caiyu-Settings-Backup.json"
        case .history: return "Caiyu-History-Export.json"
        case .diagnostics: return "Caiyu-Diagnostics.zip"
        }
    }

    var contentType: UTType {
        switch self {
        case .settingsBackup, .history: return .json
        case .diagnostics: return .zip
        }
    }
}

struct SettingsAdvancedView: View {
    @ObservedObject var model: Monitor
    @State private var exportDocument: PondArchiveDocument?
    @State private var exportKind: SettingsExtraExport = .settingsBackup
    @State private var exportMessage = ""
    @State private var importing = false
    @State private var importMessage = ""
    @State private var resetTarget: String?
    @State private var confirmReset = false
    @State private var updateMessage = ""
    @State private var checkingUpdate = false
    @State private var newExcluded = ""
    @State private var showAllAdvanced = false

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var body: some View {
        Group {
            extraSection("新手场景预设") {
                Text("一键应用常用组合；随时可以再改。默认仍是组件全关、键盘监听 / 用机记录 / 网络历史 / 断网提示 / 剪贴板开启。")
                    .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    scenarioButton("极简", icon: "circle.dashed", detail: "只留时钟") { model.applyScenarioPreset(.minimal) }
                    scenarioButton("均衡", icon: "laptopcomputer", detail: "资源/时钟/电池 + 两行网速") { model.applyScenarioPreset(.balanced) }
                    scenarioButton("全量", icon: "waveform.path.ecg", detail: "全部组件 + 状态胶囊") { model.applyScenarioPreset(.observatory) }
                }
            }
            extraSection("统一提醒中心") { AlertRulesCard(model: model) }
            extraSection("能效预算与采样") {
                HStack {
                    label("leaf", "省电模式", "后台采样改为 6 秒；打开面板时仍 2 秒")
                    Spacer(minLength: 4)
                    CaiyuSwitch(model: model, label: "省电模式", isOn: $model.efficiencyMode)
                }
                HStack {
                    label("battery.75", "自适应采样", "使用电池且后台时降为 4 秒")
                    Spacer(minLength: 4)
                    CaiyuSwitch(model: model, label: "自适应采样", isOn: $model.adaptiveSampling)
                }
                Text("当前有效采样间隔：\(String(format: "%.0f", model.effectiveSampleInterval)) 秒（面板或全景可见时固定 2 秒）")
                    .font(.system(size: 10)).foregroundColor(model.muted)
            }
            extraSection("窗口切换与命令面板") {
                HStack(spacing: 6) {
                    Text("切换样式").font(.system(size: 11.5, weight: .medium))
                    Spacer(minLength: 3)
                    CaiyuSegmented(model: model, options: [("列表", 0), ("紧凑", 1), ("双列", 2)],
                                   selection: $model.switcherStyle, compact: true, labelSize: 10)
                        .frame(width: 154)
                }
                ShortcutRecorderRow(model: model, action: .commandPalette)
                ShortcutRecorderRow(model: model, action: .windowSwitcherApp)
                ShortcutRecorderRow(model: model, action: .windowSwitcherSpace)
                ShortcutRecorderRow(model: model, action: .menuBarPin1)
                ShortcutRecorderRow(model: model, action: .menuBarPin2)
                ShortcutRecorderRow(model: model, action: .menuBarPin3)
                Text("单项热键槽位在「菜单栏整理」页用图钉固定；通知权限关闭时提醒仍记录不弹窗。")
                    .font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            extraSection("键盘记录增强") {
                HStack(spacing: 6) {
                    statChip("今日 WPM", model.keyboardWPM.map { "\($0)" } ?? "—")
                    statChip("临时暂停", model.pond.snoozeUntil == nil ? "未暂停" : "剩余 \(max(0, Int(model.pond.snoozeUntil!.timeIntervalSinceNow / 60))) 分钟")
                    statChip("可导出", "JSON")
                }
                if model.pond.snoozeUntil == nil {
                    HStack(spacing: 6) {
                        Button("暂停 5 分钟") { model.pond.snooze(minutes: 5) }.buttonStyle(PondActionStyle(model: model))
                        Button("暂停 15 分钟") { model.pond.snooze(minutes: 15) }.buttonStyle(PondActionStyle(model: model))
                        Spacer(minLength: 0)
                    }
                } else {
                    Button("提前恢复键盘记录") { model.pond.endSnooze() }.buttonStyle(PondActionStyle(model: model, prominent: true))
                }
                let topApps = model.keyboardAppCounts.prefix(4)
                if topApps.isEmpty {
                    Text("今日按应用分布会在记录后显示；仅保存 bundle id，不保存窗口标题或键位内容。")
                        .font(.system(size: 10)).foregroundColor(model.muted)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(topApps.enumerated()), id: \.offset) { _, item in
                            HStack(spacing: 5) {
                                Text(displayAppName(item.name)).font(.system(size: 10.5)).lineLimit(1)
                                Spacer(minLength: 3)
                                Text("\(item.count) 次").font(.system(size: 10, weight: .semibold)).monospacedDigit().foregroundColor(model.mint)
                            }
                        }
                    }
                }
                Text("WPM 为估算值：今日按键 ÷ 今日活跃秒数 × 60 ÷ 5；仅在开启用机记录时有值。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            extraSection("剪贴板隐私与加密") {
                HStack {
                    label("lock.shield", "加密落盘", "AES-GCM；密钥存钥匙串；关闭后仅内存保存")
                    Spacer(minLength: 4)
                    CaiyuSwitch(model: model, label: "剪贴板加密落盘", isOn: $model.clipboardPersist)
                }
                HStack {
                    label("pause.circle", "隐私暂停", "暂停记录新复制内容；历史仍可查看")
                    Spacer(minLength: 4)
                    CaiyuSwitch(model: model, label: "暂停剪贴板记录", isOn: $model.clipboardPaused)
                }
                Text("不记录的应用 Bundle ID（点 × 移除）").font(.system(size: 10.5, weight: .medium)).foregroundColor(model.muted)
                if model.clipboardExcludedApps.isEmpty {
                    Text("当前没有排除项；密码管理器与钥匙串默认已排除。").font(.system(size: 9.5)).foregroundColor(model.muted)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 4) {
                            ForEach(model.clipboardExcludedApps.sorted(), id: \.self) { bundle in
                                HStack(spacing: 3) {
                                    Text(bundle).font(.system(size: 9, weight: .medium)).lineLimit(1)
                                    Button { model.clipboardExcludedApps.remove(bundle) } label: {
                                        Image(systemName: "xmark").font(.system(size: 7, weight: .bold))
                                    }.buttonStyle(.plain)
                                }
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(model.muted.opacity(0.10), in: Capsule())
                            }
                        }
                    }
                }
                HStack(spacing: 5) {
                    TextField("添加 bundle id 或应用名关键词", text: $newExcluded)
                        .textFieldStyle(.plain).font(.system(size: 10.5))
                        .padding(.horizontal, 7).padding(.vertical, 5)
                        .background(model.muted.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Button("添加") {
                        let value = newExcluded.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        guard !value.isEmpty else { return }
                        model.clipboardExcludedApps.insert(value)
                        newExcluded = ""
                    }.buttonStyle(PondActionStyle(model: model))
                }
                Text("另会自动跳过密码管理器类应用、被系统标记为 Concealed / Transient / Sensitive 的剪贴板项，以及疑似私钥 / 密码字段。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            extraSection("桌面组件与状态胶囊") {
                HStack(spacing: 6) {
                    ForEach(WidgetScenePreset.allCases, id: \.rawValue) { scene in
                        Button {
                            model.applyWidgetScene(scene)
                        } label: {
                            Label(scene.title, systemImage: scene.icon)
                                .font(.system(size: 10.5, weight: .medium))
                                .frame(maxWidth: .infinity).padding(.vertical, 6)
                                .background(model.mint.opacity(model.widgetScene == scene ? 0.16 : 0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(model.widgetScene == scene ? model.mint : model.ink)
                    }
                }
                HStack {
                    label("capsule", "状态胶囊（实验）", "顶部 292pt 浮动条：CPU / 内存 / 网速 / 电量，可拖动")
                    Spacer(minLength: 4)
                    CaiyuSwitch(model: model, label: "状态胶囊", isOn: $model.glanceBarEnabled)
                }
            }
            extraSection("备份、历史、诊断与更新") {
                HStack(spacing: 6) {
                    Button("导出设置") { prepareExport(.settingsBackup) }
                        .buttonStyle(PondActionStyle(model: model, prominent: true))
                    Button("导入设置") { importing = true }
                        .buttonStyle(PondActionStyle(model: model))
                }
                HStack(spacing: 6) {
                    Button("导出全部历史") { prepareExport(.history) }
                        .buttonStyle(PondActionStyle(model: model))
                    Button("生成诊断包") { prepareExport(.diagnostics) }
                        .buttonStyle(PondActionStyle(model: model))
                }
                if !exportMessage.isEmpty {
                    Text(exportMessage).font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                }
                if !importMessage.isEmpty {
                    Text(importMessage).font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                }
                Text("诊断包仅含版本、权限状态与资源摘要，不含窗口标题、剪贴板正文或键位明细。全部历史包含用机、键盘统计、提醒与风扇日志，不含剪贴板正文。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                Divider().opacity(0.4)
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("菜鱼 Mac 小助手 v\(version)").font(.system(size: 11.5, weight: .semibold))
                        Text(updateMessage.isEmpty ? "ad-hoc 本地签名；手动检查 GitHub Releases，不静默自动更新" : updateMessage)
                            .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 3)
                    Button(checkingUpdate ? "检查中…" : "检查更新") { checkUpdate() }
                        .buttonStyle(PondActionStyle(model: model))
                        .disabled(checkingUpdate)
                }
                Text("URL Scheme：caiyu://battery · caiyu://menubar · caiyu://overview · caiyu://screenshot?action=capture；可配合「快捷指令 → 打开 URL」。只读 CLI：菜鱼 Mac 小助手 --status / --json-status / --pages。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                Text("无障碍：所有开关带 VoiceOver 标签；开启「减少动态效果」后动画自动收起；无账号、无遥测、全量本地运行。文档提供中英双语。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                Text("安装包为本地 ad-hoc 签名，未做 Apple Developer ID 公证，也未内置 Sparkle；Homebrew Cask 模板随仓库提供，需自行启用 Tap。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            extraSection("分区重置") {
                Text("只重置对应分区，不影响其他设置；可先导出设置备份。").font(.system(size: 10)).foregroundColor(model.muted)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)], spacing: 5) {
                    resetButton("提醒规则", "alerts")
                    resetButton("剪贴板隐私", "clipboard")
                    resetButton("菜单栏整理", "menubar")
                    resetButton("桌面组件", "widgets")
                    resetButton("风扇曲线", "fan")
                    resetButton("电池养护", "battery")
                }
            }
        }
        .fileExporter(isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
                      document: exportDocument, contentType: exportKind.contentType,
                      defaultFilename: exportKind.filename) { result in
            switch result {
            case .success(let url): exportMessage = "已导出：\(url.lastPathComponent)"
            case .failure(let error): exportMessage = SettingsExport.isCancellation(error) ? "" : "导出失败：\(error.localizedDescription)"
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    let payload = try JSONDecoder().decode(SettingsBackupPayload.self, from: data)
                    let count = try SettingsBackupKeys.restore(payload)
                    model.reloadFromPreferencesAfterImport()
                    importMessage = "已导入 \(count) 项设置：\(url.lastPathComponent)"
                } catch {
                    importMessage = "导入失败：文件不是有效的菜鱼设置备份。"
                }
            case .failure(let error):
                importMessage = SettingsExport.isCancellation(error) ? "" : "导入失败：\(error.localizedDescription)"
            }
        }
        .confirmationDialog("重置「\(resetTarget ?? "")」？", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("确认重置", role: .destructive) {
                if let resetTarget { model.resetSettingsSection(resetTarget) }
                resetTarget = nil
            }
            Button("取消", role: .cancel) { resetTarget = nil }
        } message: {
            Text("只影响该分区，键盘记录、用机历史与剪贴板内容不会被删除。")
        }
    }

    private func extraSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundColor(model.ink.opacity(0.88))
            VStack(alignment: .leading, spacing: 8) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(model.surface.opacity(model.light ? 0.8 : 0.64), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(model.hairline, lineWidth: 1))
        }
    }

    private func label(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundColor(model.mint)
                .frame(width: 22, height: 22).background(model.mint.opacity(0.11), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 11.5, weight: .medium))
                Text(detail).font(.system(size: 9.5)).foregroundColor(model.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func scenarioButton(_ title: String, icon: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundColor(model.mint)
                Text(title).font(.system(size: 11, weight: .semibold)).foregroundColor(model.ink)
                Text(detail).font(.system(size: 8.5)).foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 6)
            .background(model.mint.opacity(0.07), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(model.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func statChip(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 8.5, weight: .medium)).foregroundColor(model.muted)
            Text(value).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundColor(model.mint).monospacedDigit().lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(model.muted.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func resetButton(_ title: String, _ key: String) -> some View {
        Button {
            resetTarget = title
            confirmReset = true
        } label: {
            Text("重置\(title)").font(.system(size: 10.5, weight: .medium))
                .frame(maxWidth: .infinity).padding(.vertical, 5)
                .background(model.coral.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain).foregroundColor(model.ink.opacity(0.82))
        .disabled(model.pond.isPreview)
    }

    private func displayAppName(_ bundle: String) -> String {
        if let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundle }) {
            return app.localizedName ?? bundle
        }
        return bundle
    }

    private func prepareExport(_ kind: SettingsExtraExport) {
        guard exportDocument == nil else { return }
        exportKind = kind
        do {
            let data: Data
            switch kind {
            case .settingsBackup:
                guard let payload = SettingsBackupKeys.capture() else { throw CocoaError(.fileWriteUnknown) }
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                encoder.dateEncodingStrategy = .iso8601
                data = try encoder.encode(payload)
            case .history:
                data = try HistoryExport.make(model: model)
            case .diagnostics:
                let url = try DiagnosticBundle.make(model: model)
                data = try Data(contentsOf: url)
            }
            exportDocument = PondArchiveDocument(data: data)
            exportMessage = ""
        } catch {
            exportMessage = "导出失败：\(error.localizedDescription)"
        }
    }

    private func checkUpdate() {
        guard !checkingUpdate else { return }
        checkingUpdate = true
        updateMessage = "正在连接 GitHub Releases…"
        UpdateChecker.check(current: version) { result in
            checkingUpdate = false
            updateMessage = result.message
            if result.updateAvailable, let url = result.url {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
