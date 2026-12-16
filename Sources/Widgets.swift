import SwiftUI

/// 桌面资源卡片：CPU / 内存 / 磁盘环形仪表，底部显示网络与电量。
struct ResourceCard: View {
    @ObservedObject var model: Monitor
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var status: (text: String, color: Color) {
        if let cpu = model.usage.cpu, cpu >= 88 { return ("负载偏高", model.coral) }
        if let memory = model.usage.memory, memory >= 90 { return ("内存吃紧", model.apricot) }
        return ("运行平稳", model.mint)
    }

    var body: some View {
        let status = status
        VStack(spacing: 11) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg").font(.system(size: 11, weight: .semibold)).foregroundColor(model.mint)
                Text("系统资源").font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer()
                Circle().fill(status.color).frame(width: 5, height: 5)
                Text(status.text).font(.system(size: 10, weight: .medium)).foregroundColor(status.color)
            }
            HStack(spacing: 0) {
                gauge("CPU", model.usage.cpu, model.mint)
                gauge("内存", model.usage.memory, model.sky)
                gauge("磁盘", model.usage.disk, model.apricot)
            }
            Divider().opacity(0.45)
            HStack(spacing: 12) {
                WidgetBadge(icon: "arrow.down", text: model.speedText(model.usage.networkDown), color: model.mint)
                WidgetBadge(icon: "arrow.up", text: model.speedText(model.usage.networkUp), color: model.sky)
                Spacer()
                WidgetBadge(icon: "battery.75", text: model.power.charge, color: model.muted)
            }
        }
        .padding(16)
        .frame(width: 356, height: 192)
        .foregroundColor(model.ink)
        .background {
            ZStack {
                LinearGradient(colors: [model.surface.opacity(0.97), model.surface.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [model.mint.opacity(model.light ? 0.16 : 0.18), .clear], center: .topLeading, startRadius: 4, endRadius: 170)
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.09 : 0.28), radius: 14, x: 0, y: 6)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("系统资源，CPU \(model.usage.cpu.map { "\($0)%" } ?? "不可用")，内存 \(model.usage.memory.map { "\($0)%" } ?? "不可用")，磁盘 \(model.usage.disk.map { "\($0)%" } ?? "不可用")，\(status.text)")
    }

    private func gauge(_ title: String, _ value: Int?, _ color: Color) -> some View {
        let progress = min(1, max(0, Double(value ?? 0) / 100))
        return VStack(spacing: 6) {
            ZStack {
                Circle().stroke(color.opacity(0.16), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduced ? nil : .easeOut(duration: 0.4), value: progress)
                Text(value.map { "\($0)%" } ?? "—")
                    .font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
            }.frame(width: 56, height: 56)
            Text(title).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// 桌面键盘记录卡：展示自然累计与当天时段分布，不提供每日目标。
struct PondWidget: View {
    @ObservedObject var model: Monitor
    @ObservedObject var pond: Pond
    var fixedDate: Date?
    var width: CGFloat? = 356
    var desktopInteraction = false
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.pondStaticPreview) private var staticPreview
    private var reduced: Bool { systemReduced || staticPreview }

    var body: some View {
        if let fixedDate { content(now: fixedDate) }
        else {
            TimelineView(.periodic(from: .now, by: 60)) { context in content(now: context.date) }
        }
    }

    private func content(now: Date) -> some View {
        let log = pond.log
        let today = log.data(for: .today, now: now)
        let peak = max(1, today.hours.max() ?? 1)
        let leader = today.counts.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
        return HStack(spacing: 13) {
            ZStack {
                PondScene(light: model.light, stage: log.stage, companions: [], paused: reduced)
                    .frame(width: 72, height: 54)
                    .background(model.mint.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            }
            .overlay {
                if desktopInteraction {
                    PondWidgetDragRegion().help("拖动鱼塘图案移动桌面卡").accessibilityHidden(true)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("今日键盘记录").font(.system(size: 13, weight: .semibold, design: .rounded))
                    Text("Lv.\(log.stage + 1)").font(.system(size: 10.5, weight: .medium)).foregroundColor(model.mint).lineLimit(1)
                    Spacer(minLength: 2)
                    if let open = model.revealTodayHeatmap {
                        if desktopInteraction {
                            PondWidgetOpenButton(light: model.light, open: open).frame(width: 73, height: 27)
                        } else {
                            Button(action: open) { Label("热力图", systemImage: "keyboard") }
                                .buttonStyle(PondActionStyle(model: model))
                                .help("打开鱼塘的今日热力图")
                                .accessibilityLabel("查看今日热力图")
                                .accessibilityIdentifier("pond.widget.today-heatmap")
                        }
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(today.total.formatted()).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    Text("次").font(.system(size: 10.5, weight: .medium)).foregroundColor(model.muted)
                    Spacer(minLength: 2)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("今日键盘记录 \(today.total) 次，等级 \(log.stage + 1)")
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(today.hours.indices, id: \.self) { hour in
                        let count = today.hours[hour]
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(count == 0 ? model.mint.opacity(0.16) : count == peak ? model.apricot : model.mint.opacity(0.72))
                            .frame(maxWidth: .infinity)
                            .frame(height: count == 0 ? 2 : max(3, 16 * CGFloat(count) / CGFloat(peak)))
                    }
                }
                .frame(height: 16, alignment: .bottom)
                .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(PondLog.titles[log.stage])
                    Spacer(minLength: 2)
                    if let leader { Text("最常用 \(Pond.name(leader, windows: model.keyboardLayout == 1))") }
                }.font(.caption2).foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(14)
        .frame(width: width, height: 140)
        .foregroundColor(model.ink)
        .background {
            ZStack {
                LinearGradient(colors: [model.surface.opacity(0.97), model.background.opacity(0.96)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [model.mint.opacity(model.light ? 0.13 : 0.15), .clear], center: .topTrailing, startRadius: 4, endRadius: 150)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.08 : 0.28), radius: 14, x: 0, y: 6)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .accessibilityElement(children: .contain)
    }
}

/// 只在独立桌面面板上使用。第一次点击可用，但面板不会成为 key window。
struct PondWidgetOpenButton: NSViewRepresentable {
    let light: Bool
    let open: () -> Void

    final class Control: NSButton {
        var open: (() -> Void)?
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        @objc func showHeatmap() { open?() }
    }

    func makeNSView(context: Context) -> Control {
        let button = Control(frame: .zero)
        button.title = "热力图"
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: nil)
        button.imagePosition = .imageLeading
        button.toolTip = "打开鱼塘的今日热力图"
        button.setAccessibilityLabel("查看今日热力图")
        button.setAccessibilityIdentifier("pond.widget.today-heatmap")
        button.target = button
        button.action = #selector(Control.showHeatmap)
        return button
    }

    func updateNSView(_ button: Control, context: Context) {
        button.open = open
        button.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
    }
}

/// SwiftUI 渲染层不一定允许背景拖窗。这块独立区域只接收面板内的鼠标事件。
struct PondWidgetDragRegion: NSViewRepresentable {
    final class Surface: NSView {
        private var start: (pointer: NSPoint, origin: NSPoint)?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard let window, window.isMovable else { return }
            start = (window.convertPoint(toScreen: event.locationInWindow), window.frame.origin)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window, let start else { return }
            let pointer = window.convertPoint(toScreen: event.locationInWindow)
            window.setFrameOrigin(NSPoint(x: start.origin.x + pointer.x - start.pointer.x,
                                          y: start.origin.y + pointer.y - start.pointer.y))
        }

        override func mouseUp(with event: NSEvent) { start = nil }
    }

    func makeNSView(context: Context) -> Surface { Surface() }
    func updateNSView(_ nsView: Surface, context: Context) {}
}

final class PondDesktopPanel: NSPanel {
    static let size = NSSize(width: 356, height: 140)
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 桌面时钟小组件：大号时间、问候语与今日进度环，每 30 秒刷新一次。
struct ClockWidget: View {
    @ObservedObject var model: Monitor
    var fixedDate: Date?

    var body: some View {
        if let fixedDate {
            ClockFace(model: model, date: fixedDate)
        } else {
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                ClockFace(model: model, date: timeline.date)
            }
        }
    }
}

struct ClockFace: View {
    @ObservedObject var model: Monitor
    let date: Date

    private static let weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    struct Parts {
        let time: String
        let dateLine: String
        let greeting: String
        let isNight: Bool
        let dayFraction: Double
    }

    static func greeting(hour: Int) -> String {
        switch hour {
        case 5..<9: return "清晨好，慢慢醒来"
        case 9..<12: return "上午好，专注一会儿"
        case 12..<14: return "午间好，记得歇口气"
        case 14..<18: return "下午好，继续向前"
        case 18..<23: return "晚上好，收个尾"
        default: return "夜深了，早点休息"
        }
    }

    static func parts(of date: Date) -> Parts {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute, .weekday, .month, .day], from: date)
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        let weekday = ((components.weekday ?? 1) - 1 + 7) % 7
        let fraction = Double(hour * 3600 + minute * 60) / 86400
        return Parts(
            time: String(format: "%02d:%02d", hour, minute),
            dateLine: "\(components.month ?? 1)月\(components.day ?? 1)日 · \(weekdays[weekday])",
            greeting: greeting(hour: hour),
            isNight: hour < 6 || hour >= 19,
            dayFraction: fraction
        )
    }

    var body: some View {
        let parts = Self.parts(of: date)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: parts.isNight ? "moon.stars.fill" : "sun.max.fill").font(.system(size: 10, weight: .semibold))
                    Text(parts.greeting).font(.system(size: 10.5, weight: .medium))
                }
                .foregroundColor(parts.isNight ? model.sky : model.mint)
                Text(parts.time)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .tracking(0.5)
                Text(parts.dateLine).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
            }
            Spacer(minLength: 4)
            VStack(spacing: 4) {
                ZStack {
                    Circle().stroke(model.muted.opacity(0.16), lineWidth: 4.5)
                    Circle()
                        .trim(from: 0, to: max(0.03, parts.dayFraction))
                        .stroke(model.accent, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Image(systemName: parts.isNight ? "moon.fill" : "sun.max.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(parts.isNight ? model.sky : model.apricot)
                        Text("\(Int((parts.dayFraction * 100).rounded()))%")
                            .font(.system(size: 8, weight: .semibold, design: .rounded))
                            .foregroundColor(model.muted).monospacedDigit()
                    }
                }
                .frame(width: 56, height: 56)
                Text("今日进度").font(.system(size: 9.5)).foregroundColor(model.muted)
            }
        }
        .padding(.horizontal, 16)
        .frame(width: 356, height: 124)
        .foregroundColor(model.ink)
        .background {
            ZStack {
                LinearGradient(colors: [model.surface.opacity(0.97), model.background.opacity(0.95)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [model.sky.opacity(model.light ? 0.14 : 0.16), .clear], center: .topTrailing, startRadius: 4, endRadius: 145)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.08 : 0.28), radius: 14, x: 0, y: 6)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(parts.greeting)，\(parts.time)，\(parts.dateLine)")
    }
}

