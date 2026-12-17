import AppKit
import ApplicationServices
import Combine
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 设置键与模型

enum MenuBarOrganizerKeys {
    static let enabled = "caiyu.menubar.enabled"
    static let hiddenApps = "caiyu.menubar.hiddenApps"
    static let autoHide = "caiyu.menubar.autoHide"
    static let startCollapsed = "caiyu.menubar.startCollapsed"
    static let knownNames = "caiyu.menubar.knownNames"
}

struct MenuBarAppItem: Identifiable, Equatable {
    let bundleIdentifier: String
    var name: String
    var bundlePath: String? = nil
    var itemCount: Int = 1
    var leftOfArrow: Bool = false
    var isUnreadable: Bool = false
    var outsideApplications: Bool = false
    var isPresent: Bool = true
    var id: String { bundleIdentifier }
}

// MARK: - 系统能力与几何

enum MenuBarOrganizerSupport {
    static let arrowLength: CGFloat = 26
    static let separatorExpandedLength: CGFloat = 18
    static let spacerMaxLength: CGFloat = 10_000
    static let systemItemIDs = Array(0..<64)
    static let arrowAutosaveName = "caiyu.menubar.organizer.arrow"
    static let separatorAutosaveName = "caiyu.menubar.organizer.separator"

    /// macOS 27 起菜单栏改由系统统一绘制，旧的超长 NSStatusItem 推挤法失效，
    /// 改用 MenuBarClientCore 的允许列表；旧系统继续使用分隔线推挤。
    static var nativeEngineAvailable: Bool {
        if #available(macOS 27.0, *) { return CaiyuMenuBarNativeAvailable() }
        return false
    }

    static func isInApplicationsFolder(_ path: String) -> Bool {
        let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
        return resolved == "/Applications" || resolved.hasPrefix("/Applications/")
    }

    static var appIsInApplicationsFolder: Bool {
        isInApplicationsFolder(Bundle.main.bundleURL.path)
    }

    static func outsideApplications(_ path: String?) -> Bool {
        guard let path, !path.isEmpty else { return false }
        let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
        if resolved.hasPrefix("/System/") || resolved.hasPrefix("/usr/") || resolved.hasPrefix("/Library/Apple/") { return false }
        return !isInApplicationsFolder(resolved)
    }

    static func collapseLength(screenWidths: [CGFloat]) -> CGFloat {
        let widest = screenWidths.max() ?? 1440
        return max(500, min(widest * 2, spacerMaxLength))
    }
}

enum MenuBarNativeVisibility {
    static var isAvailable: Bool { CaiyuMenuBarNativeAvailable() }

    static func activate(allowedSystemItems: [Int], allowedBundleIdentifiers: [String],
                         completion: @escaping (AnyObject?, Error?) -> Void) {
        CaiyuMenuBarNativeActivate(allowedSystemItems.map { NSNumber(value: $0) }, allowedBundleIdentifiers) { assertion, error in
            completion(assertion as AnyObject?, error)
        }
    }

    static func invalidate(_ assertion: AnyObject) {
        CaiyuMenuBarNativeInvalidate(assertion)
    }
}

// MARK: - 菜单栏应用清单（公开 Accessibility API）

enum MenuBarInventory {
    private static let messagingTimeout: Float = 0.2

    private struct Candidate {
        let pid: pid_t
        let bundleIdentifier: String
        let name: String
        let path: String?
        let outside: Bool
    }

    private enum ReadResult {
        case frames([CGRect])
        case unreadable
        case none
    }

    static func scan(arrowX: CGFloat?) -> [MenuBarAppItem] {
        guard AXIsProcessTrusted() else { return [] }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let ownBundle = Bundle.main.bundleIdentifier
        var candidates: [Candidate] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.processIdentifier != ownPID else { continue }
            guard let bundleID = app.bundleIdentifier, bundleID != ownBundle else { continue }
            // 系统自带的状态项（时钟 / Wi‑Fi / 控制中心等）通过系统项白名单始终显示，
            // 不放进可隐藏名单，避免误伤。
            guard !bundleID.hasPrefix("com.apple.") else { continue }
            if let url = app.bundleURL, ["xpc", "appex"].contains(url.pathExtension) { continue }
            let path = app.bundleURL?.path
            candidates.append(Candidate(pid: app.processIdentifier, bundleIdentifier: bundleID,
                                        name: app.localizedName ?? bundleID, path: path,
                                        outside: MenuBarOrganizerSupport.outsideApplications(path)))
        }
        guard !candidates.isEmpty else { return [] }
        var results = [ReadResult](repeating: .none, count: candidates.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: candidates.count) { index in
            let result = read(candidates[index])
            lock.lock()
            results[index] = result
            lock.unlock()
        }
        var byBundle: [String: MenuBarAppItem] = [:]
        for (index, candidate) in candidates.enumerated() {
            switch results[index] {
            case .none:
                continue
            case .unreadable:
                if let existing = byBundle[candidate.bundleIdentifier] {
                    byBundle[candidate.bundleIdentifier] = existing
                } else {
                    byBundle[candidate.bundleIdentifier] = MenuBarAppItem(
                        bundleIdentifier: candidate.bundleIdentifier, name: candidate.name,
                        bundlePath: candidate.path, itemCount: 0, leftOfArrow: false,
                        isUnreadable: true, outsideApplications: candidate.outside, isPresent: true
                    )
                }
            case .frames(let frames):
                guard !frames.isEmpty else { continue }
                let left = arrowX.map { x in frames.contains { $0.minX < x - 2 } } ?? false
                if var existing = byBundle[candidate.bundleIdentifier], !existing.isUnreadable {
                    existing.itemCount += frames.count
                    existing.leftOfArrow = existing.leftOfArrow || left
                    byBundle[candidate.bundleIdentifier] = existing
                } else {
                    byBundle[candidate.bundleIdentifier] = MenuBarAppItem(
                        bundleIdentifier: candidate.bundleIdentifier, name: candidate.name,
                        bundlePath: candidate.path, itemCount: frames.count, leftOfArrow: left,
                        isUnreadable: false, outsideApplications: candidate.outside, isPresent: true
                    )
                }
            }
        }
        return byBundle.values.sorted { lhs, rhs in
            lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private static func read(_ candidate: Candidate) -> ReadResult {
        let app = AXUIElementCreateApplication(candidate.pid)
        AXUIElementSetMessagingTimeout(app, messagingTimeout)
        var barValue: CFTypeRef?
        let barError = AXUIElementCopyAttributeValue(app, "AXExtrasMenuBar" as CFString, &barValue)
        if barError == .cannotComplete { return .unreadable }
        guard barError == .success, let barValue else {
            // 与 Hidden Bar 的边界一致：只把「能列出属性但没有 AXRole」的应用视为
            // 拒绝辅助功能，其余（多半只是没有菜单栏图标）直接忽略。
            var names: CFArray?
            let namesError = AXUIElementCopyAttributeNames(app, &names)
            if namesError == .success, let list = names as? [String], !list.contains(kAXRoleAttribute as String) {
                return .unreadable
            }
            return .none
        }
        let bar = barValue as! AXUIElement
        var childrenValue: CFTypeRef?
        let childrenError = AXUIElementCopyAttributeValue(bar, kAXChildrenAttribute as CFString, &childrenValue)
        if childrenError == .cannotComplete { return .unreadable }
        guard childrenError == .success, let children = childrenValue as? [AXUIElement], !children.isEmpty else { return .none }
        let frames = children.compactMap(frame(of:))
        guard !frames.isEmpty else { return .unreadable }
        return .frames(frames)
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &positionValue) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeValue) == .success else { return nil }
        var position = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionValue as! AXValue, .cgPoint, &position),
              AXValueGetValue(sizeValue as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: position, size: size)
    }
}

