import SwiftUI
import Combine

/// Fixed status-item geometry. Variable-width status items shift every time the
/// live network title changes; keeping the slot length constant stops the menu
/// bar from jittering while rates update.
enum StatusBarLayout {
    static let iconLength: CGFloat = 30
    static let networkLength: CGFloat = 118
    static let maxSampleTitle = "↓999M/s ↑999M/s"

    static func titleFits(_ title: String, font: NSFont) -> Bool {
        let width = (title as NSString).size(withAttributes: [.font: font]).width
        return width + 10 <= networkLength
    }
}

@main
struct CaiyuApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    var body: some Scene { Settings { EmptyView() } }
}

final class Delegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, WidgetPanelMoveHandler {
    let model = Monitor()
    let popup = NSPopover()
    lazy var status = NSStatusBar.system.statusItem(withLength: StatusBarLayout.iconLength)
    var pondPreviewWindow: NSWindow?
    var widgetPanels: [WidgetKind: WidgetPanel] = [:]
    var placingWidgets = false
    private var snapWork: [WidgetKind: DispatchWorkItem] = [:]
    private var pageObserver: AnyCancellable?

    static let pondHeight: CGFloat = Dashboard.pondHeight
    static let baseHeight: CGFloat = Dashboard.baseHeight

    @MainActor func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--check") {
            if CommandLine.arguments.contains("--menu-only") {
                checkStatusMenu()
                exit(0)
            }
            Diagnostics.run()
            exit(0)
        }
        if CommandLine.arguments.contains("--pond-check") {
            PondWorkstationCheck.run()
            exit(0)
        }
        if CommandLine.arguments.contains("--pond-snapshots") {
            do {
                try PondSnapshotAudit.run()
                exit(0)
            } catch {
                FileHandle.standardError.write(Data("Pond snapshot failed: \(error)\n".utf8))
                exit(1)
            }
        }
        if CommandLine.arguments.contains("--pond-desktop-check") {
            pondPreviewWindow = PondWorkstationPreview.open(model: model)
            configurePopover()
            model.revealTodayHeatmap = { [weak self] in self?.openTodayHeatmap() }
            installWidgetCallbacks()
            syncWidgets()
            launchDesktopAudit()
            return
        }
        if PondWorkstationPreview.requested {
            pondPreviewWindow = PondWorkstationPreview.open(model: model)
            return
        }
        let button = status.button
        button?.image = Self.menuFish
        button?.imagePosition = .imageOnly
        button?.toolTip = "菜鱼 Mac 小助手 · 电池 / 硬件 / 键盘记录 / 活动 / 组件 / 剪贴板 / 实验室"
        button?.target = self
        button?.action = #selector(toggle)
        _ = button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        configurePopover()
        model.revealTodayHeatmap = { [weak self] in self?.openTodayHeatmap() }
        model.updateStatusItem = { [weak self] in self?.updateStatusItem() }
        installWidgetCallbacks()
        model.start()
        syncWidgets()
        if CommandLine.arguments.contains("--demo") {
            model.pond.preview(PondLog.sample())
        } else {
            model.pond.resume()
        }
        pageObserver = model.$page.combineLatest(model.$showOnboarding)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.resize(self.model.page)
            }
        updateStatusItem()
        if model.pond.isPreview {
            if CommandLine.arguments.contains("--demo") { runDemo() }
        } else if CommandLine.arguments.contains("--open-insights") {
            model.navigateToInsights()
            openWindowSoon(pond: false)
        } else if CommandLine.arguments.contains("--open-onboarding") {
            model.beginOnboarding()
            openWindowSoon(pond: false)
        } else if !UserDefaults.standard.bool(forKey: PermissionCenter.firstRunKey) {
            UserDefaults.standard.set(true, forKey: PermissionCenter.firstRunKey)
            UserDefaults.standard.set(true, forKey: "introduced")
            model.beginOnboarding()
            openWindowSoon(pond: false)
        } else if !UserDefaults.standard.bool(forKey: "introduced") {
            UserDefaults.standard.set(true, forKey: "introduced")
            openWindowSoon(pond: false)
        } else if CommandLine.arguments.contains("--open-window") {
            openWindowSoon(pond: true)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(keepVisible), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    private func configurePopover() {
        popup.behavior = .transient
        popup.delegate = self
        let root = Dashboard(model: model, page: Binding(get: { self.model.page }, set: { self.model.page = $0 }),
                             pondTab: Binding(get: { self.model.pondTab }, set: { self.model.pondTab = $0 }))
        popup.contentViewController = NSHostingController(rootView: root)
    }

    @MainActor private func launchDesktopAudit() {
        Task { @MainActor in
            do {
                guard let panel = widgetPanels[.resources], let owner = pondPreviewWindow,
                      let anchor = status.button else { throw PondUIAudit.Failure(message: "Desktop fixture did not create its windows.") }
                anchor.image = NSImage(systemSymbolName: "testtube.2", accessibilityDescription: "菜鱼工作台自检")
                panel.level = .floating
                panel.orderFrontRegardless()
                owner.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
                try await PondUIAudit.desktop(in: panel, owner: owner, model: model, popup: popup, reopen: openTodayHeatmap)
                exit(0)
            } catch {
                FileHandle.standardError.write(Data("Pond desktop audit: \(error.localizedDescription)\n".utf8))
                exit(1)
            }
        }
    }

    /// `--demo`：用模拟数据在固定位置的独立窗口里轮播各个页面、日落切换与键盘记录子视图，供录屏；退出应用即结束。
    private func runDemo() {
        PondSnapshotAudit.loadInsights(into: model, date: model.activityDate)
        for panel in widgetPanels.values { panel.orderOut(nil) }
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width: CGFloat = 396
        let x = visible.maxX - width - 28
        let top = visible.maxY - 24
        let window = NSWindow(contentRect: NSRect(x: x, y: top - 496, width: width, height: 496), styleMask: [.borderless], backing: .buffered, defer: false)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary]
        window.contentView = NSHostingView(rootView: Dashboard(model: model, page: Binding(get: { self.model.page }, set: { self.model.page = $0 }), pondTab: Binding(get: { self.model.pondTab }, set: { self.model.pondTab = $0 }))
            .clipShape(RoundedRectangle(cornerRadius: 18)))
        window.orderFrontRegardless()
        model.history = [
            "https://github.com/cykx-ok/caiyu-mac/releases/latest",
            "菜鱼 Mac 小助手：硬件、键盘记录、活动统计与桌面组件。",
            "今天下午三点评审会，记得带上最新截图。",
        ]
        model.pinned = ["swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu"]
        model.fan.preview = FanReading(actual: 1209, minimum: 1199, maximum: 7199, mode: 0, target: 0, count: 1, override: nil)
        model.fan.previewHistory = [1150, 1172, 1166, 1188, 1175, 1196, 1192, 1209]
        model.fan.refresh()

        let sequence: [(page: Int, tab: Int, light: Bool)] = [
            (AppPage.battery, 0, true), (AppPage.hardware, 0, true), (AppPage.hardware, 3, true),
            (AppPage.keyboard, 0, true), (AppPage.keyboard, 1, true), (AppPage.keyboard, 2, false),
            (AppPage.keyboard, 3, false), (AppPage.keyboard, 4, false), (AppPage.activity, 0, false),
            (AppPage.widgets, 0, false), (AppPage.lab, 0, false), (AppPage.clipboard, 0, false),
        ]
        func show(_ shot: (page: Int, tab: Int, light: Bool)) {
            model.light = shot.light
            model.page = shot.page
            model.pondTab = shot.tab
            let height = Dashboard.size(for: shot.page).height
            window.setFrame(NSRect(x: x, y: top - height, width: width, height: height), display: true)
        }
        show(sequence[0])
        var tick = 0
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            guard self != nil else { timer.invalidate(); return }
            tick += 1
            show(sequence[tick % sequence.count])
        }
    }

    /// 状态栏按钮在首个运行循环后才完成布局，稍等再弹出；`--open-window` 直接进键盘记录。
    private func openWindowSoon(pond: Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self else { return }
            if pond { self.model.page = AppPage.keyboard }
            NSApp.activate(ignoringOtherApps: true)
            self.toggle()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !model.pond.isPreview else { return }
        model.flushActivity()
        model.pond.save()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        pondPreviewWindow != nil
    }

    func popoverDidShow(_ notification: Notification) { model.popoverVisible = true }

    func popoverDidClose(_ notification: Notification) { model.popoverVisible = false }

    func applicationDidBecomeActive(_ notification: Notification) { dismissSettings() }

    /// 激活菜单栏应用时 SwiftUI 会顺手打开空的 Settings 场景，这里把它关掉。
    private func dismissSettings() {
        for window in NSApp.windows where window.isVisible && (window.identifier?.rawValue.contains("SwiftUI_Settings") == true) {
            window.close()
        }
    }

    func resize(_ page: Int) {
        guard popup.contentViewController != nil else { return }
        popup.contentSize = Dashboard.size(for: page, onboarding: model.showOnboarding)
    }

    @objc func toggle() {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showStatusMenu()
            return
        }
        togglePopup()
    }

    private func togglePopup() {
        guard let button = status.button else { return }
        if popup.isShown { popup.performClose(nil); return }
        model.refreshPower()
        NSApp.activate(ignoringOtherApps: true)
        dismissSettings()
        resize(model.page)
        popup.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    /// 右键菜单：不开面板也能快速开关桌面小组件。
    private func showStatusMenu() {
        guard let button = status.button else { return }
        makeStatusMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 2), in: button)
    }

    private func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(menuItem("打开菜鱼 Mac 小助手", #selector(openFromMenu), key: "o"))
        menu.addItem(menuItem("新手设置与权限…", #selector(openOnboardingFromMenu), key: "g"))
        menu.addItem(.separator())
        menu.addItem(menuItem("剪贴板历史", #selector(openClipboardFromMenu), key: "b"))
        menu.addItem(menuItem("键盘记录", #selector(openPondFromMenu), key: "p"))
        menu.addItem(menuItem("今日键盘热力图", #selector(openTodayHeatmap), key: "h"))
        menu.addItem(menuItem("硬件与内核", #selector(openHardwareFromMenu), key: "e"))
        menu.addItem(menuItem("今日用机与开屏", #selector(openInsightsFromMenu), key: "u"))
        menu.addItem(menuItem("应用使用排行", #selector(openAppsFromMenu), key: "a"))
        menu.addItem(menuItem("网络波动与流量", #selector(openNetworkFromMenu), key: "n"))
        menu.addItem(menuItem("实验室", #selector(openLabFromMenu), key: "l"))
        menu.addItem(menuItem("窗口标签管理", #selector(openWindowLabFromMenu), key: "w"))
        menu.addItem(.separator())
        menu.addItem(widgetItem("菜单栏显示实时网速", on: model.menuBarNetwork, action: #selector(toggleNetworkMenuFromMenu)))
        menu.addItem(.separator())
        for (index, kind) in WidgetKind.allCases.enumerated() {
            let item = widgetItem(kind.title, on: model.isWidgetOn(kind), action: #selector(toggleWidgetFromMenu(_:)))
            item.tag = index
            menu.addItem(item)
        }
        let core: [WidgetKind] = [.resources, .network, .battery, .screen, .clock]
        let allWidgets = core.allSatisfy { model.isWidgetOn($0) }
        menu.addItem(menuItem(allWidgets ? "收起全部桌面小组件" : "显示全部桌面小组件", #selector(toggleAllWidgetsFromMenu), key: ""))
        menu.addItem(menuItem("重置桌面小组件位置", #selector(resetWidgetsFromMenu), key: ""))
        menu.addItem(.separator())
        menu.addItem(widgetItem("置于其他窗口上方", on: model.floating, action: #selector(toggleFloatingFromMenu)))
        menu.addItem(.separator())
        menu.addItem(menuItem("退出菜鱼 Mac 小助手", #selector(quitFromMenu), key: "q"))
        return menu
    }

    /// Drive the actual menu actions on an isolated status item, without global input or user preferences.
    @MainActor private func checkStatusMenu() {
        precondition(model.pond.isPreview && !model.menuBarNetwork)
        configurePopover()
        defer {
            popup.performClose(nil)
            NSStatusBar.system.removeStatusItem(status)
        }
        guard let button = status.button else { preconditionFailure("Missing status bar button") }
        model.updateStatusItem = { [weak self] in self?.updateStatusItem() }
        updateStatusItem()
        precondition(status.length == StatusBarLayout.iconLength)
        precondition(button.title.isEmpty && button.image?.isTemplate == true)
        precondition(button.image?.size == NSSize(width: 18, height: 18))
        func choose(_ name: String) {
            let menu = makeStatusMenu()
            let index = menu.indexOfItem(withTitle: name)
            precondition(index >= 0)
            menu.performActionForItem(at: index)
            RunLoop.current.run(until: Date().addingTimeInterval(0.12))
        }
        choose("菜单栏显示实时网速")
        precondition(status.length == StatusBarLayout.networkLength && button.alignment == .left)
        precondition(button.title == "采样中" && button.image == nil)
        precondition(StatusBarLayout.titleFits(StatusBarLayout.maxSampleTitle, font: button.font ?? .monospacedDigitSystemFont(ofSize: 11, weight: .medium)))
        PondSnapshotAudit.loadInsights(into: model, date: model.activityDate)
        updateStatusItem()
        precondition(status.length == StatusBarLayout.networkLength)
        precondition(button.title.contains("↓") && button.title.contains("↑"))
        precondition(StatusBarLayout.titleFits(button.title, font: button.font ?? .monospacedDigitSystemFont(ofSize: 11, weight: .medium)))
        choose("菜单栏显示实时网速")
        precondition(status.length == StatusBarLayout.iconLength && button.image?.isTemplate == true && button.title.isEmpty)
        for (name, tab) in [("应用使用排行", InsightTab.apps), ("网络波动与流量", .network), ("今日用机与开屏", .today)] {
            choose(name)
            precondition(popup.isShown && model.page == AppPage.activity && model.insightTab == tab)
        }
        choose("新手设置与权限…")
        precondition(popup.isShown && model.showOnboarding && model.permissions.step == 0)
        choose("剪贴板历史")
        precondition(model.page == AppPage.clipboard && !model.showOnboarding)
        choose("硬件与内核")
        precondition(popup.isShown && model.page == AppPage.hardware && model.hardwareTab == .kernel)
        choose("实验室")
        precondition(popup.isShown && model.page == AppPage.lab)
        choose("系统资源")
        precondition(!model.isWidgetOn(.resources))
        choose("系统资源")
        precondition(model.isWidgetOn(.resources))
        print("Menu passed: stable status length, template → sampling → rates → template, popover, onboarding/settings, apps/network/today/hardware/lab, widgets and clipboard")
    }

    private func menuItem(_ title: String, _ action: Selector, key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func widgetItem(_ title: String, on: Bool, action: Selector) -> NSMenuItem {
        let item = menuItem(title, action, key: "")
        item.state = on ? .on : .off
        return item
    }

    @objc private func openFromMenu() { if !popup.isShown { togglePopup() } }

    @objc private func openOnboardingFromMenu() {
        model.beginOnboarding()
        if !popup.isShown { togglePopup() }
    }

    @objc private func openClipboardFromMenu() {
        model.showOnboarding = false
        model.page = AppPage.clipboard
        model.openClipboard.send(())
        if !popup.isShown { togglePopup() }
    }

    @objc private func openPondFromMenu() {
        model.navigateToPond(todayHeatmap: false)
        if !popup.isShown { togglePopup() }
    }

    @objc private func openTodayHeatmap() {
        model.navigateToPond(todayHeatmap: true)
        if !popup.isShown { togglePopup() }
    }

    @objc private func openHardwareFromMenu() {
        model.navigateToHardware(.kernel)
        if !popup.isShown { togglePopup() }
    }

    @objc private func openInsightsFromMenu() {
        model.navigateToInsights()
        if !popup.isShown { togglePopup() }
    }

    @objc private func toggleNetworkMenuFromMenu() { model.menuBarNetwork.toggle() }

    @objc private func openAppsFromMenu() {
        model.navigateToInsights(.apps)
        if !popup.isShown { togglePopup() }
    }

    @objc private func openNetworkFromMenu() {
        model.navigateToInsights(.network)
        if !popup.isShown { togglePopup() }
    }

    @objc private func openLabFromMenu() {
        model.navigateToLab(.wifi)
        if !popup.isShown { togglePopup() }
    }

    @objc private func openWindowLabFromMenu() {
        model.navigateToLab(.windows)
        if !popup.isShown { togglePopup() }
    }

    private static let menuFish: NSImage? = {
        guard let url = Bundle.main.url(forResource: "MenuFish", withExtension: "png"),
              let image = NSImage(contentsOf: url) else {
            return NSImage(systemSymbolName: "fish", accessibilityDescription: "菜鱼 Mac 小助手")
        }
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        image.accessibilityDescription = "菜鱼 Mac 小助手"
        return image
    }()

    private func updateStatusItem() {
        guard let button = status.button else { return }
        if model.menuBarNetwork {
            status.length = StatusBarLayout.networkLength
            button.image = nil
            button.imagePosition = .noImage
            button.alignment = .left
            button.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            button.title = model.networkMenuTitle
            button.toolTip = "菜鱼 · \(model.networkConnection.title) · \(button.title)\n右键查看网络波动与流量"
        } else {
            status.length = StatusBarLayout.iconLength
            button.image = Self.menuFish
            button.imagePosition = .imageOnly
            button.alignment = .center
            button.title = ""
            button.toolTip = "菜鱼 Mac 小助手 · 电池 / 硬件 / 键盘记录 / 活动 / 组件 / 剪贴板 / 实验室"
        }
    }

    @objc private func toggleWidgetFromMenu(_ sender: NSMenuItem) {
        let kinds = WidgetKind.allCases
        guard sender.tag >= 0, sender.tag < kinds.count else { return }
        let kind = kinds[sender.tag]
        model.setWidget(kind, !model.isWidgetOn(kind))
    }

    @objc private func toggleAllWidgetsFromMenu() {
        let core: [WidgetKind] = [.resources, .network, .battery, .screen, .clock]
        var updated = model.widgets
        if core.allSatisfy({ model.isWidgetOn($0) }) {
            updated.enabled = []
        } else {
            for kind in core { updated.enabled.insert(kind) }
        }
        model.widgets = updated
    }

    @objc private func resetWidgetsFromMenu() { resetWidgetPositions() }
    @objc private func toggleFloatingFromMenu() { model.floating.toggle() }
    @objc private func quitFromMenu() { NSApp.terminate(nil) }

    private func widgetLevel() -> NSWindow.Level {
        model.floating ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    func installWidgetCallbacks() {
        model.syncWidgets = { [weak self] in self?.syncWidgets() }
        model.resetWidgets = { [weak self] in self?.resetWidgetPositions() }
        model.resetWidget = { [weak self] kind in self?.resetWidget(kind) }
    }

    func syncWidgets() {
        for kind in WidgetKind.allCases { updateWidget(kind) }
        keepVisible()
    }

    @ViewBuilder private func widgetContent(for kind: WidgetKind) -> some View {
        WidgetPreviewCard(model: model, kind: kind)
            .overlay(WidgetDragSurface(onEnd: { [weak self] in self?.finishWidgetDrag(kind) }))
    }

    private func updateWidget(_ kind: WidgetKind) {
        guard model.isWidgetOn(kind) else {
            widgetPanels[kind]?.orderOut(nil)
            return
        }
        if let existing = widgetPanels[kind] {
            existing.level = widgetLevel()
            keepWidgetVisible(kind, panel: existing)
            existing.orderFrontRegardless()
            return
        }
        let panel = WidgetPanel(kind: kind)
        panel.moveHandler = self
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.level = widgetLevel()
        panel.contentView = NSHostingView(rootView: widgetContent(for: kind))
        widgetPanels[kind] = panel
        placeWidget(panel, useStored: true)
        panel.orderFrontRegardless()
    }

    private func placeWidget(_ panel: WidgetPanel, useStored: Bool) {
        let screens = NSScreen.screens.map(\.visibleFrame)
        let stored = useStored && !model.pond.isPreview ? WidgetStore.storedFrame(for: panel.kind, defaults: .standard) : nil
        let target = WidgetLayout.restoredFrame(stored: stored, for: panel.kind, screens: screens)
        placingWidgets = true
        panel.setFrame(target, display: true)
        placingWidgets = false
        if useStored && !model.pond.isPreview { WidgetStore.saveFrame(target, for: panel.kind, defaults: .standard) }
    }

    private func keepWidgetVisible(_ kind: WidgetKind, panel: WidgetPanel) {
        let screens = NSScreen.screens.map(\.visibleFrame)
        let visible = screens.contains { screen in
            let intersection = screen.intersection(panel.frame)
            return !intersection.isNull && intersection.width >= 60 && intersection.height >= 30
        }
        if !visible {
            placingWidgets = true
            panel.setFrame(WidgetLayout.restoredFrame(stored: nil, for: kind, screens: screens), display: true)
            placingWidgets = false
        }
    }

    private func finishWidgetDrag(_ kind: WidgetKind) {
        guard let panel = widgetPanels[kind], !placingWidgets else { return }
        snapAndSave(panel)
    }

    private func snapAndSave(_ panel: WidgetPanel) {
        let screens = NSScreen.screens.map(\.visibleFrame)
        guard let screen = WidgetLayout.screen(for: panel.frame, screens: screens) else { return }
        let snapped = WidgetLayout.snap(panel.frame, into: screen)
        if snapped != panel.frame {
            placingWidgets = true
            panel.setFrame(snapped, display: true)
            placingWidgets = false
        }
        if !model.pond.isPreview { WidgetStore.saveFrame(panel.frame, for: panel.kind, defaults: .standard) }
    }

    func panelDidMove(_ panel: WidgetPanel) {
        guard !placingWidgets, panel.isVisible, NSEvent.pressedMouseButtons & 1 == 0 else { return }
        snapAndSave(panel)
    }

    @objc func keepVisible() {
        for (kind, panel) in widgetPanels where model.isWidgetOn(kind) && panel.isVisible {
            keepWidgetVisible(kind, panel: panel)
        }
    }

    func resetWidget(_ kind: WidgetKind) {
        if !model.pond.isPreview { WidgetStore.resetFrame(for: kind, in: .standard) }
        guard let panel = widgetPanels[kind], let screen = NSScreen.main?.visibleFrame ?? NSScreen.screens.first?.visibleFrame else { return }
        let target = WidgetLayout.defaultFrame(for: kind, in: screen)
        placingWidgets = true
        panel.setFrame(target, display: true)
        placingWidgets = false
        if !model.pond.isPreview { WidgetStore.saveFrame(target, for: kind, defaults: .standard) }
    }

    func resetWidgetPositions() {
        if !model.pond.isPreview { WidgetStore.resetFrames(in: .standard) }
        guard let screen = NSScreen.main?.visibleFrame ?? NSScreen.screens.first?.visibleFrame else { return }
        for (kind, panel) in widgetPanels {
            placingWidgets = true
            panel.setFrame(WidgetLayout.defaultFrame(for: kind, in: screen), display: true)
            placingWidgets = false
            if !model.pond.isPreview, model.isWidgetOn(kind) {
                WidgetStore.saveFrame(panel.frame, for: kind, defaults: .standard)
            }
        }
    }

}
