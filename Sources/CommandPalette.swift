import AppKit
import SwiftUI

enum PaletteKind: String {
    case page, menuBar, clipboard, snippet, command
}

enum PaletteAction {
    case page(Int)
    case menuBar(String)
    case copy(String)
    case command(String)
}

struct PaletteItem: Identifiable, Equatable {
    var id: String
    var kind: PaletteKind
    var title: String
    var subtitle: String
    var icon: String
    var keywords: String
    var action: PaletteAction

    static func == (lhs: PaletteItem, rhs: PaletteItem) -> Bool { lhs.id == rhs.id }
}

final class PaletteModel: ObservableObject {
    @Published var query = "" { didSet { refresh() } }
    @Published var cursor = 0
    @Published var items: [PaletteItem] = []
    let monitor: Monitor
    private var all: [PaletteItem] = []

    init(monitor: Monitor) {
        self.monitor = monitor
        build()
        refresh()
    }

    private func build() {
        var list: [PaletteItem] = []
        let pages: [(Int, String, String, String, String)] = [
            (AppPage.battery, "电池与电源", "充电限制、健康趋势与电池养护计划", "battery.75", "battery power charge"),
            (AppPage.fan, "风扇", "转速、温控曲线与交直流预设", "wind", "fan rpm thermal curve"),
            (AppPage.hardware, "硬件与内核", "温度、传感器与内核信息", "cpu", "hardware sensors kernel"),
            (AppPage.keyboard, "键盘记录", "今日热力、键位与成就", "keyboard", "keyboard pond typing"),
            (AppPage.activity, "用机活动", "窗口、应用与专注回顾", "chart.bar.xaxis", "activity insights review"),
            (AppPage.clipboard, "剪贴板", "历史、置顶、片段与粘贴栈", "doc.on.clipboard", "clipboard paste history"),
            (AppPage.widgets, "桌面组件", "场景预设、自由摆放与状态胶囊", "square.grid.2x2", "widgets desktop"),
            (AppPage.windows, "窗口", "窗口列表与布局控制", "macwindow.on.rectangle", "windows layout"),
            (AppPage.screenshot, "截图工作台", "区域截图、钉住、OCR 与打码", "camera.viewfinder", "screenshot ocr capture"),
            (AppPage.wifi, "Wi‑Fi 实验室", "信号健康与诊断报告", "wifi", "wifi signal"),
            (AppPage.menuBar, "菜单栏整理", "三分区、预设、单项热键与拥挤预警", "menubar.rectangle", "menubar organizer"),
            (AppPage.settings, "设置", "全部偏好、备份与更新", "gearshape", "settings preferences"),
        ]
        for (index, page) in pages.enumerated() {
            list.append(PaletteItem(id: "page-\(page.0)", kind: .page, title: page.1, subtitle: page.2, icon: page.3,
                                    keywords: "\(page.4) 页面 打开 前往", action: .page(page.0)))
            _ = index
        }
        list.append(PaletteItem(id: "cmd-overview", kind: .command, title: "打开全景调度台", subtitle: "窗口网格 + 资源排行 · 全屏",
                                icon: "rectangle.3.group", keywords: "overview command center 全景 调度", action: .command("overview")))
        list.append(PaletteItem(id: "cmd-theme", kind: .command, title: "切换浅色 / 深海主题", subtitle: "演示两种界面风格",
                                icon: "circle.lefthalf.filled", keywords: "theme dark light 主题", action: .command("theme")))
        list.append(PaletteItem(id: "cmd-clip", kind: .command, title: monitor.clipboardPaused ? "恢复剪贴板记录" : "暂停剪贴板记录",
                                subtitle: "隐私场景下临时停止记录", icon: "pause.circle", keywords: "clipboard pause resume 剪贴板 暂停",
                                action: .command("clipboardPause")))
        list.append(PaletteItem(id: "cmd-capture", kind: .command, title: "区域截图并钉到桌面", subtitle: "与 ⌥⌘4 相同",
                                icon: "camera.viewfinder", keywords: "screenshot capture pin 截图", action: .command("capture")))
        list.append(PaletteItem(id: "cmd-organizer", kind: .command, title: monitor.menuBarOrganizerEnabled ? "关闭菜单栏图标整理" : "开启菜单栏图标整理",
                                subtitle: "隐藏 / 恢复隐藏区图标", icon: "menubar.rectangle", keywords: "menubar organizer 菜单栏 整理",
                                action: .command("toggleOrganizer")))
        list.append(PaletteItem(id: "cmd-org-collapse", kind: .command, title: "收起 / 展开菜单栏隐藏区", subtitle: "与 ⌥⌘M 相同",
                                icon: "rectangle.compress.vertical", keywords: "collapse expand menubar 收起 展开", action: .command("toggleOrganizerCollapse")))
        for scene in WidgetScenePreset.allCases {
            list.append(PaletteItem(id: "cmd-widget-\(scene.rawValue)", kind: .command, title: "桌面组件场景：\(scene.title)",
                                    subtitle: scene.detail, icon: scene.icon, keywords: "widget scene 组件 场景 预设",
                                    action: .command("widget-\(scene.rawValue)")))
        }
        list.append(PaletteItem(id: "cmd-key-snooze", kind: .command, title: "键盘记录暂停 5 分钟", subtitle: "临时暂停；时间到后按原偏好续上",
                                icon: "keyboard.badge.ellipsis", keywords: "keyboard pause snooze 暂停 键盘", action: .command("keyboardSnooze")))
        list.append(PaletteItem(id: "cmd-check-update", kind: .command, title: "打开 GitHub 最新发布", subtitle: "手动检查新版安装包",
                                icon: "arrow.down.circle", keywords: "update release 更新 版本", action: .command("update")))
        list.append(PaletteItem(id: "cmd-export", kind: .command, title: "打开设置备份与诊断", subtitle: "设置导入导出、诊断包与更新检查",
                                icon: "shippingbox", keywords: "backup diagnostics export 备份 诊断", action: .command("settingsBackup")))
        let apps = monitor.menuBarOrderedApps.filter { !$0.isUnreadable }
        for item in apps {
            list.append(PaletteItem(id: "mb-\(item.bundleIdentifier)", kind: .menuBar, title: item.name,
                                    subtitle: "打开菜单栏图标 · \(item.bundleIdentifier)", icon: "menubar.arrow.up.rectangle",
                                    keywords: "menubar icon 菜单栏 \(item.bundleIdentifier)",
                                    action: .menuBar(item.bundleIdentifier)))
        }
        for text in monitor.history.prefix(6) where !text.isEmpty {
            let line = text.replacingOccurrences(of: "\n", with: " ")
            list.append(PaletteItem(id: "clip-\(text.hashValue)", kind: .clipboard, title: String(line.prefix(54)),
                                    subtitle: "复制到剪贴板 · \(monitor.clipboardSources[text] ?? "未知来源")", icon: "doc.on.clipboard",
                                    keywords: "clipboard 剪贴板 历史 复制", action: .copy(text)))
        }
        for snippet in monitor.clipboardSnippets.prefix(4) {
            list.append(PaletteItem(id: "snip-\(snippet.id.uuidString)", kind: .snippet, title: snippet.title,
                                    subtitle: "代码片段 · 复制全文", icon: "text.badge.plus",
                                    keywords: "snippet 片段 \(snippet.body.prefix(24))", action: .copy(snippet.body)))
        }
        all = list
    }