/// 「组件」页：集中管理四个桌面小组件与置顶开关。
struct WidgetCenterView: View {
    @ObservedObject var model: Monitor

    private var activeCount: Int {
        [model.card, model.pondWidget, model.aquarium, model.clockWidget].filter { $0 }.count
    }

    private var anyActive: Bool { activeCount > 0 }

    private var allActive: Bool {
        model.card && model.pondWidget && model.aquarium && model.clockWidget
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("桌面小组件").font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text("把常用信息放到桌面，拖动即可调整位置").font(.system(size: 10.5)).foregroundColor(model.muted)
                }
                Spacer()
                StatusChip(text: "\(activeCount) / 4 已开启", icon: nil, color: activeCount > 0 ? model.mint : model.muted)
            }
            widgetRow(icon: "waveform.path.ecg", color: model.mint, title: "系统资源卡片", detail: "CPU、内存、磁盘、网络与电量", isOn: $model.card)
            widgetRow(icon: "chart.bar.xaxis", color: model.sky, title: "今日鱼塘", detail: "累计等级、常用键与 24 小时节奏", isOn: $model.pondWidget)
            widgetRow(icon: "fish", color: model.apricot, title: "桌面鱼缸", detail: "会游动的小鱼、水草和气泡", isOn: $model.aquarium)
            widgetRow(icon: "clock", color: model.mint, title: "桌面时钟", detail: "大号时间、日期问候与今日进度", isOn: $model.clockWidget)
            HStack(spacing: 9) {
                Image(systemName: "pin").font(.system(size: 11, weight: .semibold)).foregroundColor(model.muted).frame(width: 28, height: 28)
                    .background(model.muted.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("置于其他窗口上方").font(.system(size: 12.5, weight: .medium))
                    Text("所有桌面小组件都会浮在最前").font(.system(size: 10)).foregroundColor(model.muted)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "置于其他窗口上方", isOn: $model.floating)
            }
            .padding(8)
            .background(model.surface.opacity(0.62), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(model.hairline, lineWidth: 1))
            .opacity(anyActive ? 1 : 0.5)
            .disabled(!anyActive)
            HStack(spacing: 5) {
                Image(systemName: "hand.draw").font(.system(size: 10))
                Text("位置会自动记住").font(.system(size: 10.5))
                Spacer()
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        let target = !allActive
                        model.card = target
                        model.pondWidget = target
                        model.aquarium = target
                        model.clockWidget = target
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: allActive ? "rectangle.compress.vertical" : "square.grid.2x2").font(.system(size: 9, weight: .semibold))
                        Text(allActive ? "全部收起" : "全部开启").font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(model.mint)
                }
                .buttonStyle(.plain)
                .help(allActive ? "关闭全部桌面小组件" : "开启全部桌面小组件")
                Button {
                    model.resetWidgets?()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.counterclockwise").font(.system(size: 9, weight: .semibold))
                        Text("重置位置").font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(anyActive ? model.mint : model.muted.opacity(0.5))
                }
                .buttonStyle(.plain)
                .disabled(!anyActive)
                .help("把桌面小组件放回屏幕右上角")
            }.foregroundColor(model.muted)
            Spacer(minLength: 0)
        }
    }

    private func widgetRow(icon: String, color: Color, title: String, detail: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundColor(color)
                .frame(width: 28, height: 28)
                .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 12.5, weight: .medium))
                Text(detail).font(.system(size: 10)).foregroundColor(model.muted)
            }
            Spacer(minLength: 4)
            CaiyuSwitch(model: model, label: title, isOn: isOn)
        }
        .padding(8)
        .background(model.surface.opacity(isOn.wrappedValue ? 0.9 : 0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(isOn.wrappedValue ? model.mint.opacity(0.22) : model.hairline, lineWidth: 1))
    }
}
