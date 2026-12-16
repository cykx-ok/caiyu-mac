import SwiftUI

private struct PondStaticPreviewKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// 仅让隔离预览模拟减少动态，不修改系统设置，也不能覆盖系统的开启状态。
    var pondStaticPreview: Bool {
        get { self[PondStaticPreviewKey.self] }
        set { self[PondStaticPreviewKey.self] = newValue }
    }
}

extension Monitor {
    var background: Color { Color(hex: light ? 0xF7F9FC : 0x121A32) }
    var surface: Color { Color(hex: light ? 0xFFFEFA : 0x1A2340) }
    var ink: Color { Color(hex: light ? 0x192849 : 0xF6F7FF) }
    var muted: Color { Color(hex: light ? 0x536887 : 0xB1BDDC) }
    var mint: Color { Color(hex: light ? 0x096F80 : 0x83EDDA) }
    var apricot: Color { Color(hex: light ? 0xED905E : 0xFFBF8E) }
    var sky: Color { Color(hex: light ? 0x4164AD : 0x91B6FF) }
    var coral: Color { Color(hex: light ? 0xC9605F : 0xF0A0A0) }
    var hairline: Color { muted.opacity(light ? 0.14 : 0.18) }
    /// 杏色还是装饰色；正文使用更深的同色系颜色，以保证浅色背景上的对比度。
    var pondWarmInk: Color { Color(hex: light ? 0x804323 : 0xFFBF8E) }