    func rebuild() {
        build()
        refresh()
    }

    func refresh() {
        let tokens = query.lowercased().split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        if tokens.isEmpty {
            items = all
        } else {
            items = all.filter { item in
                let haystack = (item.title + " " + item.subtitle + " " + item.keywords).lowercased()
                return tokens.allSatisfy { haystack.contains($0) }
            }
        }
        cursor = min(max(0, cursor), max(0, items.count - 1))
    }

    func move(_ delta: Int) {
        guard !items.isEmpty else { return }
        cursor = min(max(0, cursor + delta), items.count - 1)
    }

    var current: PaletteItem? {
        items.indices.contains(cursor) ? items[cursor] : nil
    }
}

final class CommandPaletteController {
    static let shared = CommandPaletteController()
    private var panel: NSPanel?
    private var model: PaletteModel?
    private var monitor: Monitor?
    private var organizer: MenuBarOrganizerController?
    private var keyMonitor: Any?
    var onOpenPage: ((Int) -> Void)?

    func configure(model: Monitor, organizer: MenuBarOrganizerController?) {
        self.monitor = model
        self.organizer = organizer
        model.openMenuBarMenuItem = { [weak organizer] bundle in organizer?.openMenuItem(bundle) }
    }

    func toggle() {
        if let panel, panel.isVisible { close(); return }
        show()
    }