// MARK: - 菜单栏整理控制器（仅真实运行创建）

final class MenuBarOrganizerController: NSObject {
    private let model: Monitor
    private let defaults: UserDefaults = .standard
    private let ownBundleID = Bundle.main.bundleIdentifier ?? "io.github.cykx-ok.caiyu-mac"

    private var arrowItem: NSStatusItem?
    private var separatorItem: NSStatusItem?
    private var nativeHandle: AnyObject?
    private var activeConfigKey: String?
    private var nativeGeneration = 0
    private var collapseRequest = 0
    private var scanGeneration = 0
    private var busy = false
    private var autoHideArmed = false
    private var autoHideTimer: Timer?
    private var knownNames: [String: String] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var screenObserver: NSObjectProtocol?

    var openPage: (() -> Void)?

    init(model: Monitor) {
        self.model = model
        super.init()
    }

    func install() {
        knownNames = defaults.dictionary(forKey: MenuBarOrganizerKeys.knownNames) as? [String: String] ?? [:]
        model.syncMenuBarOrganizer = { [weak self] in self?.apply() }
        model.toggleMenuBarOrganizerCollapsed = { [weak self] in self?.toggleCollapsedByUser() }
        model.scanMenuBarOrganizer = { [weak self] in self?.rescan(force: true) }

        model.$popoverVisible.combineLatest(model.$page)
            .receive(on: RunLoop.main)
            .sink { [weak self] visible, page in
                guard visible, page == AppPage.menuBar else { return }
                self?.rescanIfNeeded(force: true)
            }
            .store(in: &cancellables)

        model.permissions.$states
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.model.menuBarOrganizerEnabled else { return }
                self.apply()
            }
            .store(in: &cancellables)

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, self.model.menuBarOrganizerEnabled,
                  !self.model.menuBarOrganizerNative, self.model.menuBarOrganizerCollapsed else { return }
            self.applyLegacyLayout()
        }

        apply(launch: true)
    }

    func shutdown() {
        collapseRequest += 1
        nativeGeneration += 1
        scanGeneration += 1
        invalidateNativeHandle()
        cancelAutoHide()
        busy = false
        autoHideArmed = false
        removeArrowItem()
        removeSeparatorItem()
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver); self.screenObserver = nil }
        cancellables.removeAll()
        model.syncMenuBarOrganizer = nil
        model.toggleMenuBarOrganizerCollapsed = nil
        model.scanMenuBarOrganizer = nil
    }

    // MARK: 状态应用

    func apply(launch: Bool = false) {
        guard model.menuBarOrganizerEnabled else {
            teardown()
            return
        }
        let native = MenuBarOrganizerSupport.nativeEngineAvailable
        model.menuBarOrganizerNative = native
        if native {
            removeSeparatorItem()
            model.menuBarOrganizerNeedsApplications = !MenuBarOrganizerSupport.appIsInApplicationsFolder
            ensureArrowItem()
            guard !model.menuBarOrganizerNeedsApplications else {
                resetToExpanded(message: "")
                return
            }
            guard AXIsProcessTrusted() else {
                resetToExpanded(message: "")
                return
            }
            if model.menuBarOrganizerMessage.hasPrefix("需要") { model.menuBarOrganizerMessage = "" }
            if model.menuBarOrganizerCollapsed {
                if effectiveHiddenApps().isEmpty {
                    resetToExpanded(message: "")
                    return
                }
                if nativeHandle != nil && !busy {
                    let allowed = allowedBundles()
                    let key = configKey(allowed)
                    if key != activeConfigKey {
                        busy = true
                        activateNative(allowed: allowed, key: key, request: collapseRequest, collapsed: true)
                    }
                }
            } else {
                let always = model.menuBarOrganizerAlwaysHiddenApps
                if !always.isEmpty && !busy && AXIsProcessTrusted() {
                    let allowed = allowedBundles(onlyAlways: true)
                    let key = "always|" + configKey(allowed)
                    if nativeHandle != nil && key == activeConfigKey {
                        // 已按始终隐藏名单生效；保持展开状态不重复激活。
                    } else if nativeHandle == nil && activeConfigKey != nil && activeConfigKey?.hasPrefix("always|") == true {
                        // 配置未变时避免重复扫描。
                    } else {
                        busy = true
                        activateNative(allowed: allowed, key: key, request: collapseRequest, collapsed: false)
                    }
                } else if nativeHandle != nil {
                    invalidateNativeHandle()
                }
                if launch || model.menuBarOrganizerApps.isEmpty { rescanIfNeeded(force: true) }
                if launch && model.menuBarOrganizerStartCollapsed {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                        guard let self, self.model.menuBarOrganizerEnabled, !self.model.menuBarOrganizerCollapsed,
                              self.model.menuBarOrganizerNative, !self.model.menuBarOrganizerNeedsApplications,
                              AXIsProcessTrusted(), !self.busy else { return }
                        self.beginCollapse(openPageOnFailure: false)
                    }
                }
                if autoHideArmed { armAutoHideIfNeeded() }
            }
        } else {
            model.menuBarOrganizerNeedsApplications = false
            ensureArrowItem()
            ensureSeparatorItem()
            if launch && model.menuBarOrganizerStartCollapsed {
                setLegacyCollapsed(true, userInitiated: false)
            } else {
                applyLegacyLayout()
                if autoHideArmed && !model.menuBarOrganizerCollapsed { armAutoHideIfNeeded() }
            }
        }
        updateArrow()
    }

    private func teardown() {
        collapseRequest += 1
        nativeGeneration += 1
        scanGeneration += 1
        invalidateNativeHandle()
        cancelAutoHide()
        busy = false
        autoHideArmed = false
        removeArrowItem()
        removeSeparatorItem()
        model.menuBarOrganizerScanning = false
        model.setMenuBarOrganizerCollapsed(false)
        model.menuBarOrganizerMessage = ""
        model.menuBarOrganizerNeedsApplications = false
        model.menuBarOrganizerApps = []
    }

    private func resetToExpanded(message: String) {
        collapseRequest += 1
        nativeGeneration += 1
        scanGeneration += 1
        invalidateNativeHandle()
        cancelAutoHide()
        busy = false
        autoHideArmed = false
        model.menuBarOrganizerScanning = false
        model.setMenuBarOrganizerCollapsed(false)
        model.menuBarOrganizerMessage = message
        updateArrow()
    }

    // MARK: 用户操作

    func hotKeyTriggered() {
        guard model.menuBarOrganizerEnabled else { return }
        toggleCollapsedByUser()
    }

    private func toggleCollapsedByUser() {
        guard model.menuBarOrganizerEnabled else { return }
        if model.menuBarOrganizerNative {
            if model.menuBarOrganizerCollapsed {
                expand(userInitiated: true)
            } else {
                beginCollapse(openPageOnFailure: true)
            }
        } else {
            setLegacyCollapsed(!model.menuBarOrganizerCollapsed, userInitiated: true)
        }
    }

    private func beginCollapse(openPageOnFailure: Bool) {
        guard model.menuBarOrganizerEnabled, model.menuBarOrganizerNative,
              !busy, !model.menuBarOrganizerCollapsed else { return }
        guard !model.menuBarOrganizerNeedsApplications else {
            model.menuBarOrganizerMessage = "系统级隐藏需要把菜鱼放进「应用程序」文件夹后重新打开。"
            if openPageOnFailure { openPage?() }
            return
        }
        guard AXIsProcessTrusted() else {
            model.menuBarOrganizerMessage = "需要辅助功能权限来识别菜单栏应用。"
            model.permissions.request(.accessibility)
            if openPageOnFailure { openPage?() }
            return
        }
        cancelAutoHide()
        autoHideArmed = false
        busy = true
        scanGeneration += 1
        collapseRequest += 1
        let request = collapseRequest
        model.menuBarOrganizerScanning = true
        model.menuBarOrganizerMessage = ""
        let arrowX = arrowItem?.button?.window?.frame.minX
        updateArrow()
        DispatchQueue.global(qos: .userInitiated).async {
            let scanned = MenuBarInventory.scan(arrowX: arrowX)
            DispatchQueue.main.async { [weak self] in
                guard let self, request == self.collapseRequest, self.model.menuBarOrganizerEnabled else { return }
                self.busy = false
                self.model.menuBarOrganizerScanning = false
                self.mergeCatalog(scanned)
                let hidden = self.effectiveHiddenApps()
                if hidden.isEmpty {
                    let message = scanned.isEmpty
                        ? "没有读取到可管理的菜单栏应用，请确认辅助功能权限后重新扫描。"
                        : "先勾选要隐藏的应用，再收起隐藏区。"
                    self.model.menuBarOrganizerMessage = message
                    self.updateArrow()
                    if openPageOnFailure { self.openPage?() }
                    return
                }
                let allowed = self.allowedBundles()
                let key = self.configKey(allowed)
                self.busy = true
                self.activateNative(allowed: allowed, key: key, request: request, collapsed: true)
            }
        }
    }

    private func activateNative(allowed: [String], key: String, request: Int, collapsed: Bool = true) {
        nativeGeneration += 1
        let generation = nativeGeneration
        invalidateNativeHandle()
        MenuBarNativeVisibility.activate(
            allowedSystemItems: MenuBarOrganizerSupport.systemItemIDs,
            allowedBundleIdentifiers: allowed
        ) { [weak self] assertion, error in
            guard let self else {
                if let assertion { MenuBarNativeVisibility.invalidate(assertion) }
                return
            }
            guard generation == self.nativeGeneration, request == self.collapseRequest else {
                if let assertion { MenuBarNativeVisibility.invalidate(assertion) }
                return
            }
            self.busy = false
            if let assertion, error == nil {
                self.nativeHandle = assertion
                self.activeConfigKey = key
                self.model.setMenuBarOrganizerCollapsed(collapsed)
                self.model.menuBarOrganizerMessage = ""
                self.updateArrow()
            } else {
                self.nativeHandle = nil
                self.activeConfigKey = nil
                self.model.setMenuBarOrganizerCollapsed(false)
                self.cancelAutoHide()
                self.autoHideArmed = false
                self.model.menuBarOrganizerMessage = "系统暂时无法隐藏菜单栏图标：\(error?.localizedDescription ?? "未响应")"
                self.updateArrow()
            }
        }
    }

    private func expand(userInitiated: Bool) {
        collapseRequest += 1
        nativeGeneration += 1
        scanGeneration += 1
        invalidateNativeHandle()
        cancelAutoHide()
        busy = false
        model.menuBarOrganizerScanning = false
        model.setMenuBarOrganizerCollapsed(false)
        model.menuBarOrganizerMessage = ""
        autoHideArmed = userInitiated
        updateArrow()
        if userInitiated { armAutoHideIfNeeded() }
    }

    /// 打开指定应用的菜单栏单项（用于行内按钮与固定槽位热键）。
    func openMenuItem(_ bundleID: String) {
        guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleID }) else {
            model.menuBarOrganizerMessage = "应用当前未运行，无法打开它的菜单栏图标。"
            return
        }
        if model.menuBarOrganizerCollapsed { expand(userInitiated: false) }
        let pid = app.processIdentifier
        let name = app.localizedName ?? bundleID
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            let ax = AXUIElementCreateApplication(pid)
            var barValue: CFTypeRef?
            if AXUIElementCopyAttributeValue(ax, "AXExtrasMenuBar" as CFString, &barValue) == .success,
               let bar = barValue {
                var childrenValue: CFTypeRef?
                if AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &childrenValue) == .success,
                   let children = childrenValue as? [AXUIElement], let first = children.first,
                   AXUIElementPerformAction(first, kAXPressAction as CFString) == .success {
                    DispatchQueue.main.async { self?.model.menuBarOrganizerMessage = "" }
                    return
                }
            }
            DispatchQueue.main.async {
                self?.model.menuBarOrganizerMessage = "无法用辅助功能打开「\(name)」的菜单；可先手动点它的菜单栏图标。"
            }
        }
    }

    private func invalidateNativeHandle() {
        if let nativeHandle { MenuBarNativeVisibility.invalidate(nativeHandle) }
        nativeHandle = nil
        activeConfigKey = nil
    }

    private func effectiveHiddenApps(onlyAlways: Bool = false) -> Set<String> {
        let hidden = model.menuBarOrganizerHiddenApps.union(model.menuBarOrganizerAlwaysHiddenApps)
        let always = model.menuBarOrganizerAlwaysHiddenApps
        return Set(model.menuBarOrganizerApps.filter {
            (always.contains($0.bundleIdentifier) || (!onlyAlways && hidden.contains($0.bundleIdentifier)))
                && !$0.isUnreadable && $0.itemCount > 0
        }.map(\.bundleIdentifier))
    }

    private func allowedBundles(onlyAlways: Bool = false) -> [String] {
        // 以「当前运行的所有应用」为白名单基准，再减去用户确认隐藏的菜单栏应用。
        // 这样刚启动或暂时没读到的应用默认保持显示，不会因为清单不完整被误藏。
        var allowed = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        allowed.insert(ownBundleID)
        for item in model.menuBarOrganizerApps where item.isUnreadable {
            allowed.insert(item.bundleIdentifier)
        }
        allowed.subtract(effectiveHiddenApps(onlyAlways: onlyAlways))
        return allowed.sorted()
    }

    private func configKey(_ allowed: [String]) -> String { allowed.joined(separator: "|") }

    // MARK: 扫描与清单

    private func rescanIfNeeded(force: Bool) {
        guard model.menuBarOrganizerEnabled, model.menuBarOrganizerNative, AXIsProcessTrusted(),
              !model.menuBarOrganizerNeedsApplications, !model.menuBarOrganizerCollapsed,
              !busy, !model.menuBarOrganizerScanning else { return }
        if !force && !model.menuBarOrganizerApps.isEmpty { return }
        rescan(force: force)
    }

    private func rescan(force: Bool) {
        guard model.menuBarOrganizerEnabled, model.menuBarOrganizerNative, AXIsProcessTrusted(),
              !model.menuBarOrganizerNeedsApplications, !busy, !model.menuBarOrganizerScanning else { return }
        if model.menuBarOrganizerCollapsed {
            if force { model.menuBarOrganizerMessage = "先展开隐藏区，再重新扫描菜单栏应用。" }
            return
        }
        scanGeneration += 1
        let generation = scanGeneration
        model.menuBarOrganizerScanning = true
        let arrowX = arrowItem?.button?.window?.frame.minX
        DispatchQueue.global(qos: .userInitiated).async {
            let scanned = MenuBarInventory.scan(arrowX: arrowX)
            DispatchQueue.main.async { [weak self] in
                guard let self, generation == self.scanGeneration else { return }
                self.model.menuBarOrganizerScanning = false
                guard self.model.menuBarOrganizerEnabled, self.model.menuBarOrganizerNative,
                      !self.model.menuBarOrganizerCollapsed else { return }
                self.mergeCatalog(scanned)
                self.updateArrow()
            }
        }
    }

    static func mergeItems(scanned: [MenuBarAppItem], hidden: Set<String>,
                           knownNames: [String: String]) -> [MenuBarAppItem] {
        var map = Dictionary(uniqueKeysWithValues: scanned.map { ($0.bundleIdentifier, $0) })
        for bundleID in hidden where map[bundleID] == nil {
            map[bundleID] = MenuBarAppItem(
                bundleIdentifier: bundleID, name: knownNames[bundleID] ?? bundleID,
                bundlePath: nil, itemCount: 0, leftOfArrow: false, isUnreadable: false,
                outsideApplications: false, isPresent: false
            )
        }
        return map.values.sorted { lhs, rhs in
            if lhs.isPresent != rhs.isPresent { return lhs.isPresent }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private func mergeCatalog(_ scanned: [MenuBarAppItem]) {
        for item in scanned { knownNames[item.bundleIdentifier] = item.name }
        defaults.set(knownNames, forKey: MenuBarOrganizerKeys.knownNames)
        model.menuBarOrganizerApps = Self.mergeItems(
            scanned: scanned, hidden: model.menuBarOrganizerHiddenApps.union(model.menuBarOrganizerAlwaysHiddenApps),
            knownNames: knownNames
        )
    }

    // MARK: 自动收起

    private func armAutoHideIfNeeded() {
        cancelAutoHide()
        guard autoHideArmed, !model.menuBarOrganizerCollapsed, model.menuBarOrganizerAutoHide > 0 else { return }
        scheduleAutoHide(after: model.menuBarOrganizerAutoHide)
    }

    private func scheduleAutoHide(after seconds: TimeInterval) {
        let timer = Timer(timeInterval: max(1, seconds), repeats: false) { [weak self] _ in
            self?.autoHideFired()
        }
        RunLoop.main.add(timer, forMode: .common)
        autoHideTimer = timer
    }

    private func cancelAutoHide() {
        autoHideTimer?.invalidate()
        autoHideTimer = nil
    }

    private func autoHideFired() {
        autoHideTimer = nil
        guard model.menuBarOrganizerEnabled, !model.menuBarOrganizerCollapsed else { return }
        if pointerInMenuBarBand() {
            scheduleAutoHide(after: 1)
            return
        }
        autoHideArmed = false
        if model.menuBarOrganizerNative {
            beginCollapse(openPageOnFailure: false)
        } else {
            setLegacyCollapsed(true, userInitiated: false)
        }
    }

    private func pointerInMenuBarBand() -> Bool {
        let point = NSEvent.mouseLocation
        return NSScreen.screens.contains { point.y >= $0.visibleFrame.maxY - 1 }
    }

    // MARK: macOS 26 及更早：分隔线推挤

    private func ensureSeparatorItem() {
        if separatorItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: MenuBarOrganizerSupport.separatorExpandedLength)
            item.autosaveName = MenuBarOrganizerSupport.separatorAutosaveName
            item.isVisible = true
            if let button = item.button {
                button.image = Self.separatorImage
                button.imagePosition = .imageOnly
                button.target = self
                button.action = #selector(separatorClicked)
                _ = button.sendAction(on: [.leftMouseUp])
                button.toolTip = "菜鱼 · 按住 ⌘ 把要隐藏的图标拖到这条线左侧；点击收起 / 展开"
            }
            separatorItem = item
        }
    }

    private func removeSeparatorItem() {
        if let separatorItem { NSStatusBar.system.removeStatusItem(separatorItem) }
        separatorItem = nil
    }

    private static let separatorImage: NSImage = {
        let image = NSImage(size: NSSize(width: 11, height: 16), flipped: false) { rect in
            NSColor.labelColor.setStroke()
            let path = NSBezierPath()
            path.move(to: NSPoint(x: rect.midX, y: 3))
            path.line(to: NSPoint(x: rect.midX, y: rect.height - 3))
            path.lineWidth = 1.2
            path.lineCapStyle = .round
            path.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()

    private func applyLegacyLayout() {
        guard let separatorItem else { return }
        if model.menuBarOrganizerCollapsed {
            separatorItem.length = MenuBarOrganizerSupport.collapseLength(screenWidths: NSScreen.screens.map { $0.frame.width })
        } else {
            separatorItem.length = MenuBarOrganizerSupport.separatorExpandedLength
        }
    }

    private func setLegacyCollapsed(_ collapsed: Bool, userInitiated: Bool) {
        guard model.menuBarOrganizerEnabled, !model.menuBarOrganizerNative else { return }
        ensureSeparatorItem()
        cancelAutoHide()
        model.menuBarOrganizerMessage = ""
        if collapsed {
            autoHideArmed = false
            model.setMenuBarOrganizerCollapsed(true)
            applyLegacyLayout()
        } else {
            model.setMenuBarOrganizerCollapsed(false)
            applyLegacyLayout()
            autoHideArmed = userInitiated
        }
        updateArrow()
        if !model.menuBarOrganizerCollapsed { armAutoHideIfNeeded() }
    }

    @objc private func separatorClicked() {
        guard model.menuBarOrganizerEnabled, !model.menuBarOrganizerNative else { return }
        setLegacyCollapsed(!model.menuBarOrganizerCollapsed, userInitiated: true)
    }

    // MARK: 箭头状态项

    private func ensureArrowItem() {
        if arrowItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: MenuBarOrganizerSupport.arrowLength)
            item.autosaveName = MenuBarOrganizerSupport.arrowAutosaveName
            item.isVisible = true
            if let button = item.button {
                button.imagePosition = .imageOnly
                button.target = self
                button.action = #selector(arrowClicked)
                _ = button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            }
            arrowItem = item
        }
        arrowItem?.isVisible = true
        updateArrow()
    }

    private func removeArrowItem() {
        if let arrowItem { NSStatusBar.system.removeStatusItem(arrowItem) }
        arrowItem = nil
    }

    private func updateArrow() {
        guard let button = arrowItem?.button else { return }
        let collapsed = model.menuBarOrganizerCollapsed
        let symbol = collapsed ? "chevron.compact.right" : "chevron.compact.left"
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: collapsed ? "展开隐藏的菜单栏图标" : "收起隐藏的菜单栏图标") {
            image.size = NSSize(width: 15, height: 15)
            image.isTemplate = true
            button.image = image
        }
        button.title = ""
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel(collapsed ? "展开隐藏的菜单栏图标" : "收起隐藏的菜单栏图标")
        let shortcut = HotKeyStore.shortcut(for: .menuBarOrganizer)?.display
        let suffix = shortcut.map { "（\($0)）" } ?? ""
        if model.menuBarOrganizerScanning {
            button.toolTip = "菜鱼 · 正在识别菜单栏图标…"
        } else if collapsed {
            button.toolTip = "菜鱼 · 隐藏区已收起，点击展开\(suffix)\n右键管理菜单栏图标"
        } else {
            button.toolTip = "菜鱼 · 点击收起隐藏区\(suffix)\n右键管理菜单栏图标"
        }
    }

    @objc private func arrowClicked() {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showArrowMenu()
            return
        }
        toggleCollapsedByUser()
    }

    private func showArrowMenu() {
        guard let button = arrowItem?.button else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        let toggle = NSMenuItem(title: model.menuBarOrganizerCollapsed ? "展开隐藏区图标" : "收起隐藏区图标",
                                action: #selector(toggleFromArrowMenu), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)
        let manage = NSMenuItem(title: "菜单栏图标管理…", action: #selector(openPageFromArrowMenu), keyEquivalent: "")
        manage.target = self
        menu.addItem(manage)
        menu.addItem(.separator())
        let disable = NSMenuItem(title: "关闭菜单栏整理", action: #selector(disableFromArrowMenu), keyEquivalent: "")
        disable.target = self
        menu.addItem(disable)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 2), in: button)
    }

    @objc private func toggleFromArrowMenu() { toggleCollapsedByUser() }
    @objc private func openPageFromArrowMenu() { openPage?() }
    @objc private func disableFromArrowMenu() { model.setMenuBarOrganizer(false) }
}