    var canvas: LinearGradient {
        LinearGradient(
            colors: light
                ? [Color(hex: 0xF6FAFD), Color(hex: 0xECF4FB), Color(hex: 0xF8F4F0)]
                : [Color(hex: 0x0D1530), Color(hex: 0x141D3E), Color(hex: 0x0F1A36)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var accent: LinearGradient {
        LinearGradient(
            colors: light ? [Color(hex: 0x0E8CA0), Color(hex: 0x22B39A)] : [Color(hex: 0x83EDDA), Color(hex: 0x62BDD9)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// 深海 / 日间通用的柔光背景：渐变底、两团柔光与低对比水纹星光。
/// 水纹缓慢起伏、星光错落闪烁；开启减弱动态或静帧预览时保持完整静帧。
struct CanvasBackdrop: View {
    @ObservedObject var model: Monitor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pondStaticPreview) private var staticPreview

    private var still: Bool { reduceMotion || staticPreview || CommandLine.arguments.contains("--check") }

    var body: some View {
        Group {
            if still {
                backdrop(phase: 0, animate: false)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 10)) { timeline in
                    backdrop(phase: timeline.date.timeIntervalSinceReferenceDate, animate: true)
                }
            }
        }
        .clipped()
        .ignoresSafeArea()
    }

    private func backdrop(phase: TimeInterval, animate: Bool) -> some View {
        let waveX: CGFloat = animate ? CGFloat(sin(phase * .pi / 5)) * 8 : 0
        let waveY: CGFloat = animate ? CGFloat(sin(phase * .pi / 5 + 1.1)) * 2.2 : 0
        let offsets: [TimeInterval] = [0, 3, 1.5]
        let twinkle: [Double] = (0..<3).map { index in
            animate ? 0.76 - 0.24 * cos((phase + offsets[index]) * .pi / 2) : 1
        }
        return ZStack {
            model.canvas
            RadialGradient(
                colors: [model.mint.opacity(model.light ? 0.20 : 0.17), .clear],
                center: .topTrailing, startRadius: 8, endRadius: 230
            )
            RadialGradient(
                colors: [model.apricot.opacity(model.light ? 0.17 : 0.11), .clear],
                center: .bottomLeading, startRadius: 8, endRadius: 220
            )
            WaveLines()
                .stroke(model.mint.opacity(model.light ? 0.16 : 0.13), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .offset(x: waveX, y: waveY)
            Image(systemName: "sparkle").font(.system(size: 10)).foregroundColor(model.apricot.opacity((model.light ? 0.38 : 0.30) * twinkle[0])).offset(x: 152, y: 82)
            Image(systemName: "sparkle").font(.system(size: 8)).foregroundColor(model.apricot.opacity((model.light ? 0.32 : 0.24) * twinkle[1])).offset(x: -154, y: -118)
            Image(systemName: "sparkle").font(.system(size: 6)).foregroundColor(model.mint.opacity((model.light ? 0.30 : 0.24) * twinkle[2])).offset(x: 118, y: 176)
        }
    }
}

/// 标题栏里的小鱼：仅在面板可见且未减弱动态时轻轻起伏，不摇晃文字。
struct BrandFishMark: View {
    var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pondStaticPreview) private var staticPreview

    var body: some View {
        let still = paused || reduceMotion || staticPreview || CommandLine.arguments.contains("--check")
        Group {
            if still {
                Art.fish.resizable().scaledToFit().frame(width: 28)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 12)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    Art.fish.resizable().scaledToFit().frame(width: 28)
                        .offset(y: CGFloat(sin(time * .pi / 3)) * 1.4)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// 两条低对比的海浪线，给背景一点层次但不会抢内容。
struct WaveLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for delta in [CGFloat(0), 18] {
            let y = rect.height - 30 + delta
            path.move(to: CGPoint(x: -8, y: y))
            path.addCurve(
                to: CGPoint(x: rect.width + 8, y: y - 8),
                control1: CGPoint(x: rect.width * 0.30, y: y - 26),
                control2: CGPoint(x: rect.width * 0.70, y: y + 14)
            )
        }
        return path
    }
}

/// 自绘开关：薄荷渐变轨道 + 柔和滑块，避免系统开关在不同外观下的灰色描边。
struct CaiyuSwitch: View {
    @ObservedObject var model: Monitor
    let label: String
    @Binding var isOn: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.pondStaticPreview) private var staticPreview
    @FocusState private var focused: Bool

    var body: some View {
        Button {
            withAnimation(reduced || staticPreview ? nil : .spring(response: 0.26, dampingFraction: 0.82)) { isOn.toggle() }
        } label: {
            ZStack {
                Capsule()
                    .fill(isOn ? AnyShapeStyle(model.accent) : AnyShapeStyle(model.muted.opacity(0.22)))
                    .overlay(Capsule().stroke(isOn ? model.mint.opacity(0.25) : model.hairline, lineWidth: 1))
                Circle()
                    .fill(Color.white)
                    .frame(width: 18, height: 18)
                    .shadow(color: .black.opacity(0.18), radius: 2, x: 0, y: 1)
                    .offset(x: isOn ? 9 : -9)
            }
            .frame(width: 42, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focused)
        .overlay(Capsule().stroke(focused ? model.ink : .clear, lineWidth: 1.5))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }
}

extension View {
    /// 统一的玻璃卡片：柔和渐变、细描边与轻阴影。
    func caiyuCard(_ model: Monitor, radius: CGFloat = 16, padding: CGFloat = 14, shadow: Bool = true) -> some View {
        self.padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient(
                        colors: [model.surface.opacity(model.light ? 0.98 : 0.94), model.surface.opacity(model.light ? 0.88 : 0.86)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
            )
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(model.hairline, lineWidth: 1))
            .shadow(color: .black.opacity(shadow ? (model.light ? 0.06 : 0.22) : 0), radius: 12, x: 0, y: 5)
    }
}

struct HeaderIconButton: View {
    @ObservedObject var model: Monitor
    let icon: String
    var active = false
    let help: String
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .foregroundColor(active ? model.mint : model.ink.opacity(0.82))
                .background(model.surface.opacity(active ? 0.92 : hovering ? 0.86 : 0.62), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(active ? model.mint.opacity(0.45) : hovering ? model.mint.opacity(0.28) : model.hairline, lineWidth: 1))
                .animation(reduced ? nil : .easeOut(duration: 0.14), value: hovering)
        }
        .buttonStyle(CaiyuPressStyle())
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// 轻量按压反馈：缩放 + 降低一点透明度。
struct CaiyuPressStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.pondStaticPreview) private var staticPreview
    private var reduced: Bool { systemReduced || staticPreview }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduced ? scale : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 带图标的两行栅格导航：12 格容纳 11 个一级页面与「设置」入口。
struct AppTabBar: View {
    struct Tab: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    static let columns = 6
    static let rowCount = 2
    static let cellHeight: CGFloat = 31

    static let tabs = [
        Tab(id: AppPage.battery, title: "电池", icon: "battery.75"),
        Tab(id: AppPage.fan, title: "风扇", icon: "fanblades"),
        Tab(id: AppPage.hardware, title: "硬件", icon: "cpu"),
        Tab(id: AppPage.keyboard, title: "键盘记录", icon: "keyboard"),
        Tab(id: AppPage.activity, title: "活动", icon: "waveform.path.ecg"),
        Tab(id: AppPage.clipboard, title: "剪贴板", icon: "doc.on.clipboard"),
        Tab(id: AppPage.widgets, title: "组件", icon: "square.grid.2x2"),
        Tab(id: AppPage.windows, title: "窗口", icon: "rectangle.on.rectangle"),
        Tab(id: AppPage.screenshot, title: "截图", icon: "camera.viewfinder"),
        Tab(id: AppPage.wifi, title: "Wi‑Fi", icon: "wifi"),
        Tab(id: AppPage.menuBar, title: "菜单栏", icon: "menubar.rectangle"),
        Tab(id: AppPage.settings, title: "设置", icon: "gearshape"),
    ]

    static func shortcutKey(for id: Int) -> (key: KeyEquivalent, modifiers: EventModifiers)? {
        switch id {
        case AppPage.menuBar:
            return ("b", [.command, .shift])
        case AppPage.settings:
            return nil
        default:
            guard let index = tabs.firstIndex(where: { $0.id == id }), index < 10 else { return nil }
            return (KeyEquivalent(Character(index == 9 ? "0" : String(index + 1))), .command)
        }
    }

    @ObservedObject var model: Monitor
    @Binding var page: Int
    @Binding var showSettings: Bool
    @Namespace private var namespace
    @State private var hovered: Int?
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: Self.columns), spacing: 2) {
            ForEach(Array(Self.tabs.enumerated()), id: \.element.id) { index, tab in
                let selected = tab.id == AppPage.settings ? showSettings : (!showSettings && page == tab.id)
                Button {
                    withAnimation(reduced ? nil : .spring(response: 0.32, dampingFraction: 0.82)) {
                        if tab.id == AppPage.settings {
                            showSettings = true
                        } else {
                            page = tab.id
                            showSettings = false
                        }
                    }
                } label: {
                    VStack(spacing: 1.5) {
                        Image(systemName: tab.icon).font(.system(size: 11.5, weight: .semibold))
                        Text(tab.title).font(.system(size: 9.5, weight: .medium)).lineLimit(1).minimumScaleFactor(0.76)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.cellHeight)
                    .foregroundColor(selected ? model.mint : hovered == tab.id ? model.ink : model.muted)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(model.mint.opacity(model.light ? 0.13 : 0.16))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(model.mint.opacity(0.24), lineWidth: 1))
                                .matchedGeometryEffect(id: "activeTab", in: namespace)
                        } else if hovered == tab.id {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(model.mint.opacity(model.light ? 0.06 : 0.08))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(CaiyuPressStyle(scale: 0.98))
                .onHover { inside in
                    if inside { hovered = tab.id } else if hovered == tab.id { hovered = nil }
                }
                .modifier(OptionalTabShortcut(shortcut: Self.shortcutKey(for: tab.id)))
                .accessibilityLabel(tab.title)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(model.surface.opacity(model.light ? 0.72 : 0.6)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(model.hairline, lineWidth: 1))
    }
}

private struct OptionalTabShortcut: ViewModifier {
    let shortcut: (key: KeyEquivalent, modifiers: EventModifiers)?

    @ViewBuilder func body(content: Content) -> some View {
        if let shortcut {
            content.keyboardShortcut(shortcut.key, modifiers: shortcut.modifiers)
        } else {
            content
        }
    }
}

struct StatusChip: View {
    let text: String
    let icon: String?
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 9, weight: .semibold)) }
            Text(text).font(.system(size: 10.5, weight: .medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundColor(color)
        .background(color.opacity(0.13), in: Capsule())
    }
}

/// 自绘分段选择器：与标签栏一致的薄荷选中态和柔和底轨。
struct CaiyuSegmented<Value: Hashable>: View {
    @ObservedObject var model: Monitor
    let options: [(label: String, value: Value)]
    @Binding var selection: Value
    var compact = false
    var labelSize: CGFloat? = nil
    @Namespace private var namespace
    @State private var hovered: Int?
    @FocusState private var focus: Int?
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.pondStaticPreview) private var staticPreview

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                let selected = selection == option.value
                Button {
                    withAnimation(systemReduced || staticPreview ? nil : .spring(response: 0.28, dampingFraction: 0.84)) { selection = option.value }
                } label: {
                    Text(option.label)
                        .font(.system(size: labelSize ?? (compact ? 10.5 : 11.5), weight: selected ? .semibold : .medium))
                        .foregroundColor(selected ? model.mint : hovered == index ? model.ink : model.muted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, compact ? 4 : 5)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(model.mint.opacity(model.light ? 0.13 : 0.16))
                                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(model.mint.opacity(0.24), lineWidth: 1))
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            } else if hovered == index {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(model.mint.opacity(model.light ? 0.06 : 0.08))
                            }
                        }
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(focus == index ? model.ink : .clear, lineWidth: 1.6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(CaiyuPressStyle(scale: 0.98))
                .focused($focus, equals: index)
                .onHover { inside in
                    if inside { hovered = index } else if hovered == index { hovered = nil }
                }
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(model.surface.opacity(model.light ? 0.82 : 0.6)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
    }
}