    func show() {
        guard let model = monitor, let monitor = self.monitor else { return }
        let palette = PaletteModel(monitor: model)
        self.model = palette
        if let existing = panel {
            existing.orderOut(nil)
        }
        let size = NSSize(width: 610, height: 460)
        let origin = centeredOrigin(size)
        let newPanel = PalettePanel(contentRect: NSRect(origin: origin, size: size),
                                    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        newPanel.level = .floating
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        newPanel.hidesOnDeactivate = false
        newPanel.onCancel = { [weak self] in self?.close() }
        newPanel.contentView = NSHostingView(rootView: CommandPaletteView(model: palette, onRun: { [weak self] item in
            self?.perform(item)
        }, onCancel: { [weak self] in self?.close() }))
        panel = newPanel
        NSApp.activate(ignoringOtherApps: true)
        newPanel.makeKeyAndOrderFront(nil)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let panel = self.panel, panel.isKeyWindow else { return event }
            switch event.keyCode {
            case 53:
                self.close()
                return nil
            case 125, 126:
                palette.move(event.keyCode == 125 ? 1 : -1)
                return nil
            case 36, 76:
                if let item = palette.current { self.perform(item) }
                return nil
            default:
                return event
            }
        }
        _ = monitor
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
        model = nil
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    private func centeredOrigin(_ size: NSSize) -> NSPoint {
        let frame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2 + 40)
    }

    private func perform(_ item: PaletteItem) {
        guard let monitor = monitor else { return }
        close()
        switch item.action {
        case .page(let page):
            onOpenPage?(page)
        case .menuBar(let bundle):
            organizer?.openMenuItem(bundle)
        case .copy(let text):
            monitor.copyWithoutHistory(text)
            monitor.message = "已复制：\(text.replacingOccurrences(of: "\n", with: " ").prefix(24))"
        case .command(let command):
            switch command {
            case "overview":
                DispatchQueue.main.async { CommandCenterController.shared.show() }
            case "theme":
                monitor.light.toggle()
            case "clipboardPause":
                monitor.clipboardPaused.toggle()
            case "capture":
                DispatchQueue.main.async { ScreenshotLabModel.shared.captureRegionAndPin() }
            case "toggleOrganizer":
                monitor.setMenuBarOrganizer(!monitor.menuBarOrganizerEnabled)
            case "toggleOrganizerCollapse":
                monitor.toggleMenuBarOrganizerCollapsedAction()
            case "keyboardSnooze":
                monitor.pond.snooze(minutes: 5)
                monitor.message = "键盘记录已暂停 5 分钟。"
            case "update":
                if let url = URL(string: "https://github.com/cykx-ok/caiyu-mac/releases/latest") { NSWorkspace.shared.open(url) }
            case "settingsBackup":
                onOpenPage?(AppPage.settings)
            case let value where value.hasPrefix("widget-"):
                if let scene = WidgetScenePreset(rawValue: String(value.dropFirst("widget-".count))) {
                    monitor.applyWidgetScene(scene)
                    monitor.message = "已应用组件场景：\(scene.title)"
                }
            default:
                break
            }
        }
    }
}

final class PalettePanel: NSPanel {
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func resignKey() {
        super.resignKey()
        onCancel?()
    }
    override func cancelOperation(_ sender: Any?) { onCancel?() }
}

struct CommandPaletteView: View {
    @ObservedObject var model: PaletteModel
    let onRun: (PaletteItem) -> Void
    let onCancel: () -> Void
    @ObservedObject private var monitor: Monitor
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    init(model: PaletteModel, onRun: @escaping (PaletteItem) -> Void, onCancel: @escaping () -> Void) {
        self.model = model
        self.onRun = onRun
        self.onCancel = onCancel
        _monitor = ObservedObject(wrappedValue: model.monitor)
    }

