import AppKit
import ApplicationServices
import CryptoKit
import Security
import UserNotifications

// MARK: - 0.11 状态持久化、剪贴板保险库与增强

private struct ClipboardVaultPayload: Codable {
    var history: [String]
    var pinned: [String]
}

private enum ClipboardVault {
    static let service = "io.github.cykx-ok.caiyu-mac.clipboard"
    static let account = "vault-key"

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Caiyu", isDirectory: true)
    }

    static var file: URL { folder.appendingPathComponent("clipboard.sealed") }

    static func key() -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data, data.count == 32 {
            return SymmetricKey(data: data)
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { return nil }
        let data = Data(bytes)
        var add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecDuplicateItem {
            SecItemDelete(query as CFDictionary)
            SecItemAdd(add as CFDictionary, nil)
        }
        _ = add
        return SymmetricKey(data: data)
    }

    static func seal(_ payload: ClipboardVaultPayload) -> Data? {
        guard let key = key(), let clear = try? JSONEncoder().encode(payload),
              let box = try? AES.GCM.seal(clear, using: key), let combined = box.combined else { return nil }
        return combined
    }

    static func open(_ data: Data) -> ClipboardVaultPayload? {
        guard let key = key(), let box = try? AES.GCM.SealedBox(combined: data),
              let clear = try? AES.GCM.open(box, using: key) else { return nil }
        return try? JSONDecoder().decode(ClipboardVaultPayload.self, from: clear)
    }

    static func remove() {
        try? FileManager.default.removeItem(at: file)
    }
}

extension Monitor {
    func saveExtended<T: Encodable>(_ name: String, _ value: T) {
        guard preferences != nil else { return }
        guard let data = try? JSONEncoder().encode(value) else { return }
        preferences?.set(data, forKey: "caiyu.ext.\(name)")
    }

    // MARK: 剪贴板保险库

    func loadClipboardVault() {
        guard !clipboardVaultLoaded else { return }
        clipboardVaultLoaded = true
        guard clipboardPersist, let data = try? Data(contentsOf: ClipboardVault.file),
              let payload = ClipboardVault.open(data) else { return }
        history = Array(payload.history.prefix(50))
        pinned = Array(payload.pinned)
        clipboardSources.removeAll()
    }

    func persistClipboardVault() {
        guard preferences != nil, !pond.isPreview else { return }
        guard clipboardPersist else { removeClipboardVault(); return }
        let payload = ClipboardVaultPayload(history: Array(history.prefix(50)), pinned: pinned)
        guard let data = ClipboardVault.seal(payload) else { return }
        do {
            try FileManager.default.createDirectory(at: ClipboardVault.folder, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            try data.write(to: ClipboardVault.file, options: [.atomic])
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: ClipboardVault.file.path)
        } catch {
            // 保险库不可写时保持内存态，不影响复制历史使用。
        }
    }

    func removeClipboardVault() {
        ClipboardVault.remove()
    }

    func toggleClipboardPause() {
        clipboardPaused.toggle()
    }

    func addClipboardSnippet(title: String, body: String) {
        let clean = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clipboardSnippets.count < 40 else { return }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        clipboardSnippets.insert(ClipboardSnippet(title: name.isEmpty ? String(clean.prefix(18)) : name, body: clean), at: 0)
    }

    func removeClipboardSnippet(_ id: UUID) {
        clipboardSnippets.removeAll { $0.id == id }
    }

    func enqueuePasteStack(_ text: String) {
        clipboardPasteStack.removeAll { $0 == text }
        clipboardPasteStack.append(text)
        if clipboardPasteStack.count > 20 { clipboardPasteStack.removeFirst(clipboardPasteStack.count - 20) }
    }

