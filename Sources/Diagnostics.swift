import SwiftUI
import UserNotifications

enum Diagnostics {
    static func checkPond() -> PondLog {
        let now = Date()
        var sample = PondLog()
        for _ in 0..<49 { sample.add(49, at: now) }
        precondition(sample.stage == 0 && Pond.name(49) == "空格" && Pond.name(36) == "回车")
        sample.add(49, at: now)
        precondition(sample.stage == 1 && sample.progress == 0)
        let later = Calendar.current.date(byAdding: .day, value: 7, to: now)!
        sample.add(36, at: later)
        precondition(sample.data(for: .week, now: later).counts == [36: 1] && sample.lifetime == 51)
        precondition(sample.career.keys.values.reduce(0, +) == 51 && sample.career.activeDays == 2)
        sample = PondLog.sample(now: now)
        precondition(sample.data(for: .today).total * 3 == sample.lifetime)
        precondition(sample.data(for: .week).counts.values.reduce(0, +) == sample.lifetime)
        precondition(sample.data(for: .lifetime).counts.values.reduce(0, +) == sample.lifetime)
        precondition(sample.career.streak == 0 && sample.career.activeDays == 3 && sample.career.bestDay == sample.lifetime / 3)
        precondition(sample.career.achievements["first"] != nil && sample.career.achievements["shortcuts"] != nil && sample.career.achievements["letters"] != nil)
        precondition(sample.career.species["fry"] != nil && sample.career.species["jelly"] != nil && sample.career.species["shortcut"] != nil)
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
        let legacyWithoutLifetime = try! JSONDecoder().decode(
            PondLog.self, from: Data(#"{"days":[],"career":{"keys":{"49":5}}}"#.utf8)
        )
        precondition(legacyWithoutLifetime.lifetime == 5 && legacyWithoutLifetime.career.keys[49] == 5)
        var lower = PondLog()
        for _ in 0..<5 { lower.add(0, at: now) }
        let merged = sample.merged(with: lower)
        precondition(merged.lifetime == sample.lifetime && merged.career.keys[0] == sample.career.keys[0] && merged.career.achievements.count == sample.career.achievements.count)
        let backupURL = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-backup-\(UUID()).json")
        try! JSONEncoder().encode(lower).write(to: backupURL)
        let restored = Pond(preview: true)
        try! restored.restoreBackup(from: backupURL)
        precondition(restored.log.lifetime == 5 && restored.log.career.keys == [0: 5] && restored.log.career.achievements["first"] != nil)
        let suite = "io.github.cykx-ok.caiyu-mac.check.\(UUID())"
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let unreadable = Data("not a pond archive".utf8)
        store.set(unreadable, forKey: Pond.storage)
        store.set(true, forKey: "caiyu.pond.auto")
        let protected = Pond(preview: false, storageDefaults: store, schedulesSaves: false)
        protected.save()
        precondition(protected.storageIssue != nil && store.data(forKey: Pond.storage) == unreadable)
        try! protected.restoreBackup(from: backupURL)
        protected.save()
        let reopened = Pond(preview: false, storageDefaults: store, schedulesSaves: false)
        precondition(reopened.log.lifetime == 5 && reopened.recoveryArchive == unreadable)
        precondition(store.bool(forKey: "caiyu.pond.auto"))
        reopened.pause()
        precondition(!store.bool(forKey: "caiyu.pond.auto"))
        try? FileManager.default.removeItem(at: backupURL)
        let test = Pond(preview: true)
        test.preview(sample)
        test.reset()
        precondition(!test.enabled && test.log.lifetime == 0 && test.log.days.isEmpty && test.log.career.achievements.isEmpty)
        print("Pond checks passed")
        return sample
    }

    private static func checkActivityStorage(in scratch: URL) {
        let suite = "io.github.cykx-ok.caiyu-mac.activity-check.\(UUID())"
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let key = LocalActivityLedger.storage
        let now = Date()
        let day = DailyActivity(day: now)
        func legacy(_ change: (inout DailyActivity) -> Void) -> Data {
            var value = day
            change(&value)
            return try! JSONEncoder().encode(["days": [day.id: value]])
        }
        let valid = legacy { $0.screenWakes = 1 }
        let future = Data("  {\"version\":2,\"days\":[]} \n".utf8)
        var futureDay = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(day)) as! [String: Any]
        futureDay["newField"] = 1
        let invalid = [
            Data([0xFF, 0, 0x7B]), future, Data(#"{"days":[],"extra":true}"#.utf8),
            Data(#"{"version":null,"days":[]}"#.utf8),
            try! JSONSerialization.data(withJSONObject: ["days": [day.id.timeIntervalSinceReferenceDate, futureDay]]),
            legacy { $0.hourlyActive.removeLast() }, legacy { $0.hourlyActive.append(0) },
            legacy { $0.hourlyActive[0] = -1; $0.hourlyActive[1] = 1 },
            legacy { $0.hourlyActive[23] = 7201; $0.activeSeconds = 7201 },
            legacy { $0.activeSeconds = 1 }, legacy { $0.screenWakes = -1 },
            legacy { $0.offlineSeconds = Int.max }, legacy { $0.uploaded = -1 },
            legacy { $0.idleSeconds = -1 }, legacy { $0.downloaded = Int.max },
            legacy { $0.disconnected = Int.max }, legacy { $0.id = $0.id.addingTimeInterval(1) },
            legacy { $0.apps["a"] = AppActivity(id: "b", name: "B") },
            legacy { $0.apps["a"] = AppActivity(id: "a", name: "A", activations: -1) }
        ]
        let export = scratch.appendingPathComponent("original.dat")
        for data in invalid {
            store.set(data, forKey: key)
            store.set(true, forKey: "activityTracking")
            store.set(true, forKey: "networkTracking")
            let model = Monitor(preview: true, activityDefaults: store)
            model.start()
            precondition(model.activityStorageIssue != nil && model.canClearActivityData)
            precondition(!model.recordsActivity && !model.recordsNetwork)
            precondition(store.data(forKey: key) == data && model.activityRecoveryArchive == data)
            model.trackingActivity = false
            model.trackingNetwork = false
            model.flushActivity()
            let paused = Monitor(preview: true, activityDefaults: store)
            paused.start()
            paused.flushActivity()
            precondition(!paused.trackingActivity && !paused.trackingNetwork && paused.activityRecoveryArchive == data)
            model.trackingActivity = true
            model.trackingNetwork = true
            model.sampleActivity(at: now, app: AppActivity(id: "a", name: "A"), idleSeconds: 0, activated: true)
            model.handleSleepEvent(NSWorkspace.screensDidWakeNotification, at: now)
            model.recordNetworkSample(at: now)
            model.flushActivity()
            try! model.exportActivityOriginal(to: export)
            precondition((try! Data(contentsOf: export)) == data && store.data(forKey: key) == data)
            precondition(model.activity.days.isEmpty && model.activityStorageIssue != nil && model.pathSession == nil)
            model.clearActivityData()
            model.flushActivity()
            precondition(store.object(forKey: key) == nil && !model.canClearActivityData && model.pathSession != nil)
            precondition(model.activityRecoveryArchive == nil && model.activityStorageIssue == nil)
            model.handleSleepEvent(NSWorkspace.screensDidWakeNotification, at: now)
            let reopened = Monitor(preview: true, activityDefaults: store)
            precondition(reopened.activity.dayFor(now).screenWakes == 1 && reopened.activityStorageIssue == nil)
        }
        store.set("not Data", forKey: key)
        let wrongType = Monitor(preview: true, activityDefaults: store)
        wrongType.flushActivity()
        precondition(wrongType.activityStorageIssue != nil && store.string(forKey: key) == "not Data")
        store.set(valid, forKey: key)
        let model = Monitor(preview: true, activityDefaults: store)
        precondition(model.activity.dayFor(now).screenWakes == 1 && store.data(forKey: key) == valid)
        store.set(future, forKey: key)
        model.flushActivity()
        precondition(model.activityRecoveryArchive == future && store.data(forKey: key) == future)
        print("Activity storage passed: \(invalid.count) protected archives, exact export, explicit clear, legacy and newer writer")
    }

    private static func checkActivitySampling() {
        let model = Monitor(preview: true)
        model.trackingActivity = true
        let midnight = Calendar.current.startOfDay(for: PondWorkstationPreview.referenceDate)
        let a = AppActivity(id: "a", name: "A")
        let b = AppActivity(id: "b", name: "B")
        func sample(_ offset: Double, _ app: AppActivity?, idle: Double = 0, switchApp: Bool = false) {
            model.sampleActivity(at: midnight.addingTimeInterval(offset), app: app,
                                 idleSeconds: idle, activated: switchApp)
        }
        sample(0, a)
        sample(0.75, b, switchApp: true)
        sample(1.25, a, switchApp: true)
        sample(1.75, b, switchApp: true)
        sample(2.25, nil, switchApp: true)
        sample(3.25, nil)
        let switched = model.activity.dayFor(midnight)
        precondition(switched.activeSeconds == 3 && switched.apps.count == 2)
        precondition(switched.apps["a"]?.seconds == 1 && switched.apps["a"]?.activations == 1)
        precondition(switched.apps["b"]?.seconds == 1 && switched.apps["b"]?.activations == 2)
        model.clearActivityData()
        sample(4, a)
        sample(4.75, a)
        precondition(model.activity.days.isEmpty)
        model.trackingActivity = false
        sample(6, b, switchApp: true)
        model.trackingActivity = true
        sample(7, a)
        sample(7.5, a)
        precondition(model.activity.days.isEmpty)
        model.handleSleepEvent(NSWorkspace.willSleepNotification)
        sample(9, b, switchApp: true)
        model.handleSleepEvent(NSWorkspace.didWakeNotification)
        sample(12, b)
        sample(12.5, b)
        sample(120, b)
        precondition(model.activity.days.isEmpty)
        model.handleSleepEvent(NSWorkspace.screensDidSleepNotification)
        sample(121, a)
        model.handleSleepEvent(NSWorkspace.screensDidWakeNotification, at: midnight)
        precondition(model.activity.dayFor(midnight).screenWakes == 1 && model.activity.dayFor(midnight).activeSeconds == 0)

        model.clearActivityData()
        sample(-4, a, idle: 298)
        sample(6, b, idle: 308, switchApp: true)
        sample(16, b, idle: 3)
        let yesterday = model.activity.dayFor(midnight.addingTimeInterval(-1))
        let today = model.activity.dayFor(midnight)
        precondition(yesterday.activeSeconds == 2 && yesterday.hourlyActive[23] == 2 && yesterday.idleSeconds == 2)
        precondition(yesterday.apps["a"]?.seconds == 2 && yesterday.apps["b"] == nil)
        precondition(today.activeSeconds == 3 && today.hourlyActive[0] == 3 && today.idleSeconds == 13)
        precondition(today.apps["b"]?.seconds == 3 && today.apps["b"]?.activations == 1)
        sample(3597, a)
        sample(3603, b)
        precondition(model.activity.dayFor(midnight).hourlyActive.prefix(2).elementsEqual([6, 3]))
        let restored = try! JSONDecoder().decode(LocalActivityLedger.self, from: JSONEncoder().encode(model.activity))
        precondition(restored.days.count == 2 && restored.dayFor(midnight).apps["a"]?.seconds == 6)
        model.clearActivityData()
        sample(12, a)
        sample(11, b)
        sample(14, a, idle: .infinity)
        let unknown = model.activity.dayFor(midnight)
        precondition(unknown.activeSeconds == 0 && unknown.idleSeconds == 3 && unknown.apps.isEmpty)
        print("Activity intervals passed: previous app, fractions, idle threshold, hour/day, pause, clear and sleep")
    }

    private static func checkInsights() {
        let now = PondWorkstationPreview.referenceDate
        let calendar = Calendar.current
        var ledger = LocalActivityLedger()
        for offset in [-30, -29, -7, -6, 0, 1] {
            var day = DailyActivity(day: calendar.date(byAdding: .day, value: offset, to: now)!)
            day.activeSeconds = 60
            day.hourlyActive[9] = 60
            day.apps["a"] = AppActivity(id: "a", name: offset == 0 ? "新名称" : "旧名称", seconds: 40, activations: 1)
            for id in ["c", "b"] {
                day.apps[id] = AppActivity(id: id, name: "同名", seconds: 10, activations: 2)
            }
            day.downloaded = DailyActivity.byteLimit
            day.uploaded = 3
            day.peakDown = Double(abs(offset))
            day.peakUp = 4
            day.offlineSeconds = 11
            day.disconnected = 1
            ledger.days[day.id] = day
        }
        let data = try! JSONEncoder().encode(ledger)
        let restored = try! JSONDecoder().decode(LocalActivityLedger.self, from: data)
        for (range, count, peak) in [(InsightRange.today, 1, 0.0), (.week, 2, 6.0), (.month, 4, 29.0)] {
            let totals = InsightSummary(restored, ending: now, range: range)
            precondition(totals.apps["a"]?.name == "新名称" && totals.apps["a"]?.seconds == 40 * count)
            precondition(totals.apps["b"]?.activations == 2 * count)
            precondition(totals.apps.workSeconds(for: ["a", "b"]) == 50 * count)
            precondition(totals.ranked(bySwitches: false).map(\.id) == ["a", "b", "c"])
            precondition(totals.ranked(bySwitches: true).map(\.id) == ["b", "c", "a"])
            precondition(totals.downloaded == DailyActivity.byteLimit * count && totals.uploaded == 3 * count)
            precondition(totals.hasTraffic && totals.peakDown == peak && totals.peakUp == 4)
            precondition(totals.disconnected == count && totals.offlineSeconds == count * 11)
        }
        var zero = LocalActivityLedger()
        precondition(!InsightSummary(zero, ending: now, range: .today).hasTraffic)
        precondition(zero.recordNetwork(down: 0, up: 0, now: now, rates: (0, 0)))
        precondition(InsightSummary(zero, ending: now, range: .today).hasTraffic)
        precondition(!zero.recordNetwork(down: 0, up: 0, now: now, rates: (0, 0)))
        let preview = Monitor(preview: true)
        PondSnapshotAudit.loadInsights(into: preview, date: now)
        precondition(InsightSummary(preview.activity, ending: now, range: .today).ranked(bySwitches: false).count > 5)
        for tab in InsightTab.allCases {
            preview.navigateToInsights(tab)
            precondition(preview.page == AppPage.activity && preview.insightTab == tab)
        }
        let suite = "io.github.cykx-ok.caiyu-mac.work-check.\(UUID())"
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let local = Monitor(preview: true, activityDefaults: store)
        local.trackingActivity = true
        local.activity = restored
        local.toggleWorkApp("unknown")
        precondition(local.workApps.isEmpty)
        local.toggleWorkApp("a")
        precondition(Monitor(preview: true, activityDefaults: store).workApps == ["a"])
        local.trackingActivity = false
        local.toggleWorkApp("b")
        precondition(local.workApps == ["a"] && local.canClearActivityData)
        local.clearActivityData()
        precondition(Monitor(preview: true, activityDefaults: store).workApps.isEmpty)
        var signal = WiFiWindow()
        signal.add(-45, now: now)
        precondition(signal.swing == nil)
        signal.add(-59, now: now.addingTimeInterval(5))
        precondition(signal.current == -59 && signal.swing == 14)
        signal.add(-60, now: now.addingTimeInterval(121))
        precondition(signal.swing == 1)
        signal.add(0, now: now.addingTimeInterval(125))
        precondition(signal.current == nil && signal.swing == nil)
        signal.add(WiFiWindow.readSignal(), now: Date())
        print("Wi-Fi signal clock:", signal.current == nil ? "not available" : "available")
        print("Work app labels, persistence, clear and rolling RSSI window passed")
        let idle = ActivityFormatting.idleSeconds()
        print("Local idle clock:", idle.isFinite && idle < .greatestFiniteMagnitude ? "available" : "unavailable")
        print("Insights passed: calendar boundaries, ties, full ranking, navigation, byte bounds, peaks and measured zero")
    }

    private static func checkNetworkCounters() {
        let live = InterfaceTraffic.snapshot()
        print("NET_RT_IFLIST2 64-bit snapshot:", live.map { "\($0.count) eligible interfaces" } ?? "unavailable")
        for malformed in [Data([1, 0]), Data([0, 0, 0, 0]), Data([4, 0, 5, 18]), Data([8, 0, 5, 18])] {
            precondition(malformed.withUnsafeBytes(InterfaceTraffic.parse) == nil)
        }
        var usage = Usage()
        let boundary = UInt64(UInt32.max)
        let first = InterfaceTraffic(index: 1, down: boundary - 7, up: 100)
        let other = InterfaceTraffic(index: 2, down: 90_000, up: 80_000)
        usage.sampleNetwork(["en0": first], at: 0)
        precondition(!usage.hasRate)
        precondition(usage.takeNetworkDelta() == (0, 0))
        let next = InterfaceTraffic(index: 1, down: boundary + 9, up: 108)
        usage.sampleNetwork(["en0": next, "en1": other], at: 2)
        precondition(usage.hasRate && usage.networkDown == 8 && usage.networkUp == 4)
        precondition(usage.takeNetworkDelta() == (16, 8) && usage.takeNetworkDelta() == (0, 0))
        let reset = InterfaceTraffic(index: 1, down: 10, up: 110)
        let continuous = InterfaceTraffic(index: 2, down: 90_100, up: 80_040)
        usage.sampleNetwork(["en0": reset, "en1": continuous], at: 4)
        precondition(usage.takeNetworkDelta() == (100, 42))
        let resumed = InterfaceTraffic(index: 1, down: 20, up: 114)
        usage.sampleNetwork(["en0": resumed], at: 6)
        precondition(usage.takeNetworkDelta() == (10, 4))
        usage.sampleNetwork(["en0": other, "en1": continuous], at: 8)
        precondition(!usage.hasRate)
        precondition(usage.takeNetworkDelta() == (0, 0))
        usage.sampleNetwork(["en0": InterfaceTraffic(index: 2, lastChange: 5, down: 100_000, up: 90_000)], at: 10)
        precondition(usage.takeNetworkDelta() == (0, 0))
        usage.sampleNetwork(nil, at: 12)
        usage.sampleNetwork(["en0": InterfaceTraffic(index: 2, down: UInt64.max - 2, up: UInt64.max)], at: 14)
        precondition(usage.takeNetworkDelta() == (0, 0))
        usage.sampleNetwork(["en0": other], at: 16)
        precondition(!usage.hasRate)
        precondition(usage.takeNetworkDelta() == (0, 0))
        usage.sampleNetwork(["en0": continuous], at: 18)
        precondition(usage.networkDownBytes == 100 && usage.networkUpBytes == 40)
        usage.sampleNetwork(nil, at: 20)
        precondition(!usage.hasRate)
        precondition(usage.networkDown == 0 && usage.networkUp == 0 && usage.takeNetworkDelta() == (0, 0))
        usage.sampleNetwork(["en0": other], at: 22)
        usage.sampleNetwork(["en0": continuous], at: 60)
        precondition(usage.takeNetworkDelta() == (0, 0))
        usage.sampleNetwork([:], at: 62)
        usage.sampleNetwork(["en0": InterfaceTraffic(index: 2, down: 130_000, up: 98_000)], at: 64)
        precondition(usage.takeNetworkDelta() == (0, 0))
        var ledger = LocalActivityLedger()
        let date = PondWorkstationPreview.referenceDate
        ledger.recordNetwork(down: 1024, up: 512, now: date)
        ledger.recordNetwork(down: UInt64.max, up: UInt64.max, now: date)
        precondition(ledger.days.values.first?.downloaded == 1024 && ledger.days.values.first?.uploaded == 512)
        print("Network counters passed: 4 GiB crossing, per-interface reset/replacement, missing samples and rollback")
    }

    private static func checkNetworkLifecycle() {
        let suite = "io.github.cykx-ok.caiyu-mac.path-check.\(UUID())"
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let model = Monitor(preview: true, activityDefaults: store)
        model.start()
        let midnight = Calendar.current.startOfDay(for: PondWorkstationPreview.referenceDate)
        let online = NetworkConnection(available: true, interface: "Wi‑Fi")
        let offline = NetworkConnection(available: false, interface: "test")
        model.page = AppPage.activity
        precondition(model.pathSession == nil)
        model.popoverVisible = true
        let closed = model.pathSession!
        model.popoverVisible = false
        precondition(model.pathSession == nil)
        model.popoverVisible = true
        model.receiveNetworkPath(online, session: closed)
        precondition(model.networkConnection == NetworkConnection())
        model.menuBarNetwork = true
        model.popoverVisible = false
        precondition(model.pathSession != nil)
        model.menuBarNetwork = false
        precondition(model.pathSession == nil)
        model.trackingNetwork = true
        let session = model.pathSession!
        model.receiveNetworkPath(online, session: session, at: midnight.addingTimeInterval(-4))
        precondition(model.networkMenuTitle == "采样中")
        let steady = ["en0": InterfaceTraffic(index: 1, down: 1024, up: 2048)]
        model.usage.sampleNetwork(steady, at: 20)
        model.usage.sampleNetwork(steady, at: 22)
        precondition(model.networkMenuTitle == "↓0B\n↑0B")
        model.receiveNetworkPath(offline, session: session, at: midnight.addingTimeInterval(-2))
        precondition(model.networkMenuTitle == "未连接" && !model.rateAvailable)
        model.recordNetworkSample(at: midnight.addingTimeInterval(0.75))
        model.receiveNetworkPath(online, session: session, at: midnight.addingTimeInterval(2.25))
        precondition(model.networkMenuTitle == "采样中")
        let prior = model.activity.dayFor(midnight.addingTimeInterval(-1))
        let today = model.activity.dayFor(midnight)
        precondition(prior.offlineSeconds == 2 && prior.disconnected == 1)
        precondition(today.offlineSeconds == 2 && today.disconnected == 0)
        func counters(_ count: UInt64, _ time: Double) {
            model.usage.sampleNetwork(["en0": InterfaceTraffic(index: 1, down: count, up: count)], at: time)
        }
        counters(100, 0)
        counters(110, 2)
        precondition(model.usage.networkDownBytes == 10)
        model.clearActivityData()
        precondition(model.networkHistory.isEmpty && model.usage.networkDownBytes == 0 && model.usage.networkUp == 0)
        model.receiveNetworkPath(offline, session: session, at: midnight)
        precondition(model.networkConnection == NetworkConnection())
        model.receiveNetworkPath(offline, session: model.pathSession!, at: midnight)
        counters(500, 4)
        model.recordNetworkSample(at: midnight.addingTimeInterval(0.75))
        precondition(model.activity.days.isEmpty)
        counters(530, 6)
        model.trackingNetwork = false
        precondition(model.usage.networkUpBytes == 0 && model.usage.networkDown == 0 && model.pathSession == nil)
        counters(900, 8)
        model.trackingNetwork = true
        counters(1_000, 10)
        model.recordNetworkSample(at: midnight)
        precondition(model.activity.days.isEmpty)
        counters(1_050, 12)
        model.recordNetworkSample(at: midnight)
        model.recordNetworkSample(at: midnight)
        model.handleSleepEvent(NSWorkspace.willSleepNotification)
        precondition(model.pathSession == nil)
        model.handleSleepEvent(NSWorkspace.didWakeNotification)
        counters(9_000, 14)
        model.recordNetworkSample(at: midnight)
        precondition(model.activity.dayFor(midnight).downloaded == 50 && model.activity.dayFor(midnight).uploaded == 50)
        model.trackingNetwork = false
        checkAlertFeedback(model)
        print("Network lifecycle passed: path boundaries, stale callbacks, pending bytes, sleep and foreground alert feedback")
    }

    private static func checkAlertFeedback(_ model: Monitor) {
        precondition(NetworkAlertDelegate.presentation(for: NetworkAlertDelegate.prefix + "test").contains(.banner))
        precondition(NetworkAlertDelegate.presentation(for: "other").isEmpty)
        model.networkAlerts = true
        precondition(model.pathSession != nil)
        let stale = model.alertSession
        model.networkAlerts = false
        model.networkAlerts = true
        model.finishAlertAuthorization(granted: false, error: nil, session: stale)
        precondition(model.networkAlerts && model.networkAlertMessage.isEmpty)
        model.finishAlertAuthorization(granted: false, error: nil, session: model.alertSession)
        // 断网提醒默认开启：缺少通知权限时保留开启意图并给出说明，路径监测继续工作。
        precondition(model.networkAlerts && !model.networkAlertMessage.isEmpty && model.pathSession != nil)
        let failure = NSError(domain: "Check", code: 1, userInfo: [NSLocalizedDescriptionKey: "test-error"])
        model.finishAlertAuthorization(granted: false, error: failure, session: model.alertSession)
        precondition(model.networkAlerts && model.networkAlertMessage.contains("test-error"))
        model.finishAlertAuthorization(granted: true, error: nil, session: model.alertSession)
        precondition(model.networkAlerts && model.networkAlertMessage.isEmpty)
        model.finishAlertDelivery(error: failure, session: model.alertSession)
        precondition(model.networkAlertMessage.contains("test-error"))
        model.finishAlertDelivery(error: nil, session: stale)
        precondition(!model.networkAlertMessage.isEmpty)
        model.networkAlerts = false
    }

    @MainActor static func run() {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-check-\(UUID().uuidString)", isDirectory: true)
        try! FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: scratch) }
        checkActivityStorage(in: scratch)
        checkActivitySampling()
        checkInsights()
        checkNetworkCounters()
        checkNetworkLifecycle()
        if CommandLine.arguments.contains("--activity-only") { return }
        let model = Monitor(preview: true)
        precondition(!model.trackingActivity && !model.trackingNetwork && !model.networkAlerts && !model.menuBarNetwork && !model.menuClickOverview)
        model.power = Power.read()
        model.usage.sample()
        Thread.sleep(forTimeInterval: 1)
        model.usage.sample()
        print(model.power, "CPU:", model.usage.cpu as Any, "Memory:", model.usage.memory as Any,
              "Disk:", model.usage.disk as Any, Usage.rate(model.usage.networkDown), Usage.rate(model.usage.networkUp))
        print(model.fan.reading as Any)
        print("Temperatures:", TemperatureReader().sample())
        let realKernel = KernelReading.read()
        print("Kernel:", realKernel.releaseText, realKernel.uptimeText, realKernel.loadText, realKernel.memoryText, realKernel.swapText, realKernel.thermal)
        var detailSampler = CoreSampler()
        _ = detailSampler.sampleDetailed()
        Thread.sleep(forTimeInterval: 0.3)
        let realCores = detailSampler.sampleDetailed()
        print("Core split:", realCores.kernel as Any, realCores.user as Any, realCores.idle as Any, "cores:", realCores.cores.count)
        precondition(TemperatureReader.group("Keyboard Backlight") == nil)
        precondition(TemperatureReader.group("Keyboard Temp Sensor") == "键盘")
        precondition(TemperatureReader.group("Apple Internal Keyboard / Trackpad") == nil)
        precondition(TemperatureReader.group("PMU tdie8") == "CPU" && TemperatureReader.group("PMU2 tdie1") == "CPU")
        precondition(TemperatureReader.group("PMU tdev5") == nil && TemperatureReader.group("PMU2 tcal") == nil)
        precondition(TemperatureReader.group("NAND CH0 temp") == "闪存" && TemperatureReader.group("gas gauge battery") == "电池")
        precondition(TemperatureReader.visibleKeys(in: ["CPU": 46.5, "电池": 31.1, "GPU": 0]) == ["CPU", "电池"])
        precondition(TemperatureReader.visibleKeys(in: ["CPU": .nan, "GPU": 130]) == [])
        DeviceTabCheck.run()
        HardwareCheck.run()
        OnboardingCheck.run()
        WiFiLabCheck.run()
        PondListenerCheck.run()
        WindowLabCheck.run()
        ScreenshotLabCheck.run()
        WidgetCenterCheck.run()
        MenuBarOrganizerCheck.run()
        HotKeyManager.selfCheck()
        ProcessSampler.selfCheck()
        CommandCenterCheck.run()
        let defaultsSuite = "io.github.cykx-ok.caiyu-mac.boot-check.\(UUID())"
        let bootStore = UserDefaults(suiteName: defaultsSuite)!
        defer { bootStore.removePersistentDomain(forName: defaultsSuite) }
        precondition(BootDefaults.flag("activityTracking", in: bootStore, fresh: true))
        precondition(!BootDefaults.flag("activityTracking", in: bootStore, fresh: false))
        bootStore.set(false, forKey: "activityTracking")
        precondition(!BootDefaults.flag("activityTracking", in: bootStore, fresh: true))
        precondition(Pond.wantsAuto(in: bootStore))
        bootStore.set(false, forKey: Pond.autoKey)
        precondition(!Pond.wantsAuto(in: bootStore))
        let sample = FanReading(index: 0, actual: 3500, minimum: 1200, maximum: 7200, mode: 0, target: 4000, override: nil)
        precondition(sample.automatic && sample.allows(1200) && sample.allows(3500) && sample.allows(7200))
        precondition(!sample.allows(1199) && !sample.allows(7201) && sample.clamped(900) == 1200 && sample.clamped(9000) == 7200)
        let manualFan = FanReading(index: 0, actual: 5000, minimum: 1200, maximum: 7200, mode: 1, target: 5000, override: nil)
        precondition(!manualFan.automatic && manualFan.manual && manualFan.allows(3000))
        precondition(Usage.rate(0) == "0 B/s" && Usage.rate(512) == "512 B/s" && Usage.rate(1024) == "1.0 KB/s")
        precondition(Usage.rate(2 * 1048576) == "2.0 MB/s")
        precondition(Usage.compactRate(0) == "0B/s" && Usage.compactRate(1024) == "1K/s" &&
                     Usage.compactRate(1_048_576) == "1.0M/s")
        var activity = LocalActivityLedger()
        activity.recordInterval(seconds: 42, app: nil, idle: false, now: PondWorkstationPreview.referenceDate)
        activity.recordInterval(seconds: 60, app: nil, idle: true, now: PondWorkstationPreview.referenceDate)
        activity.recordActivation(id: "org.example.editor", name: "编辑器", now: PondWorkstationPreview.referenceDate)
        activity.recordWake(now: PondWorkstationPreview.referenceDate)
        activity.recordNetwork(down: 1024, up: 2048, now: PondWorkstationPreview.referenceDate)
        activity.recordPath(available: false, elapsed: 5, changed: true, now: PondWorkstationPreview.referenceDate)
        activity.recordPath(available: false, elapsed: 10, changed: false, now: PondWorkstationPreview.referenceDate)
        let activityDay = activity.days.values.first!
        precondition(activityDay.activeSeconds == 30 && activityDay.idleSeconds == 30)
        precondition(activityDay.hourlyActive.reduce(0, +) == 30)
        precondition(activityDay.apps["org.example.editor"]?.name == "编辑器" &&
                     activityDay.apps["org.example.editor"]?.activations == 1)
        precondition(activityDay.screenWakes == 1 && activityDay.downloaded == 1024 && activityDay.uploaded == 2048)
        precondition(activityDay.disconnected == 1 && activityDay.offlineSeconds == 15)
        var retained = LocalActivityLedger()
        for offset in -31...0 {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: PondWorkstationPreview.referenceDate)!
            retained.recordWake(now: day)
        }
        precondition(retained.days.count == 30 && retained.days.keys.min() == Calendar.current.date(
            byAdding: .day, value: -29, to: Calendar.current.startOfDay(for: PondWorkstationPreview.referenceDate)
        ))
        let restoredActivity = try! JSONDecoder().decode(LocalActivityLedger.self, from: JSONEncoder().encode(activity))
        let restoredDay = restoredActivity.days.values.first!
        precondition(restoredDay.activeSeconds == 30 && restoredDay.idleSeconds == 30 && restoredDay.screenWakes == 1)
        precondition(restoredDay.apps["org.example.editor"]?.activations == 1)
        precondition(ActivityFormatting.duration(3661) == "1 小时 1 分" && ActivityFormatting.bytes(1_048_576) == "1.0 MB")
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
        model.ingestClipboard("source-check", source: "终端")
        precondition(model.clipboardSources["source-check"] == "终端")
        precondition(model.history.first == "source-check")
        model.removeHistory("source-check")
        precondition(model.clipboardSources["source-check"] == nil)
        model.clearHistory()
        model.pinned = ["pin-only"]
        model.togglePin("pin-only")
        precondition(model.pinned.isEmpty && model.history == ["pin-only"])
        model.clearHistory()
        precondition(model.history.isEmpty && model.pinned.isEmpty)
        model.fan.preview = FanReading(index: 0, actual: 1209, minimum: 1199, maximum: 7199, mode: 0, target: 0, override: nil)
        model.fan.previewHistory = [1150, 1172, 1166, 1188, 1175, 1196, 1192, 1209]
        model.fan.refresh()
        precondition(model.fan.history.count == 8 && model.fan.history.last == 1209)
        let pond = checkPond()
        PondSnapshotAudit.loadInsights(into: model, date: PondWorkstationPreview.referenceDate)
        let initial = model.light
        defer {
            model.light = initial
            model.fan.preview = nil
            model.fan.previewHistory = nil
        }
        for light in [true, false] {
            model.light = light
            let theme = light ? "day" : "night"
            for page in AppPage.all {
                render(Dashboard(model: model, page: .constant(page), pondTab: .constant(0)), "\(theme)-\(page)")
            }
            render(Dashboard(model: model, page: .constant(AppPage.activity), pondTab: .constant(0)), "\(theme)-insights")
            let savedHistory = model.history
            let savedPinned = model.pinned
            model.history = [
                "https://github.com/cykx-ok/caiyu-mac/releases/latest",
                "菜鱼 Mac 小助手：硬件与内核、键盘记录、网络状态、应用时长与更顺手的桌面组件。",
                "swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu",
                "今天下午三点开产品评审会，记得带上最新截图。",
                "brew install --cask caiyu-assistant",
            ]
            model.clipboardSources = [
                "https://github.com/cykx-ok/caiyu-mac/releases/latest": "Safari",
                "菜鱼 Mac 小助手：硬件与内核、键盘记录、网络状态、应用时长与更顺手的桌面组件。": "备忘录",
                "swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu": "终端",
                "今天下午三点开产品评审会，记得带上最新截图。": "微信",
                "brew install --cask caiyu-assistant": "终端",
            ]
            model.pinned = ["swiftc -O -parse-as-library Sources/*.swift -o build/Caiyu"]
            render(Dashboard(model: model, page: .constant(AppPage.clipboard), pondTab: .constant(0)), "\(theme)-clipboard")
            model.history = savedHistory
            model.pinned = savedPinned
            model.pond.preview(PondLog())
            render(Dashboard(model: model, page: .constant(AppPage.keyboard), pondTab: .constant(0)), "\(theme)-keyboard")
            model.pond.preview(pond)
            for tab in 0...4 {
                model.pondTab = tab
                render(Dashboard(model: model, page: .constant(AppPage.keyboard), pondTab: .constant(tab)), "\(theme)-\(6 + tab)")
            }
            let initialLayout = model.keyboardLayout
            model.keyboardLayout = 1
            render(Dashboard(model: model, page: .constant(AppPage.keyboard), pondTab: .constant(1)), "\(theme)-\(6 + 5)")
            model.keyboardLayout = initialLayout
            model.pondTab = 0
            render(ResourceCard(model: model), "\(theme)-widget-resource")
            render(NetworkCard(model: model), "\(theme)-widget-network")
            render(BatteryCard(model: model), "\(theme)-widget-battery")
            render(ScreenCard(model: model), "\(theme)-widget-screen")
            let demoDate = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9, minute: 41))!
            render(ClockWidget(model: model, fixedDate: demoDate), "\(theme)-widget-clock")
            render(Dashboard(model: model, page: .constant(AppPage.widgets), pondTab: .constant(0)), "\(theme)-widgets")
            render(Dashboard(model: model, page: .constant(AppPage.battery), pondTab: .constant(0), startSettings: true), "\(theme)-settings")
            render(PondScene(light: light, stage: 6).frame(width: 236, height: 144).background(model.background), "\(theme)-scene")
            render(VStack {
                HStack { Art.fish.resizable().scaledToFit().frame(width: 90); Art.current.resizable().frame(width: 90, height: 30) }
                Text("fish: \(Bundle.main.path(forResource: "fish", ofType: "png") != nil ? "bundled" : "missing")").font(.caption)
            }.frame(width: 300, height: 120).background(model.background), "\(theme)-assets")
            do {
                let poster = ReportPoster(light: light, snapshot: PondWeekSnapshot(log: pond), sample: true)
                try ReportExport.write(poster, to: URL(fileURLWithPath: "build/report-\(theme).png"), scale: 1)
                let url = scratch.appendingPathComponent("report-\(theme).png")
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