    private var grouped: [(kind: PaletteKind, title: String, items: [PaletteItem])] {
        let kinds: [(PaletteKind, String)] = [(.page, "页面"), (.command, "命令"), (.menuBar, "菜单栏图标"), (.clipboard, "剪贴板"), (.snippet, "代码片段")]
        return kinds.compactMap { kind, title in
            let list = model.items.filter { $0.kind == kind }
            return list.isEmpty ? nil : (kind, title, list)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "command").font(.system(size: 13, weight: .bold)).foregroundColor(monitor.mint)
                TextField("搜索页面、命令、菜单栏图标、剪贴板…", text: $model.query)
                    .textFieldStyle(.plain).font(.system(size: 15, weight: .medium))
                    .focused($focused)
                    .accessibilityLabel("命令面板搜索")
                Text("\(model.items.count)")
                    .font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundColor(monitor.muted)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(monitor.muted.opacity(0.12), in: Capsule())
                Text("esc").font(.system(size: 9.5, weight: .semibold, design: .rounded)).foregroundColor(monitor.muted)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(monitor.hairline, lineWidth: 1))
            }
            .padding(.horizontal, 15).padding(.vertical, 12)
            Divider().opacity(0.5)
            if model.items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 22)).foregroundColor(monitor.muted.opacity(0.7))
                    Text("没有匹配结果").font(.system(size: 13, weight: .semibold))
                    Text("试试更短的关键词，或输入「截图」「风扇」「主题」。").font(.system(size: 11)).foregroundColor(monitor.muted)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 1) {
                            ForEach(grouped, id: \.title) { group in
                                Text(group.title).font(.system(size: 9.5, weight: .bold)).foregroundColor(monitor.muted)
                                    .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 2)
                                ForEach(group.items) { item in
                                    let index = model.items.firstIndex(of: item) ?? -1
                                    PaletteRow(model: model, item: item, selected: index == model.cursor) { onRun(item) }
                                        .id(item.id)
                                        .onHover { inside in if inside { model.cursor = index } }
                                }
                            }
                        }
                        .padding(.horizontal, 7).padding(.bottom, 8)
                    }
                    .onChange(of: model.cursor) { _ in
                        if let current = model.current {
                            withAnimation(reduced ? nil : .easeOut(duration: 0.12)) { proxy.scrollTo(current.id, anchor: .center) }
                        }
                    }
                }
            }
            Divider().opacity(0.5)
            HStack(spacing: 12) {
                keyHint("↑↓", "选择")
                keyHint("↵", "执行")
                keyHint("esc", "关闭")
                Spacer(minLength: 0)
                Text("只在本机搜索 · 不上传查询").font(.system(size: 9.5)).foregroundColor(monitor.muted)
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
        }
        .frame(width: 610, height: 460)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(monitor.light ? Color(nsColor: NSColor(calibratedWhite: 0.985, alpha: 0.98)) : Color(nsColor: NSColor(calibratedRed: 0.055, green: 0.115, blue: 0.135, alpha: 0.98)))
        )
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(monitor.hairline, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onAppear { DispatchQueue.main.async { focused = true } }
        .onChange(of: monitor.menuBarOrganizerApps) { _ in model.rebuild() }
        .onChange(of: monitor.history.count) { _ in model.rebuild() }
        .onChange(of: monitor.clipboardSnippets) { _ in model.rebuild() }
    }

    private func keyHint(_ key: String, _ title: String) -> some View {
        HStack(spacing: 4) {
            Text(key).font(.system(size: 9.5, weight: .semibold, design: .rounded)).foregroundColor(monitor.ink)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .background(monitor.muted.opacity(0.10), in: RoundedRectangle(cornerRadius: 4))
            Text(title).font(.system(size: 9.5)).foregroundColor(monitor.muted)
        }
    }
}

private struct PaletteRow: View {
    @ObservedObject var model: PaletteModel
    @ObservedObject private var monitor: Monitor
    let item: PaletteItem
    let selected: Bool
    let action: () -> Void

    init(model: PaletteModel, item: PaletteItem, selected: Bool, action: @escaping () -> Void) {
        self.model = model
        self.item = item
        self.selected = selected
        self.action = action
        _monitor = ObservedObject(wrappedValue: model.monitor)
    }

    private var kindLabel: String {
        switch item.kind {
        case .page: return "页面"
        case .menuBar: return "菜单栏"
        case .clipboard: return "剪贴板"
        case .snippet: return "片段"
        case .command: return "命令"
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: item.icon).font(.system(size: 12, weight: .semibold))
                    .foregroundColor(selected ? monitor.mint : monitor.muted)
                    .frame(width: 26, height: 26)
                    .background((selected ? monitor.mint : monitor.muted).opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title).font(.system(size: 12.5, weight: selected ? .semibold : .medium)).foregroundColor(monitor.ink).lineLimit(1)
                    Text(item.subtitle).font(.system(size: 10)).foregroundColor(monitor.muted).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(kindLabel).font(.system(size: 9, weight: .semibold)).foregroundColor(selected ? monitor.mint : monitor.muted)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background((selected ? monitor.mint : monitor.muted).opacity(0.10), in: Capsule())
                if selected {
                    Image(systemName: "return").font(.system(size: 9, weight: .bold)).foregroundColor(monitor.mint)
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(selected ? monitor.mint.opacity(monitor.light ? 0.12 : 0.16) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
