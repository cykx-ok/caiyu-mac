import SwiftUI
import Combine

@main
struct CaiyuApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    var body: some Scene { Settings { EmptyView() } }
}

final class Delegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let model = Monitor()
    let popup = NSPopover()
    lazy var status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var panel: NSPanel?
    var aquarium: NSPanel?
    var pondWidgetPanel: NSPanel?
    var clockWidgetPanel: NSPanel?
    private var pageObserver: AnyCancellable?
    private var pondPreviewWindow: NSWindow?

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
            model.pondWidget = true
            updatePondWidget()
            launchDesktopAudit()
            return
        }
        if PondWorkstationPreview.requested {
            pondPreviewWindow = PondWorkstationPreview.open(model: model)
            return
        }
        let button = status.button
        button?.image = Self.menuFish
        button?.imagePosition = .imageLeading
        button?.toolTip = "菜鱼 Mac 小助手 · 电池 / 剪贴板 / 组件 / 风扇 / 温度 / 鱼塘 / 电脑状态"
        button?.target = self
        button?.action = #selector(toggle)
        _ = button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        configurePopover()
        model.showCard = { [weak self] in self?.updatePanel() }
        model.showAquarium = { [weak self] in self?.updateAquarium() }
        model.showPondWidget = { [weak self] in self?.updatePondWidget() }
        model.showClockWidget = { [weak self] in self?.updateClockWidget() }
        model.resetWidgets = { [weak self] in self?.resetWidgetPositions() }
        model.revealTodayHeatmap = { [weak self] in self?.openTodayHeatmap() }
        model.updateStatusItem = { [weak self] in self?.updateStatusItem() }
        model.start()
        updatePanel()
        updateAquarium()
        updatePondWidget()
        updateClockWidget()
        if CommandLine.arguments.contains("--demo") {
            model.pond.preview(PondLog.sample())
        } else {
            model.pond.resume()
        }
        pageObserver = model.$page.receive(on: RunLoop.main).sink { [weak self] page in self?.resize(page) }
        updateStatusItem()
        if model.pond.isPreview {
            if CommandLine.arguments.contains("--demo") { runDemo() }
        } else if CommandLine.arguments.contains("--open-insights") {
            model.navigateToInsights()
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
                guard let panel = pondWidgetPanel, let owner = pondPreviewWindow,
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

    /// `--demo`：用模拟数据在固定位置的独立窗口里轮播各个页面、日落切换与鱼塘子视图，供录屏；退出应用即结束。
    private func runDemo() {
        PondSnapshotAudit.loadInsights(into: model, date: model.activityDate)
        panel?.orderOut(nil)
        aquarium?.orderOut(nil)
        pondWidgetPanel?.orderOut(nil)
        clockWidgetPanel?.orderOut(nil)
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
        // 左侧再放一个桌面鱼缸，录屏时可以单独裁出小鱼游动。
        let tank = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 356, height: 206), styleMask: [.borderless], backing: .buffered, defer: false)
        tank.backgroundColor = NSColor(calibratedRed: 18/255, green: 26/255, blue: 50/255, alpha: 1)
        tank.isOpaque = false
        tank.level = .floating
        tank.contentView = NSHostingView(rootView: AquariumView(model: model, pond: model.pond))
        tank.setFrameOrigin(NSPoint(x: x - 376, y: top - 330))
        tank.orderFrontRegardless()
        model.history = [
            "https://github.com/cykx-ok/caiyu-mac/releases/latest",
            "菜鱼 Mac 小助手：电脑状态、前台应用时长、网络波动与累计成长鱼塘。",
            "今天下午三点评审会，记得带上最新截图。",
        ]
        model.pinned = ["swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu"]
        model.fan.preview = FanReading(actual: 1209, minimum: 1199, maximum: 7199, mode: 0, target: 0, count: 1, override: nil)
        model.fan.previewHistory = [1150, 1172, 1166, 1188, 1175, 1196, 1192, 1209]
        model.fan.refresh()

        let sequence: [(page: Int, tab: Int, light: Bool)] = [
            (0, 0, true), (1, 0, true), (2, 0, true), (3, 0, true), (4, 0, true),
            (5, 0, true), (5, 1, true), (5, 2, false), (5, 3, false), (5, 4, false), (6, 0, false),
        ]
        func show(_ shot: (page: Int, tab: Int, light: Bool)) {
            model.light = shot.light
            model.page = shot.page
            model.pondTab = shot.tab
            let height: CGFloat = shot.page == 5 ? Self.pondHeight + 40 : shot.page == 6 ? 624 : Self.baseHeight + 40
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

    /// 状态栏按钮在首个运行循环后才完成布局，稍等再弹出；`--open-window` 直接进鱼塘。
    private func openWindowSoon(pond: Bool) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self else { return }
            if pond { self.model.page = 5 }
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
        popup.contentSize = Dashboard.size(for: page)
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
        menu.addItem(menuItem("剪贴板历史", #selector(openClipboardFromMenu), key: "b"))
        menu.addItem(menuItem("直达鱼塘", #selector(openPondFromMenu), key: "p"))
        menu.addItem(menuItem("今日键盘热力图", #selector(openTodayHeatmap), key: "h"))
        menu.addItem(menuItem("今日用机与开屏", #selector(openInsightsFromMenu), key: "u"))
        menu.addItem(menuItem("应用使用排行", #selector(openAppsFromMenu), key: "a"))
        menu.addItem(menuItem("网络波动与流量", #selector(openNetworkFromMenu), key: "n"))
        menu.addItem(.separator())
        menu.addItem(widgetItem("菜单栏显示实时网速", on: model.menuBarNetwork, action: #selector(toggleNetworkMenuFromMenu)))
        menu.addItem(.separator())
        menu.addItem(widgetItem("系统资源卡片", on: model.card, action: #selector(toggleCardFromMenu)))
        menu.addItem(widgetItem("今日鱼塘", on: model.pondWidget, action: #selector(togglePondWidgetFromMenu)))
        menu.addItem(widgetItem("桌面鱼缸", on: model.aquarium, action: #selector(toggleAquariumFromMenu)))
        menu.addItem(widgetItem("桌面时钟", on: model.clockWidget, action: #selector(toggleClockWidgetFromMenu)))
        let allWidgets = model.card && model.pondWidget && model.aquarium && model.clockWidget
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
        precondition(button.title == "采样中" && button.image == nil)
        PondSnapshotAudit.loadInsights(into: model, date: model.activityDate)
        updateStatusItem()
        precondition(button.title.contains("↓") && button.title.contains("↑"))
        choose("菜单栏显示实时网速")
        precondition(button.image?.isTemplate == true && button.title.isEmpty)
        for (name, tab) in [("应用使用排行", InsightTab.apps), ("网络波动与流量", .network), ("今日用机与开屏", .today)] {
            choose(name)
            precondition(popup.isShown && model.page == 6 && model.insightTab == tab)
        }
        choose("剪贴板历史")
        precondition(model.page == 1)
        print("Menu passed: template → sampling → rates → template, popover, apps/network/today and clipboard")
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

    @objc private func openClipboardFromMenu() {
        model.page = 1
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
            button.image = nil
            button.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            button.title = model.networkMenuTitle
            button.toolTip = "菜鱼 · \(model.networkConnection.title) · \(button.title)\n右键查看网络波动与流量"
        } else {
            button.image = Self.menuFish
            button.title = ""
            button.toolTip = "菜鱼 Mac 小助手 · 电池 / 剪贴板 / 组件 / 风扇 / 温度 / 鱼塘 / 电脑状态"
        }
    }

    @objc private func toggleCardFromMenu() { model.card.toggle() }
    @objc private func togglePondWidgetFromMenu() { model.pondWidget.toggle() }
    @objc private func toggleAquariumFromMenu() { model.aquarium.toggle() }
    @objc private func toggleClockWidgetFromMenu() { model.clockWidget.toggle() }

    @objc private func toggleAllWidgetsFromMenu() {
        let target = !(model.card && model.pondWidget && model.aquarium && model.clockWidget)
        model.card = target
        model.pondWidget = target
        model.aquarium = target
        model.clockWidget = target
    }

    @objc private func resetWidgetsFromMenu() { resetWidgetPositions() }
    @objc private func toggleFloatingFromMenu() { model.floating.toggle() }
    @objc private func quitFromMenu() { NSApp.terminate(nil) }

    private func widgetLevel() -> NSWindow.Level {
        model.floating ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    func updatePanel() {
        guard model.card else { panel?.orderOut(nil); return }
        if panel == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 356, height: 192), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hidesOnDeactivate = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: ResourceCard(model: model))
            panel = window
            let restored = window.setFrameUsingName("CaiyuResources")
            if !restored || abs(window.frame.width - 356) > 1 || abs(window.frame.height - 192) > 1 { placeCard() }
            window.setFrameAutosaveName("CaiyuResources")
        }
        panel?.level = widgetLevel()
        keepVisible()
        panel?.orderFrontRegardless()
    }

    /// 桌面鱼缸：独立浮动面板，拖动记住位置，点鱼塘页的开关显示或隐藏。
    func updateAquarium() {
        guard model.aquarium else { aquarium?.orderOut(nil); return }
        if aquarium == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 356, height: 206), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hidesOnDeactivate = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: AquariumView(model: model, pond: model.pond))
            aquarium = window
            let restored = window.setFrameUsingName("CaiyuAquarium")
            if !restored || abs(window.frame.width - 356) > 1 || abs(window.frame.height - 206) > 1 { placeAquarium() }
            window.setFrameAutosaveName("CaiyuAquarium")
            NotificationCenter.default.addObserver(self, selector: #selector(updateOcclusion(_:)), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        if let aquarium { model.aquariumOccluded = !aquarium.occlusionState.contains(.visible) }
        aquarium?.level = widgetLevel()
        if let aquarium, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(aquarium.frame) }) { placeAquarium() }
        aquarium?.orderFrontRegardless()
    }

    /// 桌面「今日鱼塘」小组件：等级、今日敲击与 24 小时节奏。
    func updatePondWidget() {
        guard model.pondWidget else { pondWidgetPanel?.orderOut(nil); return }
        if pondWidgetPanel == nil {
            let window = PondDesktopPanel(contentRect: NSRect(origin: .zero, size: PondDesktopPanel.size),
                                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hidesOnDeactivate = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: PondWidget(model: model, pond: model.pond, desktopInteraction: true))
            pondWidgetPanel = window
            let restored = !model.pond.isPreview && window.setFrameUsingName("CaiyuPondWidget")
            if !restored || window.frame.size != PondDesktopPanel.size {
                window.setContentSize(PondDesktopPanel.size)
                placePondWidget()
            }
            if !model.pond.isPreview { window.setFrameAutosaveName("CaiyuPondWidget") }
        }
        pondWidgetPanel?.level = widgetLevel()
        if let panel = pondWidgetPanel, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(panel.frame) }) { placePondWidget() }
        pondWidgetPanel?.orderFrontRegardless()
    }

    /// 桌面时钟小组件：大号时间、日期问候与今日进度。
    func updateClockWidget() {
        guard model.clockWidget else { clockWidgetPanel?.orderOut(nil); return }
        if clockWidgetPanel == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 356, height: 124), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hidesOnDeactivate = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: ClockWidget(model: model))
            clockWidgetPanel = window
            let restored = window.setFrameUsingName("CaiyuClockWidget")
            if !restored || abs(window.frame.width - 356) > 1 || abs(window.frame.height - 124) > 1 { placeClockWidget() }
            window.setFrameAutosaveName("CaiyuClockWidget")
        }
        clockWidgetPanel?.level = widgetLevel()
        if let panel = clockWidgetPanel, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(panel.frame) }) { placeClockWidget() }
        clockWidgetPanel?.orderFrontRegardless()
    }

    @objc func keepVisible() {
        if let panel, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(panel.frame) }) { placeCard() }
        if let aquarium, model.aquarium, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(aquarium.frame) }) { placeAquarium() }
        if let pondWidgetPanel, model.pondWidget, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(pondWidgetPanel.frame) }) { placePondWidget() }
        if let clockWidgetPanel, model.clockWidget, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(clockWidgetPanel.frame) }) { placeClockWidget() }
    }

    /// 把四个桌面小组件恢复到屏幕右上角的默认排列。
    func resetWidgetPositions() {
        for name in ["CaiyuResources", "CaiyuAquarium", "CaiyuPondWidget", "CaiyuClockWidget"] {
            UserDefaults.standard.removeObject(forKey: "NSWindow Frame \(name)")
        }
        placeCard()
        placeAquarium()
        placePondWidget()
        placeClockWidget()
    }

    @objc func updateOcclusion(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        model.aquariumOccluded = !window.occlusionState.contains(.visible)
    }

    func placeCard() {
        if let screen = NSScreen.main?.visibleFrame {
            panel?.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 372, y: screen.maxY - 16))
        }
    }

    func placeAquarium() {
        if let screen = NSScreen.main?.visibleFrame {
            aquarium?.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 372, y: screen.maxY - 220))
        }
    }

    func placePondWidget() {
        if let screen = NSScreen.main?.visibleFrame {
            pondWidgetPanel?.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 372, y: screen.maxY - 438))
        }
    }

    func placeClockWidget() {
        if let screen = NSScreen.main?.visibleFrame {
            let top = max(screen.minY + 132, screen.maxY - 590)
            clockWidgetPanel?.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 372, y: top))
        }
    }
}