// MARK: - 菜单栏图标管理页面

struct MenuBarOrganizerView: View {
    @ObservedObject var model: Monitor
    @ObservedObject private var permissions: PermissionCenter
    @Environment(\.pondStaticPreview) private var staticPreview
    @State private var searchText = ""
    @State private var presetName = ""
    @State private var draggingID: String?

    init(model: Monitor) {
        self.model = model
        _permissions = ObservedObject(wrappedValue: model.permissions)
    }

    private var accessibilityGranted: Bool {
        permissions.state(for: .accessibility) == .granted
    }

    private var hideableApps: [MenuBarAppItem] {
        model.menuBarOrganizerApps.filter { !$0.isUnreadable }
    }

    private var selectedCount: Int {
        model.menuBarOrganizerApps.filter {
            model.menuBarOrganizerHiddenApps.contains($0.bundleIdentifier) && !$0.isUnreadable
        }.count
    }

    private var alwaysCount: Int {
        model.menuBarOrganizerApps.filter {
            model.menuBarOrganizerAlwaysHiddenApps.contains($0.bundleIdentifier) && !$0.isUnreadable
        }.count
    }

    private var selectedPresentCount: Int {
        model.menuBarOrganizerApps.filter {
            (model.menuBarOrganizerHiddenApps.contains($0.bundleIdentifier) || model.menuBarOrganizerAlwaysHiddenApps.contains($0.bundleIdentifier))
                && !$0.isUnreadable && $0.itemCount > 0
        }.count
    }

