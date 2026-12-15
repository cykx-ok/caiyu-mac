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
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var panel: NSPanel?
    var aquarium: NSPanel?
    private var pageObserver: AnyCancellable?

    static let pondHeight: CGFloat = 500
    static let baseHeight: CGFloat = 424

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--check") {
            Diagnostics.run()
            exit(0)
        }
        let button = status.button
        button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "菜鱼小助手")
        button?.toolTip = "菜鱼小助手 · 剪贴板 / 电池 / 资源 / 风扇 / 温度 / 鱼塘"
        button?.target = self
        button?.action = #selector(toggle)
        popup.behavior = .transient
        popup.delegate = self
        popup.contentViewController = NSHostingController(rootView: Dashboard(model: model, page: Binding(get: { self.model.page }, set: { self.model.page = $0 }), pondTab: Binding(get: { self.model.pondTab }, set: { self.model.pondTab = $0 })))
        model.showCard = { [weak self] in self?.updatePanel() }
        model.showAquarium = { [weak self] in self?.updateAquarium() }
        model.start()
        updatePanel()
        updateAquarium()
        if CommandLine.arguments.contains("--demo") {
            model.pond.preview(PondLog.sample())
        } else {
            model.pond.resume()
        }
        pageObserver = model.$page.receive(on: RunLoop.main).sink { [weak self] page in self?.resize(page) }
        if !UserDefaults.standard.bool(forKey: "introduced") {
            UserDefaults.standard.set(true, forKey: "introduced")
            openWindowSoon(pond: false)
        } else if CommandLine.arguments.contains("--open-window") {
            openWindowSoon(pond: true)
        }
        if CommandLine.arguments.contains("--demo") { runDemo() }
        NotificationCenter.default.addObserver(self, selector: #selector(keepVisible), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    /// `--demo`：用模拟数据在一个固定位置的独立窗口里循环轮播鱼塘的五个子视图，供录屏；退出应用即结束。
    private func runDemo() {
        let savedLight = model.light
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 376, height: 520), styleMask: [.borderless], backing: .buffered, defer: false)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary]
        window.contentView = NSHostingView(rootView: Dashboard(model: model, page: Binding(get: { self.model.page }, set: { self.model.page = $0 }), pondTab: Binding(get: { self.model.pondTab }, set: { self.model.pondTab = $0 }))
            .clipShape(RoundedRectangle(cornerRadius: 18)))
        window.setFrameOrigin(NSPoint(x: 1000, y: 190))
        window.orderFrontRegardless()
        // 左侧再放一个桌面鱼缸，录屏时可以单独裁出小鱼游动。
        let tank = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 200), styleMask: [.borderless], backing: .buffered, defer: false)
        tank.backgroundColor = NSColor(calibratedRed: 18/255, green: 26/255, blue: 50/255, alpha: 1)
        tank.isOpaque = false
        tank.level = .floating
        tank.contentView = NSHostingView(rootView: AquariumView(model: model, pond: model.pond))
        tank.setFrameOrigin(NSPoint(x: 640, y: 400))
        tank.orderFrontRegardless()
        model.page = 5
        var tick = 0
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            tick += 1
            self.model.pondTab = (self.model.pondTab + 1) % 5
            if tick % 10 == 5 { self.model.light.toggle() }
            if tick % 10 == 0 { self.model.light = savedLight }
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

    func applicationWillTerminate(_ notification: Notification) { model.pond.pause() }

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
        popup.contentSize = NSSize(width: 356, height: page == 5 ? Self.pondHeight : Self.baseHeight)
    }

    @objc func toggle() {
        guard let button = status.button else { return }
        if popup.isShown { popup.performClose(nil); return }
        model.refreshPower()
        NSApp.activate(ignoringOtherApps: true)
        dismissSettings()
        resize(model.page)
        popup.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func updatePanel() {
        guard model.card else { panel?.orderOut(nil); return }
        if panel == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 356, height: 176), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hidesOnDeactivate = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: ResourceCard(model: model))
            panel = window
            if !window.setFrameUsingName("CaiyuResources") { placeCard() }
            window.setFrameAutosaveName("CaiyuResources")
        }
        panel?.level = model.floating ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        keepVisible()
        panel?.orderFrontRegardless()
    }

    /// 桌面鱼缸：独立浮动面板，拖动记住位置，点鱼塘页的开关显示或隐藏。
    func updateAquarium() {
        guard model.aquarium else { aquarium?.orderOut(nil); return }
        if aquarium == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            window.backgroundColor = .clear
            window.isOpaque = false
            window.hidesOnDeactivate = false
            window.isMovableByWindowBackground = true
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = NSHostingView(rootView: AquariumView(model: model, pond: model.pond))
            aquarium = window
            if !window.setFrameUsingName("CaiyuAquarium") { placeAquarium() }
            window.setFrameAutosaveName("CaiyuAquarium")
            NotificationCenter.default.addObserver(self, selector: #selector(updateOcclusion(_:)), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        if let aquarium { model.aquariumOccluded = !aquarium.occlusionState.contains(.visible) }
        aquarium?.level = model.floating ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        if let aquarium, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(aquarium.frame) }) { placeAquarium() }
        aquarium?.orderFrontRegardless()
    }

    @objc func keepVisible() {
        if let panel, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(panel.frame) }) { placeCard() }
        if let aquarium, model.aquarium, !NSScreen.screens.contains(where: { $0.visibleFrame.contains(aquarium.frame) }) { placeAquarium() }
    }

    @objc func updateOcclusion(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        model.aquariumOccluded = !window.occlusionState.contains(.visible)
    }

    func placeCard() {
        if let screen = NSScreen.main?.visibleFrame {
            panel?.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 380, y: screen.maxY - 24))
        }
    }

    func placeAquarium() {
        if let screen = NSScreen.main?.visibleFrame {
            aquarium?.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 364, y: screen.maxY - 236))
        }
    }
}
