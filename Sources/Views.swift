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

struct Dashboard: View {
    @ObservedObject var model: Monitor
    @Binding var page: Int
    @Binding var pondTab: Int
    @State private var search = ""
    @State private var clipboardTab = 0
    @State private var snippetTitle = ""
    @State private var snippetBody = ""
    @State private var showSettings: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(model: Monitor, page: Binding<Int>, pondTab: Binding<Int>, startSettings: Bool = false) {
        _model = ObservedObject(wrappedValue: model)
        _page = page
        _pondTab = pondTab
        _showSettings = State(initialValue: startSettings)
    }

    static let baseHeight: CGFloat = 456
    static let pondHeight: CGFloat = 608
    static let hardwareHeight: CGFloat = 596
    static let fanHeight: CGFloat = 596
    static let onboardingHeight: CGFloat = 420
    /// 顶部导航由单行变两行栅格后额外占用的高度。
    static let tabExtraHeight: CGFloat = 24
    static func size(for page: Int, onboarding: Bool = false) -> NSSize {
        if onboarding { return NSSize(width: 396, height: onboardingHeight + 40) }
        let height: CGFloat
        switch page {
        case AppPage.keyboard: height = pondHeight
        case AppPage.hardware: height = hardwareHeight
        case AppPage.fan: height = fanHeight
        case AppPage.widgets: height = 560
        case AppPage.activity, AppPage.windows, AppPage.screenshot, AppPage.wifi: height = 584
        case AppPage.battery: height = 512
        case AppPage.menuBar: height = 604
        default: height = baseHeight
        }
        return NSSize(width: 396, height: height + tabExtraHeight + 40)
    }
    private var height: CGFloat {
        model.showOnboarding ? Self.onboardingHeight : Self.size(for: page).height - 40
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if model.showOnboarding {
                OnboardingView(model: model, center: model.permissions, onClose: { model.finishOnboarding() })
                    .transition(.opacity)
            } else if showSettings {
                SettingsView(model: model)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                AppTabBar(model: model, page: $page, showSettings: $showSettings)
                Group {
                    switch page {
                    case AppPage.fan: FanView(model: model)
                    case AppPage.clipboard: clipboard
                    case AppPage.widgets: WidgetCenterView(model: model)
                    case AppPage.hardware: HardwareView(model: model)
                    case AppPage.keyboard: PondView(model: model, pond: model.pond, tab: $pondTab)
                    case AppPage.activity: MacInsightsView(model: model)
                    case AppPage.windows: LabToolPage(model: model, tool: .windows)
                    case AppPage.screenshot: LabToolPage(model: model, tool: .screenshot)
                    case AppPage.wifi: LabToolPage(model: model, tool: .wifi)
                    case AppPage.menuBar: MenuBarOrganizerView(model: model)
                    default: battery
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .id(page)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 6)), removal: .opacity))
            }
        }
        .font(.system(size: 14))
        .frame(width: 356, height: height, alignment: .topLeading).padding(20)
        .foregroundColor(model.ink)
        .background { CanvasBackdrop(model: model) }
        .environment(\.colorScheme, model.light ? .light : .dark)
        .animation(reduced ? nil : .easeOut(duration: 0.18), value: page)
        .animation(reduced ? nil : .easeOut(duration: 0.2), value: showSettings)
        .animation(reduced ? nil : .easeOut(duration: 0.18), value: model.showOnboarding)
        .onChange(of: model.showOnboarding) { showing in
            if showing { showSettings = false }
        }
        .onReceive(model.openPond) { page = AppPage.keyboard; showSettings = false }
        .onReceive(model.openInsights) { page = AppPage.activity; showSettings = false }
        .onReceive(model.openClipboard) { page = AppPage.clipboard; showSettings = false }
        .onReceive(model.openLab) { page = AppPage.forLabTool(model.labTool); showSettings = false }
        .onReceive(model.$settingsRequestToken.dropFirst()) { _ in
            withAnimation(reduced ? nil : .easeInOut(duration: 0.18)) { showSettings = true }
        }
        .onReceive(model.permissions.$states) { _ in model.refreshAlertAuthorization() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous).fill(model.mint.opacity(model.light ? 0.12 : 0.15))
                if !model.showOnboarding && page == AppPage.keyboard && !showSettings {
                    Image(systemName: "keyboard").font(.system(size: 16, weight: .semibold)).foregroundColor(model.mint)
                } else { BrandFishMark(paused: !model.popoverVisible) }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(model.showOnboarding ? "新手设置" : showSettings ? "设置" : "菜鱼 Mac 小助手")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.76)
                Text(model.showOnboarding ? "逐项检测 · 按需授权" : showSettings ? "偏好、组件与数据" : "本地运行 · 数据留在本机")
                    .font(.system(size: 10)).foregroundColor(model.muted)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer()
            if model.showOnboarding {
                HeaderIconButton(model: model, icon: model.light ? "moon.stars.fill" : "sun.max.fill", help: model.light ? "切换到深海" : "切换到日间") {
                    withAnimation(reduced ? nil : .easeInOut(duration: 0.25)) { model.light.toggle() }
                }
                .keyboardShortcut("d", modifiers: .command)
                HeaderIconButton(model: model, icon: "xmark", help: "关闭新手设置") {
                    model.finishOnboarding()
                }
                .keyboardShortcut("w", modifiers: .command)
            } else {
                if !showSettings {
                    HeaderIconButton(model: model, icon: "rectangle.3.group.fill", help: "全景调度台（⌥Space）") {
                        CommandCenterController.shared.toggle()
                    }
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                }
                HeaderIconButton(model: model, icon: showSettings ? "chevron.left" : "gearshape", active: showSettings, help: showSettings ? "返回" : "设置") {
                    withAnimation(reduced ? nil : .easeInOut(duration: 0.18)) { showSettings.toggle() }
                }
                .keyboardShortcut(",", modifiers: .command)
                HeaderIconButton(model: model, icon: model.light ? "moon.stars.fill" : "sun.max.fill", help: model.light ? "切换到深海" : "切换到日间") {
                    withAnimation(reduced ? nil : .easeInOut(duration: 0.25)) { model.light.toggle() }
                }
                .keyboardShortcut("d", modifiers: .command)
                HeaderIconButton(model: model, icon: "power", help: "退出菜鱼 Mac 小助手") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }

    // MARK: 电池

    private var chargeValue: Double {
        Double(model.power.charge.replacingOccurrences(of: "%", with: "")) ?? 0
    }

    private func stateIcon(_ state: String) -> String {
        switch state {
        case "充电中": return "bolt.fill"
        case "已接电源": return "power.circle.fill"
        default: return "battery.75"
        }
    }

    private func stateTitle(_ state: String) -> String {
        switch state {
        case "充电中": return "正在补充电量"
        case "使用电池": return "使用电池供电"
        case "已接电源": return "已连接电源"
        default: return state
        }
    }

    private var battery: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 15) {
                ZStack {
                    Circle().stroke(model.muted.opacity(0.14), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: min(1, max(0, chargeValue / 100)))
                        .stroke(model.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduced ? nil : .easeOut(duration: 0.5), value: chargeValue)
                    VStack(spacing: 0) {
                        Text(model.power.charge).font(.system(size: 23, weight: .bold, design: .rounded)).monospacedDigit()
                        Text("电量").font(.system(size: 10)).foregroundColor(model.muted)
                    }
                }
                .frame(width: 88, height: 88)
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 8) {
                    StatusChip(text: model.power.state, icon: stateIcon(model.power.state), color: model.mint)
                    Text(stateTitle(model.power.state)).font(.system(size: 16, weight: .semibold, design: .rounded))
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(model.power.health).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
                            Text("健康度").font(.system(size: 10)).foregroundColor(model.muted)
                        }
                        Rectangle().fill(model.hairline).frame(width: 1, height: 24)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(model.power.cycles).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
                            Text("循环次数").font(.system(size: 10)).foregroundColor(model.muted)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            Divider().opacity(0.45)
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("电池净功率").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(model.battery.powerText).font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(model.mint).monospacedDigit()
                    Text(model.battery.watts == nil ? "功率不可用" : model.battery.flow)
                        .font(.system(size: 10)).foregroundColor(model.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text("电源适配器").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(model.battery.adapterHeadline).font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(model.battery.adapter == nil ? model.muted : model.apricot).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(model.battery.adapterSubheadline)
                        .font(.system(size: 10)).foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            }
            .caiyuCard(model, radius: 20, padding: 15)

            BatteryCareCard(model: model)

            batteryPowerCard

            VStack(alignment: .leading, spacing: 7) {
                Text("充电上限").font(.system(size: 13, weight: .semibold, design: .rounded))
                Text("仅适用于支持充电上限的 Apple 芯片 Mac（macOS 26.4 起）").font(.system(size: 10)).foregroundColor(model.muted)
            }
            HStack(spacing: 6) {
                ForEach(Charge.options, id: \.self) { target in
                    Button { Charge.apply(target, model: model) } label: {
                        Text("\(target)%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(model.surface.opacity(model.applying ? 0.5 : 0.86), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
                    }
                    .buttonStyle(CaiyuPressStyle(scale: 0.97))
                    .disabled(model.applying || model.power.charge == "—")
                    .help("设置充电上限为 \(target)%")
                    .accessibilityLabel("充电上限 \(target)%")
                }
            }
            HStack(alignment: .top, spacing: 7) {
                Image(systemName: "info.circle").font(.system(size: 10)).padding(.top, 1)
                Text(model.message.isEmpty ? "首次使用需要辅助功能权限；也可在系统设置里手动调整。" : model.message)
                    .font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(model.muted)
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(model.surface.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(model.hairline, lineWidth: 1))
            Button("打开系统电池设置 ↗") { NSWorkspace.shared.open(Charge.settings) }
                .buttonStyle(.link).font(.system(size: 12))
            batteryTip
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
        }
        .scrollIndicators(.visible)
    }

    private var batteryPowerCard: some View {
        let battery = model.battery
        let systemHealth = model.power.health
        let health = systemHealth != "—" ? systemHealth : battery.healthPercent.map { "\($0)%" } ?? "—"
        let healthValue = Double(health.replacingOccurrences(of: "%", with: ""))
        let healthFraction = (healthValue.map { min(1, max(0, $0 / 100)) }) ?? 0
        let charging = battery.isCharging
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 5) {
                Label("充电与电池寿命", systemImage: "bolt.batteryblock").font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer(minLength: 3)
                StatusChip(text: battery.flow, icon: charging ? "bolt.fill" : "battery.75", color: charging ? model.mint : model.apricot)
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("电池净功率").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(battery.powerText).font(.system(size: 19, weight: .bold, design: .rounded)).foregroundColor(model.mint).monospacedDigit()
                    Text(battery.watts == nil ? "功率不可用" : battery.watts == 0 ? "净功率 0 W" : charging ? "进入电池" : "流出电池")
                        .font(.system(size: 10)).foregroundColor(model.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(battery.estimateLabel).font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(battery.estimateText).font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundColor(model.apricot)
                        .lineLimit(1).minimumScaleFactor(0.72).monospacedDigit()
                    Text(battery.estimateSourceText).font(.system(size: 10)).foregroundColor(model.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("电池健康度").font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 4)
                    Text("\(health) · \(battery.capacityText)").font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundColor(model.mint)
                        .lineLimit(1).minimumScaleFactor(0.75)
                }
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(model.muted.opacity(0.14))
                        Capsule().fill(model.accent).frame(width: geometry.size.width * healthFraction)
                    }
                }
                .frame(height: 5)
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Label("功率怎么算", systemImage: "info.circle")
                    .font(.system(size: 10.5, weight: .semibold)).foregroundColor(model.ink.opacity(0.82))
                Text("电池净功率 = 电池电压 × 电池电流；正数表示充进电池，负数表示从电池流出。")
                Text(battery.powerExplanation)
                Text("macOS 不提供墙插实时输入功率，以上都不是整机实时耗电。")
            }
            .font(.system(size: 10.5)).foregroundColor(model.muted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(9).frame(maxWidth: .infinity, alignment: .leading)
            .background(model.mint.opacity(model.light ? 0.045 : 0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .caiyuCard(model, radius: 16, padding: 12, shadow: false)
    }

    private var batteryTip: some View {
        let tip: (icon: String, title: String, detail: String, color: Color)
        let cycles = Int(model.power.cycles) ?? 0
        let onBattery = model.power.state == "使用电池"
        if model.power.state == "充电中" {
            tip = ("bolt.batteryblock.fill", "正在充电", "日常把上限设在 80%，更利于长期电池健康。", model.mint)
        } else if chargeValue >= 90, !onBattery {
            tip = ("leaf.fill", "电量充足", "已接电源且电量已满，可以拔掉电源使用，避免长期满电存放。", model.mint)
        } else if chargeValue < 25, onBattery {
            tip = ("battery.25", "电量偏低", "建议尽快接上电源，避免电池深度放电。", model.coral)
        } else if cycles > 800 {
            tip = ("heart.fill", "循环偏高", "建议开启优化充电或把上限设为 80%。", model.apricot)
        } else if chargeValue >= 90, onBattery {
            tip = ("leaf.fill", "电量充足", "当前使用电池供电，电量健康，按习惯使用即可。", model.mint)
        } else {
            tip = ("heart.fill", "养护建议", "日常把充电上限设为 80%，减少长期满电存放。", model.mint)
        }
        return HStack(spacing: 9) {
            Image(systemName: tip.icon).font(.system(size: 12, weight: .semibold)).foregroundColor(tip.color)
                .frame(width: 28, height: 28)
                .background(tip.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(tip.title).font(.system(size: 11, weight: .semibold))
                Text(tip.detail).font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(model.surface.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(model.hairline, lineWidth: 1))
    }

    // MARK: 剪贴板

    private func matchesClip(_ text: String) -> Bool {
        guard !search.isEmpty else { return true }
        if text.localizedCaseInsensitiveContains(search) { return true }
        return (model.clipboardSources[text] ?? "").localizedCaseInsensitiveContains(search)
    }

    private var visiblePinned: [String] {
        model.pinned.filter(matchesClip)
    }

    private var visibleHistory: [String] {
        model.history.filter { !model.pinned.contains($0) && matchesClip($0) }
    }

    private var hasRecords: Bool { !model.history.isEmpty || !model.pinned.isEmpty }

    private var clipboard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "doc.on.clipboard").font(.system(size: 13, weight: .semibold)).foregroundColor(model.mint)
                    .frame(width: 28, height: 28)
                    .background(model.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("剪贴板历史").font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(model.pinned.isEmpty ? "\(model.history.count) / 50 条 · \(model.clipboardPersist ? "AES-GCM 加密落盘" : "仅保留在内存")" : "\(model.history.count) / 50 条 · 置顶 \(model.pinned.count) · \(model.clipboardPersist ? "加密落盘" : "仅内存")")
                        .font(.system(size: 10.5)).foregroundColor(model.muted).monospacedDigit()
                }
                Spacer()
                Button { model.clearHistory() } label: {
                    Label("清空", systemImage: "trash").font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundColor(hasRecords ? model.coral : model.muted.opacity(0.45))
                .disabled(!hasRecords)
            }
            HStack(spacing: 8) {
                CaiyuSwitch(model: model, label: "记录新复制的文本", isOn: $model.recording)
                VStack(alignment: .leading, spacing: 1) {
                    Text("自动记录").font(.system(size: 12, weight: .medium))
                    Text(model.recording ? "正在监听新复制的文本" : "已暂停，复制不会被记录").font(.system(size: 10)).foregroundColor(model.muted)
                }
                Spacer()
                Button {
                    model.clipboardPaused.toggle()
                } label: {
                    StatusChip(text: model.clipboardPaused ? "隐私暂停中" : "记录中",
                               icon: model.clipboardPaused ? "pause.circle.fill" : model.recording ? "checkmark.circle.fill" : "pause.fill",
                               color: model.clipboardPaused ? model.apricot : model.recording ? model.mint : model.muted)
                }
                .buttonStyle(.plain).help("临时暂停 / 恢复记录新复制的文本，不影响已有历史")
            }
            .padding(10)
            .background(model.surface.opacity(0.62), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(model.hairline, lineWidth: 1))
            Text(model.clipboardPersist
                 ? "最近 50 条 + 置顶项使用 AES-GCM 加密落盘（密钥在钥匙串）；密码管理器 / 敏感类型 / 疑似密钥自动跳过。"
                 : "仅保留在内存，退出清除。密码管理器 / 敏感类型 / 疑似密钥自动跳过；可随时暂停。")
                .font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2)
            HStack(spacing: 6) {
                CaiyuSegmented(model: model, options: [("历史", 0), ("片段", 1), ("粘贴栈 \(model.clipboardPasteStack.count)", 2)],
                               selection: $clipboardTab, compact: true, labelSize: 10.5)
            }
            if clipboardTab == 0 {
            if !hasRecords {
                VStack(spacing: 8) {
                    Fish(light: model.light, paused: !model.popoverVisible)
                    Text(model.recording ? "复制一段文字，历史会出现在这里" : "开启后，只记录新复制的内容")
                        .font(.system(size: 12, weight: .medium)).foregroundColor(model.muted)
                    HStack(spacing: 6) {
                        StatusChip(text: "只记录文本", icon: "text.alignleft", color: model.muted)
                        StatusChip(text: "退出即清除", icon: "lock", color: model.muted)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundColor(model.muted).font(.system(size: 11))
                    TextField("搜索历史 · 回车复制第一条", text: $search)
                        .textFieldStyle(.plain).font(.system(size: 12))
                        .onSubmit {
                            if let first = (visiblePinned + visibleHistory).first { model.copy(first) }
                        }
                    if !search.isEmpty {
                        Text("\(visiblePinned.count + visibleHistory.count) 条").font(.system(size: 9.5)).foregroundColor(model.muted).monospacedDigit()
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 10.5)).foregroundColor(model.muted)
                        }.buttonStyle(.plain).accessibilityLabel("清除搜索")
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(model.surface.opacity(0.8), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
                ScrollView {
                    LazyVStack(spacing: 5) {
                        if !visiblePinned.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "pin.fill").font(.system(size: 8))
                                Text("置顶").font(.system(size: 10, weight: .semibold))
                                Spacer()
                                Text("\(visiblePinned.count) 条").font(.system(size: 10)).monospacedDigit()
                            }
                            .foregroundColor(model.mint).padding(.horizontal, 2).padding(.top, 2)
                            ForEach(visiblePinned, id: \.self) { text in ClipboardRow(model: model, text: text, query: search, pinned: true) }
                        }
                        if !visiblePinned.isEmpty && !visibleHistory.isEmpty {
                            Text("最近记录").font(.system(size: 10, weight: .semibold)).foregroundColor(model.muted)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 2).padding(.top, 3)
                        }
                        ForEach(visibleHistory, id: \.self) { text in ClipboardRow(model: model, text: text, query: search, pinned: false) }
                        if visiblePinned.isEmpty && visibleHistory.isEmpty {
                            Text("没有匹配的记录").font(.system(size: 11)).foregroundColor(model.muted).padding(.top, 16)
                        }
                    }
                }
            }
            } else if clipboardTab == 1 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        TextField("片段标题", text: $snippetTitle).textFieldStyle(.plain).font(.system(size: 11))
                            .padding(.horizontal, 7).padding(.vertical, 5)
                            .background(model.surface.opacity(0.8), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(model.hairline, lineWidth: 1))
                        Button("保存片段") {
                            model.addClipboardSnippet(title: snippetTitle, body: snippetBody)
                            snippetTitle = ""; snippetBody = ""
                        }.buttonStyle(PondActionStyle(model: model, prominent: true))
                        .disabled(snippetBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    TextField("片段正文（重复使用的回复、命令或签名）", text: $snippetBody, axis: .vertical)
                        .textFieldStyle(.plain).font(.system(size: 11)).lineLimit(2...4)
                        .padding(.horizontal, 7).padding(.vertical, 5)
                        .background(model.surface.opacity(0.8), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(model.hairline, lineWidth: 1))
                    ScrollView {
                        LazyVStack(spacing: 5) {
                            ForEach(model.clipboardSnippets) { snippet in
                                HStack(spacing: 6) {
                                    Button { model.copy(snippet.body) } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(snippet.title).font(.system(size: 11.5, weight: .semibold)).lineLimit(1)
                                            Text(snippet.body.replacingOccurrences(of: "\n", with: " ")).font(.system(size: 10)).foregroundColor(model.muted).lineLimit(1)
                                        }.frame(maxWidth: .infinity, alignment: .leading)
                                    }.buttonStyle(.plain)
                                    Button { model.removeClipboardSnippet(snippet.id) } label: {
                                        Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundColor(model.muted)
                                    }.buttonStyle(.plain)
                                }
                                .padding(.horizontal, 9).padding(.vertical, 7)
                                .background(model.surface.opacity(0.78), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(model.hairline.opacity(0.6), lineWidth: 1))
                            }
                            if model.clipboardSnippets.isEmpty {
                                Text("还没有片段。保存常用回复或命令，点一下即可复制。")
                                    .font(.system(size: 11)).foregroundColor(model.muted).padding(.top, 12)
                            }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Text("粘贴栈 · \(model.clipboardPasteStack.count) 项").font(.system(size: 12, weight: .semibold))
                        Spacer(minLength: 3)
                        Button("粘贴下一项") { model.pasteNextFromStack() }
                            .buttonStyle(PondActionStyle(model: model, prominent: true))
                            .disabled(model.clipboardPasteStack.isEmpty)
                        Button("清空") { model.clipboardPasteStack = [] }
                            .buttonStyle(PondActionStyle(model: model)).disabled(model.clipboardPasteStack.isEmpty)
                    }
                    Text("在历史行点 ⊕ 加入队列；「粘贴下一项」会复制并（在已授权辅助功能时）向当前应用发送 ⌘V。")
                        .font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(Array(model.clipboardPasteStack.enumerated()), id: \.offset) { index, text in
                                HStack(spacing: 6) {
                                    Text("\(index + 1)").font(.system(size: 10, weight: .bold, design: .rounded)).foregroundColor(model.mint).frame(width: 18)
                                    Text(text.replacingOccurrences(of: "\n", with: " ")).font(.system(size: 11)).lineLimit(1)
                                    Spacer(minLength: 2)
                                    Button { model.clipboardPasteStack.remove(at: index) } label: {
                                        Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundColor(model.muted)
                                    }.buttonStyle(.plain)
                                }
                                .padding(.horizontal, 8).padding(.vertical, 6)
                                .background(model.surface.opacity(0.78), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            if model.clipboardPasteStack.isEmpty {
                                Text("粘贴栈为空：在「历史」里点 ⊕ 加入要连续粘贴的内容。")
                                    .font(.system(size: 11)).foregroundColor(model.muted).padding(.top, 12)
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

}

private struct ClipboardRow: View {
    @ObservedObject var model: Monitor
    let text: String
    let query: String
    let pinned: Bool
    @State private var hover = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var highlighted: AttributedString {
        var string = AttributedString(text)
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return string }
        var searchRange = text.startIndex..<text.endIndex
        while let found = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive], range: searchRange) {
            if let range = Range(found, in: string) {
                string[range].foregroundColor = model.mint
                string[range].font = .system(size: 12, weight: .semibold)
            }
            searchRange = found.upperBound..<text.endIndex
            if searchRange.isEmpty { break }
        }
        return string
    }

    var body: some View {
        HStack(spacing: 7) {
            Button { model.copy(text) } label: {
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: pinned ? "pin.fill" : "doc.on.doc").font(.system(size: 10)).foregroundColor(model.mint.opacity(0.85)).padding(.top, 1)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(highlighted).font(.system(size: 12)).lineLimit(2).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if let source = model.clipboardSources[text], !source.isEmpty {
                            HStack(spacing: 3) {
                                Image(systemName: "app").font(.system(size: 7.5, weight: .semibold))
                                Text(source).font(.system(size: 9, weight: .medium)).lineLimit(1)
                            }
                            .foregroundColor(model.muted)
                            .padding(.horizontal, 5).padding(.vertical, 1.5)
                            .background(model.muted.opacity(0.10), in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
            }.buttonStyle(.plain)
            Button { model.togglePin(text) } label: {
                Image(systemName: pinned ? "pin.slash" : "pin").font(.system(size: 10, weight: .medium))
                    .foregroundColor(pinned ? model.mint : hover ? model.ink.opacity(0.75) : model.muted)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).help(pinned ? "取消置顶" : "置顶").accessibilityLabel(pinned ? "取消置顶" : "置顶")
            Button { model.enqueuePasteStack(text) } label: {
                Image(systemName: "plus.circle").font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(hover ? model.mint : model.muted)
                    .frame(width: 16, height: 18).contentShape(Rectangle())
            }.buttonStyle(.plain).help("加入粘贴栈").accessibilityLabel("加入粘贴栈")
            Button { model.removeHistory(text) } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundColor(hover ? model.coral : model.muted)
                    .frame(width: 16, height: 18)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("删除记录")
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(model.surface.opacity(pinned ? 0.94 : hover ? 0.92 : 0.78), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(pinned || hover ? model.mint.opacity(pinned ? 0.25 : 0.16) : model.hairline.opacity(0.6), lineWidth: 1))
        .onHover { hover = $0 }
        .animation(reduced ? nil : .easeOut(duration: 0.12), value: hover)
    }
}

struct Fish: View {
    let light: Bool
    var paused = false
    @Environment(\.accessibilityReduceMotion) var reduce

    var body: some View {
        let still = paused || reduce || CommandLine.arguments.contains("--check")
        TimelineView(.animation(minimumInterval: 1/12, paused: still)) { timeline in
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