    private var outsideVisibleCount: Int {
        model.menuBarOrganizerApps.filter {
            $0.isPresent && $0.outsideApplications && !$0.isUnreadable &&
            !model.menuBarOrganizerHiddenApps.contains($0.bundleIdentifier) &&
            !model.menuBarOrganizerAlwaysHiddenApps.contains($0.bundleIdentifier)
        }.count
    }

    private var filteredApps: [MenuBarAppItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = model.menuBarOrderedApps
        guard !query.isEmpty else { return list }
        return list.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.bundleIdentifier.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            statusCard
            if model.menuBarOrganizerEnabled {
                if model.menuBarOrganizerNative {
                    if model.menuBarOrganizerNeedsApplications {
                        applicationsCard
                    } else if !accessibilityGranted {
                        permissionCard
                    } else {
                        crowdingCard
                        appListCard
                        pinnedCard
                        presetCard
                    }
                } else {
                    legacyCard
                }
                placementCard
                behaviorCard
            } else {
                introCard
            }
            Spacer(minLength: 0)
        }
        .onAppear { refresh() }
        .onChange(of: model.popoverVisible) { visible in if visible { refresh() } }
        .onChange(of: permissions.state(for: .accessibility)) { state in
            if state == .granted { refresh() }
        }
        .onChange(of: model.menuBarOrganizerEnabled) { enabled in
            if enabled { refresh() }
        }
    }

    private func refresh() {
        guard model.menuBarOrganizerEnabled, model.menuBarOrganizerNative,
              !model.menuBarOrganizerCollapsed, accessibilityGranted,
              !model.menuBarOrganizerNeedsApplications else { return }
        model.scanMenuBarOrganizerNow()
    }

    // MARK: 状态卡

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(model.mint.opacity(model.light ? 0.12 : 0.16))
                    Image(systemName: "menubar.rectangle")
                        .font(.system(size: 16, weight: .semibold)).foregroundColor(model.mint)
                }
                .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("菜单栏图标整理").font(.system(size: 15, weight: .bold, design: .rounded))
                        statusChip
                    }
                    Text(statusSubtitle).font(.system(size: 10.5)).foregroundColor(model.muted)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "启用菜单栏整理",
                            isOn: Binding(get: { model.menuBarOrganizerEnabled },
                                          set: { model.setMenuBarOrganizer($0) }))
            }
            if model.menuBarOrganizerEnabled {
                Divider().opacity(0.45)
                HStack(spacing: 8) {
                    Button {
                        model.toggleMenuBarOrganizerCollapsedAction()
                    } label: {
                        Label(primaryActionTitle, systemImage: primaryActionIcon)
                    }
                    .buttonStyle(PondActionStyle(model: model, prominent: true))
                    .disabled(model.menuBarOrganizerNative && (model.menuBarOrganizerNeedsApplications || model.menuBarOrganizerScanning))
                    if model.menuBarOrganizerNative {
                        Button {
                            model.scanMenuBarOrganizerNow()
                        } label: {
                            Label("重新扫描", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(PondActionStyle(model: model))
                        .disabled(model.menuBarOrganizerCollapsed || model.menuBarOrganizerScanning || !accessibilityGranted || model.menuBarOrganizerNeedsApplications)
                    }
                    Spacer(minLength: 0)
                    Text(engineCaption).font(.system(size: 9.5, weight: .medium)).foregroundColor(model.muted).lineLimit(1)
                }
                if !model.menuBarOrganizerMessage.isEmpty {
                    Label(model.menuBarOrganizerMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5)).foregroundColor(model.pondWarmInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if model.menuBarOrganizerNative && model.menuBarOrganizerCollapsed && !model.menuBarOrganizerNeedsApplications {
                    noteRow(icon: "info.circle", text: "收起期间系统时钟弹窗与麦克风 / 摄像头提示可能暂时不显示；展开或退出菜鱼即恢复。")
                }
            }
        }
        .caiyuCard(model, radius: 16, padding: 10)
    }

    @ViewBuilder private var statusChip: some View {
        if !model.menuBarOrganizerEnabled {
            StatusChip(text: "未开启", icon: nil, color: model.muted)
        } else if model.menuBarOrganizerScanning {
            StatusChip(text: "识别中", icon: "arrow.triangle.2.circlepath", color: model.apricot)
        } else if model.menuBarOrganizerCollapsed {
            StatusChip(text: "已收起 \(max(selectedPresentCount, selectedCount + alwaysCount)) 个", icon: "eye.slash.fill", color: model.mint)
        } else {
            StatusChip(text: "已展开", icon: "eye.fill", color: model.mint)
        }
    }

    private var statusSubtitle: String {
        if !model.menuBarOrganizerEnabled {
            return "把不常用的菜单栏图标收起来，给菜鱼和常用图标让出空间。"
        }
        if model.menuBarOrganizerNative {
            return "原生隐藏 · 三分区 · 拖拽排序 · 单项热键"
        }
        return "经典分隔线 · ⌘ 拖动图标分组"
    }

    private var engineCaption: String {
        model.menuBarOrganizerNative ? "原生隐藏" : "分隔线推挤"
    }

    private var primaryActionTitle: String {
        model.menuBarOrganizerCollapsed ? "展开隐藏区" : "收起隐藏区"
    }

    private var primaryActionIcon: String {
        model.menuBarOrganizerCollapsed ? "rectangle.expand.vertical" : "rectangle.compress.vertical"
    }

    // MARK: 未开启引导

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("三步整理菜单栏").font(.system(size: 12.5, weight: .semibold))
            introStep(1, "开启整理", "菜单栏会出现一个箭头图标，随时收起或展开。")
            introStep(2, "选择分区", "把应用放进隐藏区或始终隐藏区；未选择的应用保持显示。")
            introStep(3, "一键收起", "点箭头、按 ⌥⌘M 或页内按钮，让隐藏区图标立即让位。")
            Divider().opacity(0.45)
            noteRow(icon: "lock.shield", text: model.menuBarOrganizerNative
                    ? "使用系统菜单栏可见性隐藏，不修改系统设置；关闭整理、展开或退出菜鱼都会恢复全部图标。"
                    : "使用分隔线推挤隐藏，不修改系统设置；关闭整理立即恢复全部图标。")
        }
        .caiyuCard(model, radius: 16, padding: 10)
    }

    private func introStep(_ index: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(index)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(model.mint)
                .frame(width: 20, height: 20)
                .background(model.mint.opacity(0.13), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 11.5, weight: .semibold))
                Text(detail).font(.system(size: 10.5)).foregroundColor(model.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: 权限 / 位置 / 清单

    private var applicationsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "folder.badge.questionmark")
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(model.apricot)
                    .frame(width: 28, height: 28)
                    .background(model.apricot.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("需要从「应用程序」文件夹运行").font(.system(size: 12.5, weight: .semibold))
                    Text("macOS 27 的系统级隐藏只保留 /Applications 内的应用。把菜鱼拖到「应用程序」后重新打开，即可启用整理。")
                        .font(.system(size: 10.5)).foregroundColor(model.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Button("打开应用程序文件夹") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
                }
                .buttonStyle(PondActionStyle(model: model, prominent: true))
                .disabled(staticPreview)
                Spacer(minLength: 0)
                Text("当前：\(Bundle.main.bundleURL.deletingLastPathComponent().path)")
                    .font(.system(size: 9)).foregroundColor(model.muted).lineLimit(1).truncationMode(.middle)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 14, padding: 11, shadow: false)
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "cursorarrow.click.2")
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(model.apricot)
                    .frame(width: 28, height: 28)
                    .background(model.apricot.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("需要辅助功能权限").font(.system(size: 12.5, weight: .semibold))
                    Text("仅用于读取哪些应用在菜单栏显示图标，以及打开你点选的单项；不读取窗口标题、剪贴板或输入内容。")
                        .font(.system(size: 10.5)).foregroundColor(model.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Button("授权辅助功能") { permissions.request(.accessibility) }
                    .buttonStyle(PondActionStyle(model: model, prominent: true))
                    .disabled(staticPreview)
                Button("打开系统设置") { permissions.openSettings(.accessibility) }
                    .buttonStyle(PondActionStyle(model: model))
                    .disabled(staticPreview)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    // MARK: 拥挤预警

    private var crowdingCard: some View {
        let estimate = model.crowdedEstimate()
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: estimate.level == 2 ? "exclamationmark.triangle.fill" : estimate.level == 1 ? "exclamationmark.circle.fill" : "gauge.with.dots.needle.33percent")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(estimate.level == 2 ? model.coral : estimate.level == 1 ? model.apricot : model.mint)
                Text(estimate.level == 0 ? "菜单栏空间评估" : "菜单栏拥挤预警").font(.system(size: 11.5, weight: .semibold))
                Spacer(minLength: 3)
                Text(estimate.caption).font(.system(size: 10)).foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.8)
            }
            if estimate.level >= 1 && model.menuBarCrowdingWarn {
                Text("把不常用的应用放进隐藏区，或开启合并样式；隐藏区收起后仍会为菜鱼保留位置。")
                    .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
        .caiyuCard(model, radius: 12, padding: 8, shadow: false)
    }

    // MARK: 三分区列表与拖拽

    private var appListCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 10.5, weight: .semibold)).foregroundColor(model.muted)
                TextField("搜索菜单栏应用或 Bundle ID", text: $searchText)
                    .textFieldStyle(.plain).font(.system(size: 11))
                    .accessibilityLabel("搜索菜单栏应用")
                if !searchText.isEmpty {
                    Button { searchText = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 10.5)).foregroundColor(model.muted) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(model.muted.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            HStack(spacing: 5) {
                legend("显示", count: hideableApps.count - selectedCount - alwaysCount, color: model.mint)
                legend("收起", count: selectedCount, color: model.apricot)
                legend("始终隐藏", count: alwaysCount, color: model.coral)
                Spacer(minLength: 0)
            }
            if model.menuBarOrganizerApps.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.menuBarOrganizerScanning ? "正在读取菜单栏图标…" : "还没有发现可管理的菜单栏应用。")
                        .font(.system(size: 11.5, weight: .medium))
                    Text("确认应用已经显示在菜单栏，然后点上方「重新扫描」。")
                        .font(.system(size: 10)).foregroundColor(model.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
            } else if filteredApps.isEmpty {
                Text("没有匹配的应用，试试更短的关键词。")
                    .font(.system(size: 11)).foregroundColor(model.muted).padding(.vertical, 8)
            } else {
                let shown = filteredApps.filter { !model.menuBarOrganizerHiddenApps.contains($0.bundleIdentifier) && !model.menuBarOrganizerAlwaysHiddenApps.contains($0.bundleIdentifier) }
                let hidden = filteredApps.filter { model.menuBarOrganizerHiddenApps.contains($0.bundleIdentifier) }
                let always = filteredApps.filter { model.menuBarOrganizerAlwaysHiddenApps.contains($0.bundleIdentifier) }
                VStack(alignment: .leading, spacing: 4) {
                    if !shown.isEmpty { sectionBlock("常用区 · 展开时显示", icon: "eye", items: shown) }
                    if !hidden.isEmpty { sectionBlock("隐藏区 · 收起时隐藏", icon: "eye.slash", items: hidden) }
                    if !always.isEmpty { sectionBlock("始终隐藏区 · 展开也隐藏", icon: "lock", items: always) }
                }
            }
            if outsideVisibleCount > 0 {
                noteRow(icon: "exclamationmark.triangle", text: "有 \(outsideVisibleCount) 个显示中的应用不在「应用程序」文件夹，macOS 收起时可能仍会隐藏它们。")
            } else {
                noteRow(icon: "info.circle", text: "把应用拖到目标分区，或点分区标签切换；系统时钟 / Wi‑Fi / 控制中心保持显示。")
            }
        }
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    private func legend(_ title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text("\(title) \(max(0, count))").font(.system(size: 9.5, weight: .medium)).foregroundColor(model.muted).monospacedDigit()
        }
    }

    private func sectionBlock(_ title: String, icon: String, items: [MenuBarAppItem]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 8.5, weight: .semibold)).foregroundColor(model.muted)
                Text(title).font(.system(size: 9.5, weight: .semibold)).foregroundColor(model.muted)
                Spacer(minLength: 0)
                Text("\(items.count)").font(.system(size: 9)).foregroundColor(model.muted).monospacedDigit()
            }
            .padding(.horizontal, 4).padding(.top, 2)
            ForEach(items) { item in appRow(item) }
        }
    }

    private func appRow(_ item: MenuBarAppItem) -> some View {
        let hidden = model.menuBarOrganizerHiddenApps.contains(item.bundleIdentifier)
        let always = model.menuBarOrganizerAlwaysHiddenApps.contains(item.bundleIdentifier)
        let pinned = model.menuBarPinnedSlots.contains(item.bundleIdentifier)
        return HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal").font(.system(size: 9, weight: .semibold)).foregroundColor(model.muted.opacity(0.65))
            MenuBarAppIcon(model: model, item: item)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(item.name).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
                    if !item.isPresent {
                        Text("未显示").font(.system(size: 8.5, weight: .medium)).foregroundColor(model.muted)
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(model.muted.opacity(0.12), in: Capsule())
                    }
                }
                Text(itemSubtitle(item)).font(.system(size: 9.5))
                    .foregroundColor(item.outsideApplications ? model.pondWarmInk : model.muted).lineLimit(1)
            }
            Spacer(minLength: 2)
            if item.isUnreadable {
                Text("保持显示").font(.system(size: 9.5, weight: .medium)).foregroundColor(model.muted)
            } else {
                Button {
                    model.toggleMenuBarPin(item.bundleIdentifier)
                } label: {
                    Image(systemName: pinned ? "pin.fill" : "pin").font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(pinned ? model.mint : model.muted.opacity(0.75))
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain).help(pinned ? "取消单项热键固定" : "固定到单项热键槽位")
                Button {
                    model.openMenuBarMenuItem?(item.bundleIdentifier)
                } label: {
                    Image(systemName: "arrow.up.forward.app").font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(model.muted)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain).help("打开这个菜单栏图标；收起时会先展开")
                Menu {
                    Button("展开时显示") { model.setMenuBarSection(item.bundleIdentifier, hidden: false, always: false) }
                    Button("收起时隐藏") { model.setMenuBarSection(item.bundleIdentifier, hidden: true, always: false) }
                    Button("始终隐藏") { model.setMenuBarSection(item.bundleIdentifier, hidden: true, always: true) }
                } label: {
                    Text(always ? "始终隐藏" : hidden ? "收起" : "显示")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(always ? model.coral : hidden ? model.apricot : model.mint)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background((always ? model.coral : hidden ? model.apricot : model.mint).opacity(0.12), in: Capsule())
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .frame(maxWidth: 54)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 29)
        .background(model.muted.opacity(item.isPresent ? 0.055 : 0.03),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .opacity(draggingID == item.bundleIdentifier ? 0.55 : 1)
        .onDrag {
            draggingID = item.bundleIdentifier
            return NSItemProvider(object: item.bundleIdentifier as NSString)
        }
        .onDrop(of: [UTType.text], delegate: MenuBarReorderDrop(target: item.bundleIdentifier, dragging: $draggingID, model: model))
    }

    private func itemSubtitle(_ item: MenuBarAppItem) -> String {
        if item.isUnreadable { return "无法读取位置 · 保持显示" }
        if item.outsideApplications { return "位于 Applications 外 · 系统可能仍会隐藏" }
        if item.isPresent { return "\(max(item.itemCount, 1)) 个图标 · \(item.bundleIdentifier)" }
        return "当前未显示 · 仍在隐藏/始终隐藏名单"
    }

    // MARK: 单项热键槽位

    private var pinnedCard: some View {
        let actions: [HotKeyAction] = [.menuBarPin1, .menuBarPin2, .menuBarPin3]
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Label("单项热键", systemImage: "pin").font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 2)
                Text(model.menuBarPinnedSummary).font(.system(size: 9.5, weight: .medium)).foregroundColor(model.muted)
            }
            ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
                HStack(spacing: 6) {
                    Text("槽 \(index + 1)").font(.system(size: 9.5, weight: .semibold)).foregroundColor(model.muted).frame(width: 28, alignment: .leading)
                    if let bundle = model.menuBarPinnedSlots.indices.contains(index) ? model.menuBarPinnedSlots[index] : nil {
                        Text(model.menuBarOrganizerApps.first { $0.bundleIdentifier == bundle }?.name ?? bundle)
                            .font(.system(size: 10.5, weight: .medium)).lineLimit(1)
                        Spacer(minLength: 2)
                        Text(HotKeyStore.shortcut(for: action)?.display ?? "未设快捷键").font(.system(size: 9.5, weight: .semibold, design: .rounded)).foregroundColor(model.mint)
                        Button {
                            model.clearMenuBarPinSlot(index)
                        } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 10)).foregroundColor(model.muted) }
                        .buttonStyle(.plain)
                    } else {
                        Text("点应用行的图钉固定到这里").font(.system(size: 10)).foregroundColor(model.muted)
                        Spacer(minLength: 2)
                        Text(HotKeyStore.shortcut(for: action)?.display ?? "—").font(.system(size: 9.5)).foregroundColor(model.muted.opacity(0.7))
                    }
                }
                .frame(height: 22)
            }
            Text("在「设置 → 快捷面板与快捷键」录制槽位热键；按热键会展开隐藏区并打开对应菜单栏图标。")
                .font(.system(size: 9.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, radius: 14, padding: 9, shadow: false)
    }

    // MARK: 布局预设与电池触发

    private var presetCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Label("场景预设", systemImage: "square.stack.3d.up").font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 2)
                Text("\(model.menuBarPresets.count) / 8").font(.system(size: 9.5)).foregroundColor(model.muted).monospacedDigit()
            }
            HStack(spacing: 5) {
                TextField("预设名称，例如 专注 / 演示", text: $presetName)
                    .textFieldStyle(.plain).font(.system(size: 10.5))
                    .padding(.horizontal, 7).padding(.vertical, 5)
                    .background(model.muted.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Button("保存当前") {
                    model.saveMenuBarPreset(name: presetName)
                    presetName = ""
                }
                .buttonStyle(PondActionStyle(model: model))
                .disabled(presetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if model.menuBarPresets.isEmpty {
                Text("保存当前隐藏 / 始终隐藏组合，之后可一键切换。")
                    .font(.system(size: 10)).foregroundColor(model.muted)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(model.menuBarPresets) { preset in
                            HStack(spacing: 3) {
                                Button(preset.name) { model.applyMenuBarPreset(preset.name) }
                                    .buttonStyle(.plain).font(.system(size: 10.5, weight: .medium)).foregroundColor(model.mint)
                                Button { model.deleteMenuBarPreset(preset.name) } label: {
                                    Image(systemName: "xmark").font(.system(size: 7.5, weight: .bold)).foregroundColor(model.muted)
                                }.buttonStyle(.plain)
                            }
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .background(model.mint.opacity(0.10), in: Capsule())
                        }
                    }
                }
            }
            Divider().opacity(0.4)
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("电池供电时自动应用预设").font(.system(size: 11.5, weight: .medium))
                    Text("插电后恢复原布局；需已有保存的预设").font(.system(size: 9.5)).foregroundColor(model.muted)
                }
                Spacer(minLength: 3)
                Picker("电池供电时自动应用预设", selection: Binding(get: { model.menuBarBatteryPresetName }, set: { model.menuBarBatteryPresetName = $0 })) {
                    Text("关闭").tag("")
                    ForEach(model.menuBarPresets) { preset in Text(preset.name).tag(preset.name) }
                }
                .labelsHidden().pickerStyle(.menu).frame(maxWidth: 100)
            }
        }
        .caiyuCard(model, radius: 14, padding: 9, shadow: false)
    }

    private var legacyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("如何分组").font(.system(size: 12.5, weight: .semibold))
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "command")
                    .font(.system(size: 12, weight: .semibold)).foregroundColor(model.mint)
                    .frame(width: 24, height: 24)
                    .background(model.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                Text("按住 ⌘ 拖动菜单栏图标，放在分隔竖线左侧的图标会在收起时隐藏；点箭头、分隔线或快捷键均可切换。")
                    .font(.system(size: 11)).foregroundColor(model.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 14, padding: 11, shadow: false)
    }

    // MARK: 菜鱼自身槽位与行为设置

    private var placementCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("菜单栏显示实时网速").font(.system(size: 12, weight: .semibold))
                    Text("竖排两行保持很小的区域，固定宽度减少抖动").font(.system(size: 10)).foregroundColor(model.muted)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "菜单栏显示实时网速", isOn: $model.menuBarNetwork)
            }
            if model.menuBarNetwork {
                CaiyuSegmented(model: model, options: [("两行网速", 0), ("合并 CPU", 1)],
                               selection: $model.menuBarNetworkStyle, compact: true, labelSize: 10)
                Text(model.menuBarNetworkStyle == 0 ? "40pt 两行：↓ 下载 / ↑ 上传，去掉 /s 后缀" : "56pt 紧凑三行：网速 + 当前 CPU 占用，仍不换行不遮挡")
                    .font(.system(size: 9.5)).foregroundColor(model.muted)
            }
            Divider().opacity(0.45)
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("菜单栏拥挤预警").font(.system(size: 12, weight: .semibold))
                    Text("图标过多可能被系统静默挤出屏幕").font(.system(size: 10)).foregroundColor(model.muted)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "菜单栏拥挤预警", isOn: $model.menuBarCrowdingWarn)
            }
        }
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    private var behaviorCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text("展开后自动收起").font(.system(size: 12, weight: .semibold))
                Text("方便看一眼隐藏图标，又不用手动收回").font(.system(size: 10)).foregroundColor(model.muted)
            }
            CaiyuSegmented(
                model: model,
                options: [("关闭", 0.0), ("5 秒", 5.0), ("15 秒", 15.0), ("30 秒", 30.0)],
                selection: $model.menuBarOrganizerAutoHide,
                compact: true,
                labelSize: 10.5
            )
            Divider().opacity(0.45)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("启动菜鱼后自动收起").font(.system(size: 12, weight: .semibold))
                    Text("登录后保持清爽，隐藏区不自动展开").font(.system(size: 10)).foregroundColor(model.muted)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "启动菜鱼后自动收起", isOn: $model.menuBarOrganizerStartCollapsed)
            }
            Divider().opacity(0.45)
            ShortcutRecorderRow(model: model, action: .menuBarOrganizer)
        }
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    private func noteRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: icon).font(.system(size: 9.5, weight: .semibold)).padding(.top, 1)
            Text(text).font(.system(size: 9.5)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(model.muted)
    }
}

