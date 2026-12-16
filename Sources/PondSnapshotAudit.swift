import SwiftUI

/// 只截自己的 SwiftUI 视图，不抓整台 Mac 的屏幕，也不申请录屏权限。
enum PondSnapshotAudit {
    static func run() throws {
        let output = URL(fileURLWithPath: "screenshots", isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let model = Monitor(preview: true)
        let date = PondWorkstationPreview.referenceDate
        let sample = PondLog.workspaceSample(now: date)
        model.pond.preview(sample)
        model.revealTodayHeatmap = { [weak model] in model?.navigateToPond(todayHeatmap: true) }
        loadInsights(into: model, date: date)
        try capture(model: model, date: date, sample: sample, output: output)
    }

    static func loadInsights(into model: Monitor, date: Date) {
        precondition(model.pond.isPreview && model.activityDate == date)
        model.trackingActivity = true
        model.trackingNetwork = true
        model.networkConnection = NetworkConnection(available: true, interface: "Wi‑Fi")
        var activity = LocalActivityLedger()
        var activityDay = DailyActivity(day: date)
        activityDay.activeSeconds = 14_820
        activityDay.idleSeconds = 2_430
        activityDay.screenWakes = 11
        activityDay.hourlyActive[9] = 2_100
        activityDay.hourlyActive[10] = 2_700
        activityDay.hourlyActive[8] = 1_320
        activityDay.hourlyActive[11] = 3_240
        activityDay.hourlyActive[12] = 840
        activityDay.hourlyActive[13] = 2_940
        activityDay.hourlyActive[14] = 1_680
        activityDay.downloaded = 2_684_354_560
        activityDay.uploaded = 348_127_232
        activityDay.disconnected = 2
        activityDay.offlineSeconds = 48
        activityDay.peakDown = 13_824_000
        activityDay.peakUp = 3_145_728
        activityDay.apps = [
            "com.apple.Safari": AppActivity(id: "com.apple.Safari", name: "Safari", seconds: 5_820, activations: 18),
            "com.apple.Terminal": AppActivity(id: "com.apple.Terminal", name: "终端", seconds: 4_140, activations: 12),
            "com.apple.mail": AppActivity(id: "com.apple.mail", name: "邮件", seconds: 2_340, activations: 9),
            "com.apple.finder": AppActivity(id: "com.apple.finder", name: "访达", seconds: 1_380, activations: 23),
            "com.apple.Notes": AppActivity(id: "com.apple.Notes", name: "备忘录", seconds: 720, activations: 4),
            "com.apple.Preview": AppActivity(id: "com.apple.Preview", name: "预览", seconds: 420, activations: 2),
        ]
        activity.days[activityDay.id] = activityDay
        for (index, seconds) in [17_400, 21_180, 9_060, 7_260, 15_060, 18_060].enumerated() {
            let prior = Calendar.current.date(byAdding: .day, value: index - 6, to: date)!
            var day = DailyActivity(day: prior)
            day.activeSeconds = seconds
            for hour in 9...14 {
                day.hourlyActive[hour] = min(3600, max(0, seconds - (hour - 9) * 3600))
            }
            day.apps["com.apple.Terminal"] = AppActivity(id: "com.apple.Terminal", name: "终端",
                                                         seconds: seconds / 2, activations: 6 + index)
            day.downloaded = (index + 1) * 540_000_000
            day.uploaded = (index + 1) * 16_000_000
            activity.days[day.id] = day
        }
        _ = try! JSONDecoder().decode(LocalActivityLedger.self, from: JSONEncoder().encode(activity))
        model.activity = activity
        if !model.workApps.contains("com.apple.Terminal") { model.toggleWorkApp("com.apple.Terminal") }
        model.networkHistory = (0..<60).map { index in
            let phase = Double(index) / 60 * .pi * 6
            return NetworkSample(id: date.addingTimeInterval(Double(index - 59) * 2),
                                 down: 500_000 + (sin(phase) + 1) * 2_100_000,
                                 up: 120_000 + (cos(phase * 1.2) + 1) * 350_000)
        }
        let latest = model.networkHistory.last!
        model.usage.sampleNetwork(["en0": InterfaceTraffic(index: 1, down: 0, up: 0)], at: 0)
        model.usage.sampleNetwork(["en0": InterfaceTraffic(index: 1, down: UInt64(latest.down * 2),
                                                          up: UInt64(latest.up * 2))], at: 2)
        _ = model.usage.takeNetworkDelta()
        model.usage.cpu = 16
        model.usage.memory = 61
        model.usage.disk = 57
        model.usage.diskFreeBytes = 212_600_000_000
        model.usage.setPreviewHistory(
            cpu: [12, 14, 13, 16, 19, 17, 15, 16, 21, 24, 19, 16],
            memory: [58, 59, 60, 60, 61, 61, 62, 62, 61, 61, 61, 61],
            down: [600_000, 900_000, 1_800_000, 2_400_000, 1_200_000, 700_000, 1_500_000, 2_100_000],
            up: [120_000, 180_000, 220_000, 300_000, 280_000, 180_000, 160_000, 260_000]
        )
        model.history = [
            "https://github.com/cykx-ok/caiyu-mac/releases/latest",
            "菜鱼 Mac 小助手：硬件与内核、键盘记录、网络状态、应用时长与更顺手的桌面组件。",
            "今天下午三点评审会，记得带上最新截图。",
            "swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu",
            "curl -fsSL https://cykx-ok.github.io/feed.xml | head",
        ]
        model.pinned = ["swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu"]
        model.clipboardSources = [
            "https://github.com/cykx-ok/caiyu-mac/releases/latest": "Safari",
            "菜鱼 Mac 小助手：硬件与内核、键盘记录、网络状态、应用时长与更顺手的桌面组件。": "备忘录",
            "今天下午三点评审会，记得带上最新截图。": "微信",
            "swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu": "终端",
            "curl -fsSL https://cykx-ok.github.io/feed.xml | head": "终端",
        ]
        model.recording = true
        model.power = Power(health: "95%", cycles: "189", charge: "62%", state: "使用电池")
        model.battery = BatteryReading(voltage: 12_800, current: -1_150, adapter: nil, capacity: 5_505,
                                       design: 6_075, charge: 62, minutes: 248, external: false, charging: false)
        model.display = DisplayReading(brightness: 62, modeHz: 120, maximumHz: 120, builtIn: true)
        model.fan.preview = FanReading(index: 0, actual: 1209, minimum: 1199, maximum: 7199, mode: 0, target: 0, override: nil)
        model.fan.previewHistory = [1150, 1172, 1166, 1188, 1175, 1196, 1192, 1209]
        model.fan.refresh()
        model.brightnessHistory = BrightnessHistory.preview(now: date)
        model.pointerHistory = PointerHistory.preview(now: date)
        model.pointerSession = ClickCounters(left: 12_842, right: 1_207, other: 86)
        model.hardwareTab = .kernel
        precondition(model.activity.dayFor(model.activityDate).appRanking.first?.name == "Safari")
        precondition(model.activity.week(ending: model.activityDate).allSatisfy { $0.activeSeconds > 0 })
    }

    private static func capture(model: Monitor, date: Date, sample: PondLog, output: URL) throws {
        var total = 0
        for light in [false, true] {
            model.light = light
            let theme = light ? "day" : "sea"
            for width: CGFloat in [276, 356] {
                for tab in 0...4 {
                    let name = ["overview", "heatmap", "achievements", "collection", "report"][tab]
                    model.keyboardLayout = 0
                    try save(panel(model, date: date, tab: tab), width: width, height: 522,
                             to: output.appendingPathComponent("\(theme)-\(Int(width))-\(name).png"))
                    total += 1
                    if tab == 1 {
                        model.keyboardLayout = 1
                        try save(panel(model, date: date, tab: tab), width: width, height: 522,
                                 to: output.appendingPathComponent("\(theme)-\(Int(width))-heatmap-win.png"))
                        total += 1
                    }
                }
            }
            model.pond.preview(PondLog.workspaceSample(now: date))
            try save(WidgetPreviewCard(model: model, kind: .network), width: 356, height: 148,
                     to: output.appendingPathComponent("\(theme)-widget.png"))
            try save(WidgetPreviewCard(model: model, kind: .battery), width: 356, height: 148,
                     to: output.appendingPathComponent("\(theme)-widget-battery.png"))
            try save(WidgetPreviewCard(model: model, kind: .screen), width: 356, height: 148,
                     to: output.appendingPathComponent("\(theme)-widget-screen.png"))
            total += 3
            model.pond.preview(PondLog())
            try save(panel(model, date: date, tab: 0), width: 276, height: 522,
                     to: output.appendingPathComponent("\(theme)-276-empty.png"))
            total += 1
            model.pond.preview(sample)
            let size = Dashboard.size(for: AppPage.activity)
            for (tab, name) in [(InsightTab.today, "insights"), (.apps, "apps"), (.network, "network")] {
                model.insightTab = tab
                try save(Dashboard(model: model, page: .constant(AppPage.activity), pondTab: .constant(0))
                    .environment(\.pondStaticPreview, true),
                    width: size.width, height: size.height, to: output.appendingPathComponent("\(theme)-\(name).png"))
                try save(MacInsightsView(model: model).foregroundColor(model.ink)
                    .environment(\.colorScheme, light ? .light : .dark).environment(\.pondStaticPreview, true)
                    .padding(3).background { CanvasBackdrop(model: model) },
                    width: 276, height: 522, to: output.appendingPathComponent("\(theme)-276-\(name).png"))
                total += 2
            }
            model.insightTab = .today
            let empty = Monitor(preview: true)
            empty.light = light
            empty.usage = model.usage
            try save(Dashboard(model: empty, page: .constant(AppPage.activity), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: size.width, height: size.height,
                to: output.appendingPathComponent("\(theme)-insights-off.png"))
            total += 1
            let batterySize = Dashboard.size(for: AppPage.battery)
            try save(Dashboard(model: model, page: .constant(AppPage.battery), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: batterySize.width, height: batterySize.height,
                to: output.appendingPathComponent("\(theme)-battery.png"))
            total += 1
            model.power = Power(health: "95%", cycles: "189", charge: "62%", state: "充电中")
            model.battery = BatteryReading(voltage: 19_870, current: 1_520, adapter: 67, capacity: 5_505,
                                           design: 6_075, charge: 62, minutes: 90, external: true, charging: true,
                                           adapterVoltage: 20_000, adapterCurrent: 3_350)
            try save(Dashboard(model: model, page: .constant(AppPage.battery), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: batterySize.width, height: batterySize.height,
                to: output.appendingPathComponent("\(theme)-battery-plugged.png"))
            total += 1
            model.power = Power(health: "95%", cycles: "189", charge: "62%", state: "使用电池")
            model.battery = BatteryReading(voltage: 12_800, current: -1_150, adapter: nil, capacity: 5_505,
                                           design: 6_075, charge: 62, minutes: 248, external: false, charging: false)
            let clipboardSize = Dashboard.size(for: AppPage.clipboard)
            try save(Dashboard(model: model, page: .constant(AppPage.clipboard), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: clipboardSize.width, height: clipboardSize.height,
                to: output.appendingPathComponent("\(theme)-clipboard.png"))
            total += 1
            let settingsSize = Dashboard.size(for: AppPage.battery)
            model.permissions.configurePreview(states: [
                .inputMonitoring: .granted, .accessibility: .granted,
                .screenRecording: .denied, .notifications: .notRequested,
            ])
            try save(Dashboard(model: model, page: .constant(AppPage.battery), pondTab: .constant(0), startSettings: true)
                .environment(\.pondStaticPreview, true), width: settingsSize.width, height: settingsSize.height,
                to: output.appendingPathComponent("\(theme)-insights-settings.png"))
            total += 1
            let savedApps = model.menuBarOrganizerApps
            let savedHidden = model.menuBarOrganizerHiddenApps
            let savedEnabled = model.menuBarOrganizerEnabled
            let savedNative = model.menuBarOrganizerNative
            let savedNeeds = model.menuBarOrganizerNeedsApplications
            let savedMessage = model.menuBarOrganizerMessage
            model.menuBarOrganizerApps = [
                MenuBarAppItem(bundleIdentifier: "com.tencent.xinWeChat", name: "微信", itemCount: 1),
                MenuBarAppItem(bundleIdentifier: "com.caiyu.calendar", name: "菜鱼日历小助手", itemCount: 2),
                MenuBarAppItem(bundleIdentifier: "com.caiyu.weather", name: "天气", itemCount: 1),
                MenuBarAppItem(bundleIdentifier: "com.caiyu.music", name: "音乐", itemCount: 1),
                MenuBarAppItem(bundleIdentifier: "com.caiyu.terminal", name: "终端", itemCount: 1),
            ]
            model.menuBarOrganizerHiddenApps = ["com.tencent.xinWeChat", "com.caiyu.calendar", "com.caiyu.music"]
            model.menuBarOrganizerEnabled = true
            model.setMenuBarOrganizerCollapsed(true)
            model.menuBarOrganizerNative = true
            model.menuBarOrganizerNeedsApplications = false
            model.menuBarOrganizerMessage = ""
            let menuBarSize = Dashboard.size(for: AppPage.menuBar)
            try save(Dashboard(model: model, page: .constant(AppPage.menuBar), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: menuBarSize.width, height: menuBarSize.height,
                to: output.appendingPathComponent("\(theme)-menubar.png"))
            total += 1
            model.menuBarOrganizerApps = savedApps
            model.menuBarOrganizerHiddenApps = savedHidden
            model.menuBarOrganizerEnabled = savedEnabled
            model.setMenuBarOrganizerCollapsed(false)
            model.menuBarOrganizerNative = savedNative
            model.menuBarOrganizerNeedsApplications = savedNeeds
            model.menuBarOrganizerMessage = savedMessage
            model.widgets = .preview
            let widgetSize = Dashboard.size(for: AppPage.widgets)
            try save(Dashboard(model: model, page: .constant(AppPage.widgets), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: widgetSize.width, height: widgetSize.height,
                to: output.appendingPathComponent("\(theme)-widgets-center.png"))
            total += 1
            for (tool, label) in [(LabTool.wifi, "wifi"), (.windows, "windows"), (.screenshot, "screenshot")] {
                model.labTool = tool
                let page = AppPage.forLabTool(tool)
                let labSize = Dashboard.size(for: page)
                try save(Dashboard(model: model, page: .constant(page), pondTab: .constant(0))
                    .environment(\.pondStaticPreview, true), width: labSize.width, height: labSize.height,
                    to: output.appendingPathComponent("\(theme)-lab-\(label).png"))
                total += 1
            }
            model.labTool = .wifi
            let fanSize = Dashboard.size(for: AppPage.fan)
            try save(Dashboard(model: model, page: .constant(AppPage.fan), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: fanSize.width, height: fanSize.height,
                to: output.appendingPathComponent("\(theme)-fan.png"))
            total += 1
            let overview = CommandCenterModel.previewModel()
            try save(CommandCenterView(model: overview, monitor: model, fixedDate: date)
                .environment(\.pondStaticPreview, true), width: 1280, height: 760,
                to: output.appendingPathComponent("\(theme)-command-center.png"))
            total += 1
            overview.layoutMode = .list
            overview.sort = .app
            overview.cursor = 1
            try save(CommandCenterView(model: overview, monitor: model, fixedDate: date)
                .environment(\.pondStaticPreview, true), width: 1280, height: 760,
                to: output.appendingPathComponent("\(theme)-command-center-list.png"))
            total += 1
            overview.layoutMode = .grid
            overview.sort = .recent
            overview.cursor = 0
            let hardwareSize = Dashboard.size(for: AppPage.hardware)
            for (tab, label) in [(HardwareTab.kernel, "kernel"), (.screen, "screen"), (.clicks, "clicks"), (.temp, "temp")] {
                model.hardwareTab = tab
                try save(Dashboard(model: model, page: .constant(AppPage.hardware), pondTab: .constant(0))
                    .environment(\.pondStaticPreview, true), width: hardwareSize.width, height: hardwareSize.height,
                    to: output.appendingPathComponent("\(theme)-hardware-\(label).png"))
                total += 1
            }
            for (tab, label) in [(HardwareTab.kernel, "kernel"), (.screen, "screen"), (.clicks, "clicks")] {
                model.hardwareTab = tab
                try save(HardwareView(model: model).foregroundColor(model.ink)
                    .environment(\.colorScheme, light ? .light : .dark).environment(\.pondStaticPreview, true)
                    .padding(3).background { CanvasBackdrop(model: model) },
                    width: 276, height: 560, to: output.appendingPathComponent("\(theme)-276-hardware-\(label).png"))
                total += 1
            }
            model.hardwareTab = .kernel
            model.showOnboarding = true
            model.permissions.configurePreview(states: [
                .inputMonitoring: .notRequested, .accessibility: .granted,
                .screenRecording: .denied, .notifications: .notRequested,
            ], step: 0)
            let onboardingSize = Dashboard.size(for: AppPage.battery, onboarding: true)
            try save(Dashboard(model: model, page: .constant(AppPage.battery), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: onboardingSize.width, height: onboardingSize.height,
                to: output.appendingPathComponent("\(theme)-onboarding.png"))
            total += 1
            model.permissions.configurePreview(states: [
                .inputMonitoring: .granted, .accessibility: .granted,
                .screenRecording: .denied, .notifications: .notRequested,
            ], step: PermissionCenter.summaryStep)
            try save(Dashboard(model: model, page: .constant(AppPage.battery), pondTab: .constant(0))
                .environment(\.pondStaticPreview, true), width: onboardingSize.width, height: onboardingSize.height,
                to: output.appendingPathComponent("\(theme)-onboarding-summary.png"))
            total += 1
            model.permissions.configurePreview(states: [
                .inputMonitoring: .notRequested, .accessibility: .denied,
                .screenRecording: .denied, .notifications: .notRequested,
            ], step: 1, messages: [
                .accessibility: "已请求辅助功能权限。请在「系统设置 → 隐私与安全性 → 辅助功能」打开菜鱼，返回后会自动刷新。",
            ])
            try save(OnboardingView(model: model, center: model.permissions, onClose: {})
                .foregroundColor(model.ink)
                .environment(\.colorScheme, light ? .light : .dark)
                .environment(\.pondStaticPreview, true)
                .padding(14)
                .background { CanvasBackdrop(model: model) },
                width: 276, height: 470,
                to: output.appendingPathComponent("\(theme)-276-onboarding.png"))
            total += 1
            model.showOnboarding = false
            model.permissions.configurePreview(states: [
                .inputMonitoring: .notRequested, .accessibility: .notRequested,
                .screenRecording: .notRequested, .notifications: .notRequested,
            ], step: 0)
        }
        print("PASS: \(total) isolated screenshots (276pt/356pt, day/deep sea, keyboard log, hardware/kernel/screen/clicks, battery wired/unwired, widget center, lab, overview and onboarding): \(output.path)")
    }

    private static func panel(_ model: Monitor, date: Date, tab: Int) -> some View {
        PondView(model: model, pond: model.pond, tab: .constant(tab), fixedDate: date)
            .foregroundColor(model.ink)
            .padding(3)
            .background { CanvasBackdrop(model: model) }
            .environment(\.colorScheme, model.light ? .light : .dark)
            .environment(\.pondStaticPreview, true)
    }

    private static func save<Content: View>(_ content: Content, width: CGFloat, height: CGFloat, to url: URL) throws {
        let bounds = NSRect(x: 0, y: 0, width: width, height: height)
        let host = NSHostingView(rootView: content.frame(width: width, height: height, alignment: .topLeading))
        host.frame = bounds
        host.layoutSubtreeIfNeeded()
        host.display()
        RunLoop.current.run(until: .now.addingTimeInterval(0.12))
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: bounds) else { throw CocoaError(.fileWriteUnknown) }
        host.cacheDisplay(in: bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]), data.count > 512 else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url, options: .atomic)
    }
}
