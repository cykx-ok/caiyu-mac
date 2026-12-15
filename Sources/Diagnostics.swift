import SwiftUI

enum Diagnostics {
    static func checkPond() -> PondLog {
        let now = Date()
        var sample = PondLog()
        for _ in 0..<99 { sample.add(49, at: now) }
        precondition(sample.stage == 0 && Pond.name(49) == "空格" && Pond.name(36) == "回车")
        sample.add(49, at: now)
        precondition(sample.stage == 1 && sample.progress == 0)
        let later = Calendar.current.date(byAdding: .day, value: 7, to: now)!
        sample.add(36, at: later)
        precondition(sample.data(for: .week, now: later).counts == [36: 1] && sample.lifetime == 101)
        precondition(sample.career.keys.values.reduce(0, +) == 101 && sample.career.activeDays == 2)
        sample = PondLog.sample(now: now)
        precondition(sample.data(for: .today).total * 3 == sample.lifetime)
        precondition(sample.data(for: .week).counts.values.reduce(0, +) == sample.lifetime)
        precondition(sample.data(for: .lifetime).counts.values.reduce(0, +) == sample.lifetime)
        precondition(sample.career.streak == 3 && sample.career.activeDays == 3 && sample.career.bestDay == sample.lifetime / 3)
        precondition(sample.career.achievements["first"] != nil && sample.career.achievements["shortcuts"] != nil && sample.career.achievements["night"] != nil)
        precondition(sample.career.species["fry"] != nil && sample.career.species["night"] != nil && sample.career.species["shortcut"] != nil)
        precondition(sample.stage == PondLog.milestones.lastIndex { sample.lifetime >= $0 })
        let lifetime = sample.habits(for: .lifetime)
        precondition(lifetime.total == sample.lifetime && lifetime.groups.values.reduce(0, +) == sample.lifetime)
        precondition(lifetime.left + lifetime.right <= sample.lifetime && lifetime.left > 1000 && lifetime.right > 1000)
        precondition(lifetime.shortcutRate > 0 && lifetime.style.title != "习惯画像酝酿中" && lifetime.peakHour != nil)
        precondition(sample.career.shortcuts > 0 && sample.data(for: .today).shortcuts * 3 == sample.career.shortcuts)
        precondition(KeyboardLayout.rows(windows: false).dropFirst().allSatisfy { $0.reduce(0) { $0 + $1.units } == 15 })
        precondition(KeyboardLayout.rows(windows: true).dropFirst().allSatisfy { $0.reduce(0) { $0 + $1.units } == 15 })
        precondition(KeyboardLayout.rows(windows: false).flatMap { $0 }.allSatisfy { Pond.names[$0.code] != nil })
        precondition(KeyboardLayout.rows(windows: true).flatMap { $0 }.allSatisfy { Pond.names[$0.code] != nil })
        precondition(Pond.name(55) == "左 ⌘" && Pond.name(51) == "删除")
        let initialKeyboard = Pond.windowsKeyboard
        Pond.windowsKeyboard = true
        precondition(Pond.name(55) == "左 Win" && Pond.name(59) == "左 Ctrl" && Pond.name(51) == "退格" && Pond.name(0) == "A")
        Pond.windowsKeyboard = initialKeyboard
        precondition(Pond.name(55) == "左 ⌘")
        precondition(Pond.group(0) == "字母" && Pond.group(55) == "修饰键" && Pond.group(124) == "方向键" && Pond.group(10) == "符号")
        precondition(Pond.hand(0) == .left && Pond.hand(38) == .right && Pond.hand(49) == .both)
        let decoded = try! JSONDecoder().decode(PondLog.self, from: JSONEncoder().encode(sample))
        precondition(decoded.lifetime == sample.lifetime && decoded.career.keys == sample.career.keys && decoded.career.species.count == sample.career.species.count)
        let legacy = try! JSONDecoder().decode(PondLog.self, from: Data(#"{"lifetime":5,"days":[]}"#.utf8))
        precondition(legacy.lifetime == 5 && legacy.career.keys.isEmpty && legacy.data(for: .week).shortcuts == 0)
        var lower = PondLog()
        for _ in 0..<5 { lower.add(0, at: now) }
        let merged = sample.merged(with: lower)
        precondition(merged.lifetime == sample.lifetime && merged.career.keys[0] == sample.career.keys[0] && merged.career.achievements.count == sample.career.achievements.count)
        let backupURL = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-backup-check.json")
        try! JSONEncoder().encode(lower).write(to: backupURL)
        let restored = Pond(preview: true)
        try! restored.restoreBackup(from: backupURL)
        precondition(restored.log.lifetime == 5 && restored.log.career.keys == [0: 5] && restored.log.career.achievements["first"] != nil)
        try? FileManager.default.removeItem(at: backupURL)
        let test = Pond(preview: true)
        test.preview(sample)
        test.reset()
        precondition(!test.enabled && test.log.lifetime == 0 && test.log.days.isEmpty && test.log.career.achievements.isEmpty)
        print("Pond checks passed")
        return sample
    }

    static func run() {
        let model = Monitor()
        model.power = Power.read()
        model.usage.sample()
        Thread.sleep(forTimeInterval: 1)
        model.usage.sample()
        print(model.power, model.usage)
        print(model.fan.reading as Any)
        print("Temperatures:", TemperatureReader().sample())
        precondition(TemperatureReader.group("Keyboard Backlight") == nil)
        precondition(TemperatureReader.group("Keyboard Temp Sensor") == "键盘")
        precondition(TemperatureReader.group("Apple Internal Keyboard / Trackpad") == nil)
        let sample = FanReading(actual: 3500, minimum: 1200, maximum: 7200, mode: 0, target: 4000, count: 1, override: nil)
        precondition(!sample.allows(3500) && sample.allows(4500) && !sample.allows(7201))
        precondition(Usage.rate(0) == "0 B/s" && Usage.rate(512) == "512 B/s" && Usage.rate(1024) == "1.0 KB/s")
        precondition(Usage.rate(2 * 1048576) == "2.0 MB/s")
        let net = Usage.networkBytes()
        precondition(net.down >= 0 && net.up >= 0)
        let clockDate = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9, minute: 41))!
        let clockParts = ClockFace.parts(of: clockDate)
        precondition(clockParts.time == "09:41" && !clockParts.isNight && clockParts.greeting == "上午好，专注一会儿")
        precondition(clockParts.dateLine.contains("12月15日") && clockParts.dateLine.contains("周二"))
        precondition(abs(clockParts.dayFraction - Double(9 * 3600 + 41 * 60) / 86400) < 0.0001)
        let lateDate = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 23, minute: 30))!
        let lateParts = ClockFace.parts(of: lateDate)
        precondition(lateParts.time == "23:30" && lateParts.isNight && lateParts.greeting == "夜深了，早点休息")
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        for index in 0...51 {
            board.clearContents()
            board.setString("test-\(index)", forType: .string)
            model.poll(board)
        }
        precondition(model.history.count == 50 && model.history.first == "test-51")
        board.clearContents()
        board.setString("test-25", forType: .string)
        model.poll(board)
        precondition(model.history.count == 50 && model.history.first == "test-25")
        board.clearContents()
        board.setString("not for history", forType: .string)
        board.setString("yes", forType: .init("org.nspasteboard.ConcealedType"))
        model.poll(board)
        precondition(model.history.first == "test-25")
        model.togglePin("test-25")
        precondition(model.pinned == ["test-25"])
        model.togglePin("test-25")
        precondition(model.pinned.isEmpty && model.history.first == "test-25")
        model.clearHistory()
        model.pinned = ["pin-only"]
        model.togglePin("pin-only")
        precondition(model.pinned.isEmpty && model.history == ["pin-only"])
        model.clearHistory()
        precondition(model.history.isEmpty && model.pinned.isEmpty)
        model.fan.preview = FanReading(actual: 1209, minimum: 1199, maximum: 7199, mode: 0, target: 0, count: 1, override: nil)
        model.fan.previewHistory = [1150, 1172, 1166, 1188, 1175, 1196, 1192, 1209]
        model.fan.refresh()
        precondition(model.fan.history.count == 8 && model.fan.history.last == 1209)
        let savedGoal = model.dailyGoal
        model.dailyGoal = 8000
        precondition(abs(model.dailyProgress(for: 4000) - 0.5) < 0.0001)
        precondition(model.dailyProgress(for: 8000) == 1 && model.dailyProgress(for: 12000) == 1)
        precondition(model.dailyProgress(for: 0) == 0)
        let pond = checkPond()
        let initial = model.light
        defer {
            model.light = initial
            model.dailyGoal = savedGoal
            model.fan.preview = nil
            model.fan.previewHistory = nil
        }
        for light in [true, false] {
            model.light = light
            let theme = light ? "day" : "night"
            for page in 0...4 {
                render(Dashboard(model: model, page: .constant(page), pondTab: .constant(0)), "\(theme)-\(page)")
            }
            let savedHistory = model.history
            let savedPinned = model.pinned
            model.history = [
                "https://github.com/cykx-ok/caiyu-mac/releases/latest",
                "菜鱼小助手 v0.5.0：每日敲击目标、风扇趋势与更顺手的组件 / 剪贴板体验。",
                "swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu",
                "今天下午三点开产品评审会，记得带上最新截图。",
                "brew install --cask caiyu-assistant",
            ]
            model.pinned = ["swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu"]
            render(Dashboard(model: model, page: .constant(1), pondTab: .constant(0)), "\(theme)-clipboard")
            model.history = savedHistory
            model.pinned = savedPinned
            model.pond.preview(PondLog())
            render(Dashboard(model: model, page: .constant(5), pondTab: .constant(0)), "\(theme)-5")
            model.pond.preview(pond)
            for tab in 0...4 {
                model.pondTab = tab
                render(Dashboard(model: model, page: .constant(5), pondTab: .constant(tab)), "\(theme)-\(6 + tab)")
            }
            let initialLayout = model.keyboardLayout
            model.keyboardLayout = 1
            render(Dashboard(model: model, page: .constant(5), pondTab: .constant(1)), "\(theme)-\(6 + 5)")
            model.keyboardLayout = initialLayout
            model.pondTab = 0
            render(AquariumView(model: model, pond: model.pond), "\(theme)-aquarium")
            render(ResourceCard(model: model), "\(theme)-widget-resource")
            render(PondWidget(model: model, pond: model.pond), "\(theme)-widget-pond")
            model.dailyGoal = 5000
            render(PondWidget(model: model, pond: model.pond), "\(theme)-widget-pond-goal")
            model.dailyGoal = 8000
            let demoDate = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9, minute: 41))!
            render(ClockWidget(model: model, fixedDate: demoDate), "\(theme)-widget-clock")
            render(Dashboard(model: model, page: .constant(0), pondTab: .constant(0), startSettings: true), "\(theme)-settings")
            render(PondScene(light: light, stage: 6).frame(width: 236, height: 144).background(model.background), "\(theme)-scene")
            render(VStack {
                HStack { Art.fish.resizable().scaledToFit().frame(width: 90); Art.current.resizable().frame(width: 90, height: 30) }
                Text("fish: \(Bundle.main.path(forResource: "fish", ofType: "png") != nil ? "bundled" : "missing")").font(.caption)
            }.frame(width: 300, height: 120).background(model.background), "\(theme)-assets")
            do {
                let poster = ReportPoster(light: light, log: pond, week: pond.data(for: .week), today: pond.data(for: .today))
                try ReportExport.write(poster, to: URL(fileURLWithPath: "build/report-\(theme).png"), scale: 1)
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-report-check.png")
                try ReportExport.write(poster, to: url)
                precondition(FileManager.default.fileExists(atPath: url.path))
            } catch {
                preconditionFailure("report export failed: \(error)")
            }
        }
        print("Clipboard, pond and view checks passed")
    }

    private static func render<V: View>(_ view: V, _ name: String) {
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        host.display()
        // 让 bundle 图片完成异步解码，再截静帧。
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        host.layoutSubtreeIfNeeded()
        let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/\(name).png"))
    }
}