private struct MenuBarReorderDrop: DropDelegate {
    let target: String
    @Binding var dragging: String?
    let model: Monitor

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        guard let source = dragging, source != target else { dragging = nil; return false }
        var ids = model.menuBarOrderedApps.map(\.bundleIdentifier)
        guard let from = ids.firstIndex(of: source), let to = ids.firstIndex(of: target) else { dragging = nil; return false }
        ids.remove(at: from)
        let insert = min(to, ids.count)
        ids.insert(source, at: insert)
        model.menuBarOrganizerOrder = ids
        dragging = nil
        return true
    }
}

private struct MenuBarAppIcon: View {
    @ObservedObject var model: Monitor
    let item: MenuBarAppItem

    var body: some View {
        Group {
            if let image = iconImage {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(model.mint.opacity(0.14))
                    Text(String(item.name.prefix(1)))
                        .font(.system(size: 11, weight: .bold, design: .rounded)).foregroundColor(model.mint)
                }
            }
        }
        .frame(width: 20, height: 20)
    }

    private var iconImage: NSImage? {
        if let path = item.bundlePath, FileManager.default.fileExists(atPath: path) {
            return NSWorkspace.shared.icon(forFile: path)
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: item.bundleIdentifier) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return nil
    }
}

// MARK: - 自检