    /// 依次复制粘贴栈中的下一项；需要辅助功能权限才能向当前应用发送 ⌘V。
    func pasteNextFromStack() {
        guard let next = clipboardPasteStack.first else { message = "粘贴栈为空。"; return }
        clipboardPasteStack.removeFirst()
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(next, forType: .string)
        lastChange = board.changeCount
        guard AXIsProcessTrusted() else {
            message = "已复制下一项；发送 ⌘V 需要辅助功能权限。"
            return
        }
        NSApp.hide(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            let source = CGEventSource(stateID: .hidSystemState)
            let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
            let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
            down?.flags = .maskCommand
            up?.flags = .maskCommand
            down?.post(tap: .cghidEventTap)
            up?.post(tap: .cghidEventTap)
        }
    }

    // MARK: 统一提醒中心

    func evaluateAlerts(now: Date = Date()) {
        guard preferences != nil, !pond.isPreview else { return }
        let rules = alertRules
        func fire(_ kind: String, _ title: String, _ detail: String, severity: Int = 1) {
            if let last = alertLastFired[kind], now.timeIntervalSince(last) < max(60, rules.cooldownSeconds) { return }
            alertLastFired[kind] = now
            alertLog.insert(AlertEvent(date: now, kind: kind, title: title, detail: detail, severity: severity), at: 0)
            if alertLog.count > 80 { alertLog.removeLast(alertLog.count - 80) }
            guard rules.allows(now) else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = detail
            content.sound = nil
            let request = UNNotificationRequest(identifier: "caiyu.alert.\(kind).\(Int(now.timeIntervalSince1970))",
                                                content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
        if rules.cpuEnabled, let cpu = usage.cpu, Double(cpu) >= rules.cpuThreshold {
            fire("cpu", "CPU 占用偏高", "当前 \(cpu)% · 阈值 \(Int(rules.cpuThreshold))%")
        }
        if rules.memoryEnabled, let memory = usage.memory, Double(memory) >= rules.memoryThreshold {
            fire("memory", "内存占用偏高", "当前 \(memory)% · 阈值 \(Int(rules.memoryThreshold))%")
        }
        if rules.diskEnabled, let disk = usage.disk, Double(disk) >= rules.diskThreshold {
            fire("disk", "磁盘空间偏紧", "已用 \(disk)% · 阈值 \(Int(rules.diskThreshold))%")
        }
        if rules.batteryLowEnabled, power.state == "使用电池", let lower = power.charge.split(separator: "%").first.flatMap({ Double($0) }),
           lower <= rules.batteryLowThreshold {
            fire("batteryLow", "电量偏低", "当前 \(Int(lower))% · 已接通电源或降低负载")
        }
        if let batteryTemp = temperatures["电池"] {
            if rules.batteryTempEnabled, batteryTemp >= rules.batteryTempThreshold {
                fire("batteryTemp", "电池温度偏高", String(format: "当前 %.1f °C · 阈值 %.0f °C", batteryTemp, rules.batteryTempThreshold), severity: 2)
            }
            if batteryPlan.tempWarnEnabled, batteryTemp >= batteryPlan.highTemp || batteryTemp <= batteryPlan.lowTemp {
                fire("batteryPlanTemp", "电池温度超出养护区间", String(format: "当前 %.1f °C · 建议 %.0f–%.0f °C", batteryTemp, batteryPlan.lowTemp, batteryPlan.highTemp))
            }
        }
        if rules.thermalEnabled {
            let thermal = ProcessInfo.processInfo.thermalState
            if thermal == .serious || thermal == .critical {
                fire("thermal", "系统热状态偏高", thermal == .critical ? "系统处于临界热状态，请降低负载" : "系统处于严重热状态，建议暂停高负载任务", severity: 2)
            }
        }
        if rules.fanFallbackEnabled, fan.message.contains("机身温度偏高") {
            fire("fanFallback", "风扇已自动恢复系统调速", fan.message)
        }
    }

    func clearAlertLog() { alertLog = [] }

    func testAlert() {
        guard preferences != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = "菜鱼提醒中心测试"
        content.body = "提醒会留在下方记录里；通知权限关闭时只记录不弹窗。"
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "caiyu.alert.test.\(UUID().uuidString)", content: content, trigger: nil))
        alertLog.insert(AlertEvent(date: Date(), kind: "test", title: "测试提醒", detail: "手动触发，用于检查提醒样式。"), at: 0)
        if alertLog.count > 80 { alertLog.removeLast(alertLog.count - 80) }
    }