/// 轻量迷你趋势线：自动归一化，带柔光面积与末端圆点。
struct CaiyuSparkline: View {
    @ObservedObject var model: Monitor
    let values: [Double]
    var color: Color?

    var body: some View {
        let tint = color ?? model.mint
        GeometryReader { proxy in
            let width = max(1, proxy.size.width)
            let height = max(1, proxy.size.height)
            let data: [Double] = values.count >= 2 ? values : [values.first ?? 0, values.first ?? 0]
            let low = data.min() ?? 0
            let high = data.max() ?? 1
            let span = max(1, high - low)
            let points = data.enumerated().map { index, value in
                CGPoint(
                    x: width * CGFloat(index) / CGFloat(max(1, data.count - 1)),
                    y: height - 3 - CGFloat((value - low) / span) * max(0, height - 6)
                )
            }
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: height))
                    for point in points { path.addLine(to: point) }
                    path.addLine(to: CGPoint(x: width, y: height))
                    path.closeSubpath()
                }
                .fill(LinearGradient(colors: [tint.opacity(0.24), tint.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                Path { path in
                    path.move(to: points[0])
                    for point in points.dropFirst() { path.addLine(to: point) }
                }
                .stroke(tint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                Circle().fill(tint).frame(width: 5, height: 5).position(points[points.count - 1])
            }
        }
        .accessibilityHidden(true)
    }
}

/// 统一的圆角进度条，替代系统细线进度条。
struct CaiyuProgress: View {
    @ObservedObject var model: Monitor
    let value: Double
    let total: Double
    var color: Color?
    var height: CGFloat = 6
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.pondStaticPreview) private var staticPreview

    var body: some View {
        let fraction = total > 0 ? max(0, min(1, value / total)) : 0
        let fill: AnyShapeStyle = color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(model.accent)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(model.muted.opacity(0.16))
                Capsule().fill(fill)
                    .frame(width: max(fraction > 0 ? height : 0, proxy.size.width * fraction))
                    .animation(reduced || staticPreview ? nil : .easeOut(duration: 0.35), value: fraction)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("进度")
        .accessibilityValue("\(Int((fraction * 100).rounded()))%")
    }
}

/// 桌面小组件中使用的紧凑净值 / 标签。
struct WidgetBadge: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 9, weight: .semibold))
            Text(text).font(.system(size: 10, weight: .medium)).monospacedDigit()
        }
        .foregroundColor(color)
    }
}