enum MenuBarOrganizerCheck {
    static func run() {
        precondition(AppPage.menuBar == 10 && AppPage.settings == 11)
        precondition(AppPage.all.contains(AppPage.menuBar) && !AppPage.all.contains(AppPage.settings))
        precondition(AppTabBar.tabs.count == AppTabBar.columns * AppTabBar.rowCount)
        precondition(AppTabBar.tabs.count == 12 && AppTabBar.columns == 6 && AppTabBar.rowCount == 2)
        precondition(AppTabBar.tabs.map(\.id).count == Set(AppTabBar.tabs.map(\.id)).count)
        precondition(AppTabBar.tabs[10].id == AppPage.menuBar && AppTabBar.tabs[11].id == AppPage.settings)
        precondition(AppTabBar.shortcutKey(for: AppPage.menuBar) != nil)
        precondition(AppTabBar.shortcutKey(for: AppPage.settings) == nil)
        precondition(AppTabBar.shortcutKey(for: AppPage.battery) != nil)
        precondition(MenuBarOrganizerSupport.isInApplicationsFolder("/Applications/菜鱼 Mac 小助手.app"))
        precondition(!MenuBarOrganizerSupport.isInApplicationsFolder("/Users/me/Applications/菜鱼.app"))
        precondition(!MenuBarOrganizerSupport.isInApplicationsFolder("/Users/me/Downloads/菜鱼.app"))
        precondition(MenuBarOrganizerSupport.isInApplicationsFolder("/Applications/Utilities/Foo.app"))
        precondition(MenuBarOrganizerSupport.outsideApplications("/Applications/Foo.app") == false)
        precondition(MenuBarOrganizerSupport.outsideApplications("/Users/me/Applications/Foo.app") == true)
        precondition(MenuBarOrganizerSupport.outsideApplications("/System/Applications/Calculator.app") == false)
        precondition(MenuBarOrganizerSupport.outsideApplications(nil) == false)
        precondition(MenuBarOrganizerSupport.systemItemIDs == Array(0..<64))
        precondition(MenuBarOrganizerSupport.collapseLength(screenWidths: [1440]) == 2880)
        precondition(MenuBarOrganizerSupport.collapseLength(screenWidths: [6000]) == 10_000)
        precondition(MenuBarOrganizerSupport.collapseLength(screenWidths: [100]) == 500)
        precondition(MenuBarOrganizerSupport.collapseLength(screenWidths: []) == 2880)

        let preview = Monitor(preview: true)
        precondition(!preview.menuBarOrganizerEnabled && preview.menuBarOrganizerHiddenApps.isEmpty)
        precondition(preview.menuBarOrganizerAutoHide == 0 && !preview.menuBarOrganizerStartCollapsed && !preview.menuBarOrganizerCollapsed)
        preview.setMenuBarOrganizerHiddenApp("com.example.one", hidden: true)
        preview.setMenuBarOrganizerHiddenApp("com.example.two", hidden: true)
        precondition(preview.menuBarOrganizerHiddenApps == ["com.example.one", "com.example.two"])
        preview.setMenuBarOrganizerHiddenApp("com.example.one", hidden: false)
        precondition(preview.menuBarOrganizerHiddenApps == ["com.example.two"])
        preview.clearMenuBarOrganizerHiddenApps()
        precondition(preview.menuBarOrganizerHiddenApps.isEmpty)
        preview.navigateToMenuBarOrganizer()
        precondition(preview.page == AppPage.menuBar)

        let scanned = [
            MenuBarAppItem(bundleIdentifier: "com.example.visible", name: "可见应用", itemCount: 2),
            MenuBarAppItem(bundleIdentifier: "com.example.unreadable", name: "拒绝读取", itemCount: 0, isUnreadable: true),
        ]
        let merged = MenuBarOrganizerController.mergeItems(
            scanned: scanned,
            hidden: ["com.example.hidden"],
            knownNames: ["com.example.hidden": "已隐藏应用"]
        )
        precondition(merged.count == 3)
        precondition(merged.contains { $0.bundleIdentifier == "com.example.hidden" && !$0.isPresent && $0.name == "已隐藏应用" })
        precondition(merged.contains { $0.bundleIdentifier == "com.example.unreadable" && $0.isUnreadable })
        precondition(merged.first?.isPresent == true)

        print("Menu bar organizer checks passed: native bridge \(MenuBarOrganizerSupport.nativeEngineAvailable ? "available" : "unavailable"), 12 tabs, hidden list merge, spacer bounds")
    }
}
