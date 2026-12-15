import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// 品牌插画用 NSImage 预先解码，离线截静帧时也能画出来。
enum Art {
    private static func load(_ name: String) -> NSImage? {
        guard let path = Bundle.main.path(forResource: name, ofType: "png") else { return nil }
        return NSImage(contentsOfFile: path)
    }
    static let fish = load("fish").map { Image(nsImage: $0) } ?? Image("fish")
    static let current = load("current").map { Image(nsImage: $0) } ?? Image("current")
}

extension Monitor {
    var background: Color { Color(hex: light ? 0xF7F9FC : 0x121A32) }
    var surface: Color { Color(hex: light ? 0xFFFEFA : 0x1A2340) }
    var ink: Color { Color(hex: light ? 0x192849 : 0xF6F7FF) }
    var muted: Color { Color(hex: light ? 0x536887 : 0xB1BDDC) }
    var mint: Color { Color(hex: light ? 0x096F80 : 0x83EDDA) }
}

struct ResourceCard: View {
    @ObservedObject var model: Monitor
    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Label("系统资源", systemImage: "waveform.path.ecg").font(.headline)
                Spacer()
                Text("每 2 秒更新").font(.caption).foregroundColor(model.muted)
            }
            HStack(spacing: 0) {
                gauge("CPU", model.usage.cpu, model.mint)
                gauge("内存", model.usage.memory, Color(hex: model.light ? 0x4164AD : 0x91B6FF))
                gauge("磁盘", model.usage.disk, Color(hex: model.light ? 0xA85222 : 0xFFBF8E))
            }
        }
        .padding(18).frame(width: 356, height: 176).foregroundColor(model.ink)
        .background(model.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(model.muted.opacity(0.22)))
    }

    func gauge(_ title: String, _ value: Int?, _ color: Color) -> some View {
        VStack(spacing: 9) {
            ZStack {
                Circle().stroke(color.opacity(0.17), lineWidth: 6)
                Circle().trim(from: 0, to: CGFloat(value ?? 0) / 100).stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                Text(value.map { "\($0)%" } ?? "—").font(.system(size: 18, weight: .semibold)).monospacedDigit()
            }.frame(width: 68, height: 68)
            Text(title).font(.system(size: 14)).foregroundColor(model.muted)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

struct Dashboard: View {
    @ObservedObject var model: Monitor
    @Binding var page: Int
    @Binding var pondTab: Int
    @State private var search = ""
    @State private var showSettings = false
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("菜鱼小助手").font(.system(size: 21, weight: .semibold))
                Spacer()
                Button { withAnimation(.easeInOut(duration: 0.18)) { showSettings.toggle() } } label: { Image(systemName: showSettings ? "chevron.left" : "gearshape") }
                    .help(showSettings ? "Back" : "Settings").accessibilityLabel(showSettings ? "Back" : "Settings")
                    .keyboardShortcut(",", modifiers: .command)
                Button { model.light.toggle() } label: { Image(systemName: model.light ? "moon" : "sun.max") }
                    .help("切换日间 / 深海").accessibilityLabel("切换主题").keyboardShortcut("d")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .help("退出菜鱼小助手").accessibilityLabel("退出").keyboardShortcut("q")
            }
            if showSettings {
                SettingsView(model: model)
            } else {
                Picker("功能", selection: $page) {
                    Text("电池").tag(0)
                    Text("剪贴板").tag(1)
                    Text("桌面").tag(2)
                    Text("风扇").tag(3)
                    Text("温度").tag(4)
                    Text("鱼塘").tag(5)
                }.labelsHidden().pickerStyle(.segmented)
                switch page {
                case 1: clipboard
                case 3: FanView(model: model, fan: model.fan)
                case 4: TemperatureView(model: model)
                case 5: PondView(model: model, pond: model.pond, tab: $pondTab)
                case 2:
                    ResourceCard(model: model)
                    Toggle("显示桌面卡片", isOn: $model.card)
                    Toggle("置于其他窗口上方", isOn: $model.floating).disabled(!model.card)
                    Text("拖动卡片可调整位置，松开后自动记住。磁盘显示启动盘已用比例。")
                        .foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                default: battery
                }
            }
            Spacer(minLength: 0)
        }
        .toggleStyle(.switch).font(.system(size: 14)).tint(model.mint)
        .frame(width: 356, height: page == 5 ? 500 : 424, alignment: .topLeading).padding(20)
        .foregroundColor(model.ink).background(model.background)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .onReceive(model.openPond) { page = 5; showSettings = false }
    }

    var battery: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                stat("电池健康度", model.power.health)
                stat("当前电量", model.power.charge)
                stat("循环次数", model.power.cycles)
            }.padding(.vertical, 19).background(model.surface, in: RoundedRectangle(cornerRadius: 16))
            Label(model.power.state, systemImage: "battery.75").foregroundColor(model.mint)
            Divider()
            Text("设置充电上限").font(.headline)
            HStack {
                ForEach(Charge.options, id: \.self) { target in
                    Button("\(target)%") { Charge.apply(target, model: model) }
                        .frame(maxWidth: .infinity).disabled(model.applying || model.power.charge == "—")
                }
            }
            Text(model.message.isEmpty ? "首次使用需要辅助功能权限。仅适用于支持充电上限的 Apple 芯片 Mac（macOS 26.4 起）。" : model.message)
                .foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            Button("打开系统电池设置 ↗") { NSWorkspace.shared.open(Charge.settings) }.buttonStyle(.link)
        }
    }

    func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 8) {
            Text(value).font(.system(size: 26, weight: .semibold)).monospacedDigit()
            Text(title).foregroundColor(model.muted)
        }.frame(maxWidth: .infinity)
    }

    var clipboard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("记录新复制的文本")
                Toggle("记录新复制的文本", isOn: $model.recording).labelsHidden().fixedSize()
                Spacer()
                Button("清空") { model.history = [] }.disabled(model.history.isEmpty)
            }
            Text("内存保留最近 50 条，退出清除。未标记的敏感文本也可能被记录，复制前可暂停。")
                .foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            if model.history.isEmpty {
                VStack(spacing: 12) {
                    Fish(light: model.light, paused: !model.popoverVisible)
                    Text(model.recording ? "复制一段文字，历史会出现在这里" : "开启后，只记录新复制的内容")
                }.foregroundColor(model.muted).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TextField("搜索历史 · 点击条目重新复制", text: $search).textFieldStyle(.roundedBorder)
                ScrollView {
                    LazyVStack {
                        ForEach(model.history.filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) }, id: \.self) { text in
                            HStack {
                                Button { model.copy(text) } label: {
                                    Text(text).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                Button { model.history.removeAll { $0 == text } } label: { Image(systemName: "xmark") }.accessibilityLabel("删除记录")
                            }.padding(9).background(model.surface, in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
            }
        }
    }
}

struct Fish: View {
    let light: Bool
    var paused = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let still = paused || reduce || CommandLine.arguments.contains("--check")
        TimelineView(.animation(minimumInterval: 1/24, paused: still)) { timeline in
            let time = still ? 0 : timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<6) { index in
                    Art.current.resizable().frame(width: 210, height: 55)
                        .offset(x: 4 * sin(time * .pi / 10), y: Double(index * 4 - 10) + cos(time * .pi / 10))
                }
                Art.fish.resizable().frame(width: 108, height: 68).offset(x: 2 * sin(time * .pi / 3))
                ForEach(0..<3) { index in
                    Image(systemName: "sparkle").font(.system(size: [14, 10, 8][index]))
                        .foregroundColor(Color(hex: light ? 0xED905E : 0xFFBF8E))
                        .opacity(0.76 - 0.24 * cos((time + [0, 3, 1.5][index]) * .pi / 4))
                        .offset(x: [-76, 71, -55][index], y: [-28, 13, 29][index])
                }
            }
        }.frame(width: 216, height: 90).accessibilityHidden(true).allowsHitTesting(false)
    }
}