    // MARK: 电池养护与健康趋势

    var batteryTemperature: Double? { temperatures["电池"] }

    private func dayKey(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    func recordBatteryHealthIfNeeded() {
        guard preferences != nil, !pond.isPreview else { return }
        let raw = power.health.replacingOccurrences(of: "%", with: "")
        guard let health = Double(raw), health > 0, health <= 120 else { return }
        let cycles = Int(power.cycles) ?? batteryHealthHistory.last?.cycles ?? 0
        let key = dayKey()
        var list = batteryHealthHistory
        if let index = list.firstIndex(where: { $0.day == key }) {
            if list[index].health == health && list[index].cycles == cycles { return }
            list[index] = BatteryHealthPoint(day: key, health: health, cycles: cycles)
        } else {
            list.append(BatteryHealthPoint(day: key, health: health, cycles: cycles))
        }
        if list.count > 90 { list.removeFirst(list.count - 90) }
        batteryHealthHistory = list
    }

    func applyBatteryPlanIfNeeded() {
        guard preferences != nil, !pond.isPreview, !applying else { return }
        let plan = batteryPlan
        guard plan.enabled, plan.scheduled, AXIsProcessTrusted() else { return }
        let now = Date()
        let key = dayKey(now)
        guard plan.lastAppliedDay != key else { return }
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        let target = plan.scheduledHour * 60 + plan.scheduledMinute
        let current = hour * 60 + minute
        guard current >= target && current < target + 6 else { return }
        var updated = batteryPlan
        updated.lastAppliedDay = key
        batteryPlan = updated
        Charge.apply(plan.limit, model: self)
    }

    func applyBatteryPlanNow() {
        guard batteryPlan.enabled else { message = "先开启充电养护计划。"; return }
        Charge.apply(batteryPlan.limit, model: self)
    }

    var batteryHealthDelta: Double? {
        guard let first = batteryHealthHistory.first, let last = batteryHealthHistory.last, batteryHealthHistory.count > 1 else { return nil }
        return last.health - first.health
    }

    // MARK: 菜单栏三分区、排序、预设与拥挤预警

    func setMenuBarSection(_ id: String, hidden: Bool, always: Bool) {
        setMenuBarOrganizerHiddenApp(id, hidden: hidden || always)
        if always {
            menuBarOrganizerHiddenApps.remove(id)
            if !menuBarOrganizerAlwaysHiddenApps.contains(id) {
                menuBarOrganizerAlwaysHiddenApps.insert(id)
            }
        } else {
            menuBarOrganizerAlwaysHiddenApps.remove(id)
        }
    }

    func moveMenuBarApp(_ id: String, direction: Int) {
        var order = menuBarOrganizerOrder
        let current = menuBarOrderedApps.map(\.bundleIdentifier)
        guard let index = current.firstIndex(of: id) else { return }
        let target = index + (direction < 0 ? -1 : 1)
        guard target >= 0, target < current.count else { return }
        if order.isEmpty { order = current }
        if let from = order.firstIndex(of: id), let to = order.firstIndex(of: current[target]) {
            order.swapAt(from, to)
        } else {
            order = current
            order.swapAt(index, target)
        }
        menuBarOrganizerOrder = order
    }

    var menuBarOrderedApps: [MenuBarAppItem] {
        let order = menuBarOrganizerOrder
        let indexed = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        return menuBarOrganizerApps.sorted { lhs, rhs in
            let l = indexed[lhs.bundleIdentifier] ?? Int.max
            let r = indexed[rhs.bundleIdentifier] ?? Int.max
            if l != r { return l < r }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    func crowdedEstimate(screenWidth: CGFloat? = nil) -> (level: Int, caption: String) {
        let width = screenWidth ?? NSScreen.main?.frame.width ?? 1440
        let itemWidth = menuBarOrganizerApps.reduce(CGFloat(0)) { $0 + CGFloat(max(0, $1.itemCount)) * 26 }
        let system: CGFloat = 360
        let mine: CGFloat = menuBarNetwork ? (menuBarNetworkStyle == 0 ? 40 : 56) : 30
        let arrow: CGFloat = menuBarOrganizerEnabled ? 26 : 0
        let ratio = (itemWidth + system + mine + arrow) / max(1, width)
        if ratio >= 0.92 { return (2, "菜单栏非常拥挤 · 预计占用 \(Int(min(ratio, 1.4) * 100))%") }
        if ratio >= 0.78 { return (1, "菜单栏偏挤 · 预计占用 \(Int(ratio * 100))%") }
        return (0, "空间充足 · 预计占用 \(Int(ratio * 100))%")
    }

    var menuBarPinnedSummary: String {
        let count = menuBarPinnedSlots.compactMap { $0 }.count
        return count == 0 ? "未固定单项" : "已固定 \(count) 项"
    }

    func toggleMenuBarPin(_ bundleID: String) {
        var slots = menuBarPinnedSlots
        if let index = slots.firstIndex(of: bundleID) {
            slots[index] = nil
        } else if let empty = slots.firstIndex(where: { $0 == nil }) {
            slots[empty] = bundleID
        } else {
            slots[2] = bundleID
        }
        menuBarPinnedSlots = slots
    }

    func clearMenuBarPinSlot(_ index: Int) {
        guard menuBarPinnedSlots.indices.contains(index) else { return }
        var slots = menuBarPinnedSlots
        slots[index] = nil
        menuBarPinnedSlots = slots
    }

    func saveMenuBarPreset(name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let preset = MenuBarPreset(name: clean, hidden: menuBarOrganizerHiddenApps.sorted(),
                                   alwaysHidden: menuBarOrganizerAlwaysHiddenApps.sorted())
        var list = menuBarPresets.filter { $0.name != clean }
        list.insert(preset, at: 0)
        menuBarPresets = Array(list.prefix(8))
    }

    func applyMenuBarPreset(_ name: String) {
        guard let preset = menuBarPresets.first(where: { $0.name == name }) else { return }
        menuBarOrganizerHiddenApps = Set(preset.hidden)
        menuBarOrganizerAlwaysHiddenApps = Set(preset.alwaysHidden)
        syncMenuBarOrganizer?()
    }

    func deleteMenuBarPreset(_ name: String) {
        menuBarPresets.removeAll { $0.name == name }
        if menuBarBatteryPresetName == name { menuBarBatteryPresetName = "" }
    }

    func applyBatteryPresetIfNeeded() {
        guard preferences != nil, !pond.isPreview, power.state == "使用电池" else {
            if power.state != "使用电池" { lastBatteryPresetApplied = "" }
            return
        }
        let name = menuBarBatteryPresetName
        guard !name.isEmpty, lastBatteryPresetApplied != name else { return }
        lastBatteryPresetApplied = name
        applyMenuBarPreset(name)
    }

    // MARK: 桌面组件场景

    func applyWidgetScene(_ scene: WidgetScenePreset) {
        widgetScene = scene
        var updated = widgets
        updated.enabled = scene.widgets
        widgets = updated
        resetWidgets?()
    }

    // MARK: 键盘统计增强（WPM 与按应用）

    /// 粗略估算：每词按 5 个键位，分母为今日活跃秒数；仅在开启用机记录时有值。
    var keyboardWPM: Int? {
        guard recordsActivity else { return nil }
        let active = activity.dayFor(activityDate).activeSeconds
        guard active >= 60 else { return nil }
        let total = pond.log.data(for: .today, now: activityDate).total
        return Int((Double(total) / Double(active) * 60 / 5).rounded())
    }

    var keyboardAppCounts: [(name: String, count: Int)] {
        let day = pond.log.data(for: .today, now: activityDate)
        let names = Dictionary(uniqueKeysWithValues: activity.dayFor(activityDate).apps.map { ($0.key, $0.value.name) })
        return day.appCounts.map { (names[$0.key] ?? $0.key, $0.value) }
            .sorted { $0.count > $1.count }
    }
}

// MARK: - 0.11 场景预设、分区重置与导入后刷新

extension Monitor {
    func applyScenarioPreset(_ preset: ScenarioPreset) {
        switch preset {
        case .minimal:
            applyWidgetScene(.minimal)
            menuBarNetwork = false
            menuBarNetworkStyle = 0
            glanceBarEnabled = false
            message = "已应用「极简」场景：只保留时钟组件，关闭菜单栏网速与状态胶囊。"
        case .balanced:
            applyWidgetScene(.work)
            menuBarNetwork = true
            menuBarNetworkStyle = 0
            glanceBarEnabled = false
            message = "已应用「均衡」场景：资源 / 时钟 / 电池组件 + 两行网速。"
        case .observatory:
            applyWidgetScene(.monitoring)
            menuBarNetwork = true
            menuBarNetworkStyle = 1
            glanceBarEnabled = true
            message = "已应用「全量」场景：全部桌面组件 + 合并网速 CPU 槽位 + 状态胶囊。"
        }
    }

    func resetSettingsSection(_ key: String) {
        switch key {
        case "alerts":
            alertRules = AlertRules()
            alertLog = []
            alertLastFired = [:]
            message = "已重置提醒规则与日志。"
        case "clipboard":
            clipboardExcludedApps = ClipboardPrivacy.defaultExcludedBundles
            clipboardPaused = false
            clipboardPersist = false
            clipboardSnippets = []
            clipboardPasteStack = []
            message = "已重置剪贴板隐私偏好（历史内容未删除）。"
        case "menubar":
            setMenuBarOrganizer(false)
            menuBarOrganizerHiddenApps = []
            menuBarOrganizerAlwaysHiddenApps = []
            menuBarOrganizerOrder = []
            menuBarPinnedSlots = [nil, nil, nil]
            menuBarPresets = []
            menuBarBatteryPresetName = ""
            menuBarCrowdingWarn = true
            menuBarNetworkStyle = 0
            menuBarCompactStatus = false
            message = "已重置菜单栏整理与布局偏好。"
        case "widgets":
            widgetScene = nil
            var updated = widgets
            updated.enabled = []
            widgets = updated
            resetWidgets?()
            message = "已重置桌面组件为全部关闭。"
        case "fan":
            fan.setCurveEnabled(false)
            fan.curve = FanCurveSettings()
            fan.clearDiagnosticLog()
            message = "已重置风扇温控曲线与诊断日志。"
        case "battery":
            batteryPlan = BatteryCarePlan()
            message = "已重置电池养护计划。"
        default:
            break
        }
    }

    /// 导入设置备份后从 UserDefaults 重新读取可见字段，保持界面立即生效。
    func reloadFromPreferencesAfterImport() {
        guard let d = preferences else { return }
        if let value = d.object(forKey: "day") as? Bool { light = value }
        if let value = d.object(forKey: "float") as? Bool { floating = value }
        if let value = d.object(forKey: "record") as? Bool { recording = value }
        if let value = d.object(forKey: "networkAlerts") as? Bool { networkAlerts = value }
        if let value = d.object(forKey: "menuBarNetwork") as? Bool { menuBarNetwork = value }
        if let value = d.object(forKey: "caiyu.menuClickOverview") as? Bool { menuClickOverview = value }
        if let value = d.object(forKey: "caiyu.keyboard") as? String { keyboardLayout = value == "win" ? 1 : 0 }
        if let value = d.object(forKey: "caiyu.menubar.enabled") as? Bool { menuBarOrganizerEnabled = value }
        if let value = d.object(forKey: "caiyu.menubar.hiddenApps") as? [String] { menuBarOrganizerHiddenApps = Set(value) }
        if let value = d.object(forKey: "caiyu.menubar.autoHide") as? Double { menuBarOrganizerAutoHide = value }
        if let value = d.object(forKey: "caiyu.menubar.startCollapsed") as? Bool { menuBarOrganizerStartCollapsed = value }
        if let value = d.object(forKey: "caiyu.menubar.alwaysHidden") as? [String] { menuBarOrganizerAlwaysHiddenApps = Set(value) }
        if let value = d.object(forKey: "caiyu.menubar.order") as? [String] { menuBarOrganizerOrder = value }
        if let value = d.object(forKey: "caiyu.menubar.pinned") as? [String] {
            var slots = Array(value.prefix(3)).map { $0.isEmpty ? nil : $0 } as [String?]
            while slots.count < 3 { slots.append(nil) }
            menuBarPinnedSlots = slots
        }
        if let value = d.object(forKey: "caiyu.menubar.batteryPreset") as? String { menuBarBatteryPresetName = value }
        if let value = d.object(forKey: "caiyu.menubar.crowding") as? Bool { menuBarCrowdingWarn = value }
        if let value = d.object(forKey: "caiyu.menubar.compactStatus") as? Bool { menuBarCompactStatus = value }
        if let value = d.object(forKey: "caiyu.menubar.networkStyle") as? Int { menuBarNetworkStyle = value }
        if let value = d.object(forKey: "caiyu.switcher.style") as? Int { switcherStyle = value }
        if let value = d.object(forKey: "caiyu.efficiency.mode") as? Bool { efficiencyMode = value }
        if let value = d.object(forKey: "caiyu.efficiency.adaptive") as? Bool { adaptiveSampling = value }
        if let value = d.object(forKey: "caiyu.glanceBar") as? Bool { glanceBarEnabled = value }
        if let value = d.object(forKey: "caiyu.screenshot.autoOCR") as? Bool { screenshotAutoOCR = value }
        if let value = d.object(forKey: "caiyu.clipboard.paused") as? Bool { clipboardPaused = value }
        if let value = d.object(forKey: "caiyu.clipboard.persist") as? Bool { clipboardPersist = value }
        if let value = d.object(forKey: "caiyu.clipboard.excluded") as? [String] { clipboardExcludedApps = Set(value) }
        if let value = d.object(forKey: "caiyu.clipboard.pasteStack") as? [String] { clipboardPasteStack = value }
        if let value = d.object(forKey: "caiyu.widgets.scene") as? String { widgetScene = WidgetScenePreset(rawValue: value) }
        if let data = d.data(forKey: "caiyu.ext.alert.rules"), let value = try? JSONDecoder().decode(AlertRules.self, from: data) { alertRules = value }
        if let data = d.data(forKey: "caiyu.ext.battery.plan"), let value = try? JSONDecoder().decode(BatteryCarePlan.self, from: data) { batteryPlan = value }
        if let data = d.data(forKey: "caiyu.ext.clipboard.snippets"), let value = try? JSONDecoder().decode([ClipboardSnippet].self, from: data) { clipboardSnippets = value }
        if let data = d.data(forKey: "caiyu.ext.menubar.presets"), let value = try? JSONDecoder().decode([MenuBarPreset].self, from: data) { menuBarPresets = value }
        if let data = d.data(forKey: FanCurveSettings.storageKey), let value = try? JSONDecoder().decode(FanCurveSettings.self, from: data) {
            var curve = value
            curve.enabled = false
            fan.curve = curve
        }
        let loadedWidgets = WidgetStore.loadOrMigrate(d)
        widgets = loadedWidgets
        syncWidgets?()
        syncMenuBarOrganizer?()
        syncGlanceBar?()
    }
}
