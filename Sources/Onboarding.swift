import SwiftUI
import AppKit
import ApplicationServices
import CoreGraphics
import UserNotifications

/// The optional system permissions this app can ask for. Nothing here is required
/// for the core battery, hardware, activity or clipboard views.
enum SystemPermission: String, CaseIterable, Identifiable {
    case inputMonitoring
    case accessibility
    case screenRecording
    case notifications

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inputMonitoring: return "输入监控"
        case .accessibility: return "辅助功能"
        case .screenRecording: return "屏幕录制"
        case .notifications: return "通知"
        }
    }

    var icon: String {
        switch self {
        case .inputMonitoring: return "keyboard"
        case .accessibility: return "cursorarrow.click.2"
        case .screenRecording: return "camera.viewfinder"
        case .notifications: return "bell"
        }
    }

    var subtitle: String {
        switch self {
        case .inputMonitoring: return "用于「键盘记录」后台统计"
        case .accessibility: return "用于窗口 / 全景调度台、充电上限与菜单栏图标整理"
        case .screenRecording: return "用于「截图」页的区域截图"
        case .notifications: return "用于断网提醒"
        }
    }

    var purpose: String {
        switch self {
        case .inputMonitoring:
            return "允许菜鱼读取按键按下与松开事件，用来累计键位次数、热力图和里程碑。"
        case .accessibility:
            return "允许读取和排列其他应用的窗口位置、识别菜单栏中的应用图标，并在你点击充电上限时操作系统滑块。"
        case .screenRecording:
            return "允许使用系统交互式区域截图，把选区图片钉在桌面或做本机 OCR。"
        case .notifications:
            return "允许在网络路径断开时发送系统通知提醒。"
        }
    }

    var privacy: String {
        switch self {
        case .inputMonitoring:
            return "只监听事件计数，不保存输入内容、顺序、剪贴板或应用名；暂停或退出即停止。"
        case .accessibility:
            return "窗口信息只在打开「窗口」页、呼出切换面板或全景调度台时读取，窗口标题不写入历史；菜单栏图标整理只读取哪些应用在菜单栏显示图标，隐藏名单与已见过的应用名称仅保存在本机，不同步、不上传。"
        case .screenRecording:
            return "只在你主动使用区域截图时截取所选区域，不抓整屏，也不后台上传。"
        case .notifications:
            return "只使用本机系统通知；不会上传数据。断网提醒默认开启，授权后自动生效，可在设置中关闭。"
        }
    }

    var location: String {
        switch self {
        case .inputMonitoring: return "系统设置 → 隐私与安全性 → 输入监控"
        case .accessibility: return "系统设置 → 隐私与安全性 → 辅助功能"
        case .screenRecording: return "系统设置 → 隐私与安全性 → 屏幕录制"
        case .notifications: return "系统设置 → 通知 → 菜鱼 Mac 小助手"
        }
    }

    var settingsURLs: [URL] {
        let raw: [String]
        switch self {
        case .inputMonitoring:
            raw = ["x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]
        case .accessibility:
            raw = ["x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]
        case .screenRecording:
            raw = ["x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"]
        case .notifications:
            raw = [
                "x-apple.systempreferences:com.apple.Notifications-Settings.extension",
                "x-apple.systempreferences:com.apple.preference.notifications",
            ]
        }
        return raw.compactMap(URL.init(string:))
    }
}

enum PermissionState: Equatable {
    case notRequested
    case granted
    case denied
    case unavailable

    var label: String {
        switch self {
        case .notRequested: return "待申请"
        case .granted: return "已授权"
        case .denied: return "未授权"
        case .unavailable: return "不可用"
        }
    }

    var icon: String {
        switch self {
        case .notRequested: return "circle.dashed"
        case .granted: return "checkmark.circle.fill"
        case .denied: return "exclamationmark.circle"
        case .unavailable: return "minus.circle"
        }
    }
}

/// Injectable checks/requests so isolated diagnostics never trigger real TCC
/// prompts or open System Settings.
struct PermissionProbe {
    var inputMonitoring: () -> Bool
    var accessibility: () -> Bool
    var screenRecording: () -> Bool
    var notificationState: (@escaping (PermissionState) -> Void) -> Void
    var requestInputMonitoring: () -> Bool
    var requestAccessibility: () -> Bool
    var requestScreenRecording: () -> Bool
    var requestNotifications: (@escaping (PermissionState, String?) -> Void) -> Void
    var openSettings: (SystemPermission) -> Void

    static let live = PermissionProbe(
        inputMonitoring: { CGPreflightListenEventAccess() },
        accessibility: { AXIsProcessTrusted() },
        screenRecording: { CGPreflightScreenCaptureAccess() },
        notificationState: { done in
            guard Bundle.main.bundleIdentifier != nil else {
                done(.unavailable)
                return
            }
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let status = settings.authorizationStatus
                let state: PermissionState
                if status == .authorized || status == .provisional {
                    state = .granted
                } else if status == .denied {
                    state = .denied
                } else {
                    state = .notRequested
                }
                DispatchQueue.main.async { done(state) }
            }
        },
        requestInputMonitoring: { CGRequestListenEventAccess() },
        requestAccessibility: {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            return AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        },
        requestScreenRecording: { CGRequestScreenCaptureAccess() },
        requestNotifications: { done in
            guard Bundle.main.bundleIdentifier != nil else {
                done(.unavailable, "需从应用包启动")
                return
            }
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { granted, error in
                let detail = error?.localizedDescription
                DispatchQueue.main.async {
                    done(granted ? .granted : .denied, detail)
                }
            }
        },
        openSettings: { permission in
            for url in permission.settingsURLs where NSWorkspace.shared.open(url) { return }
        }
    )
}

final class PermissionCenter: ObservableObject {
    static let requestedKey = "permissionWizard.requested.v1"
    static let firstRunKey = "onboarding.v1"
    static let summaryStep = SystemPermission.allCases.count

    let isPreview: Bool
    private let defaults: UserDefaults?
    private let probe: PermissionProbe
    private var timer: Timer?

    @Published private(set) var states: [SystemPermission: PermissionState] = [:]
    @Published private(set) var messages: [SystemPermission: String] = [:]
    @Published private(set) var requested: Set<SystemPermission> = []
    @Published var step = 0

    init(preview: Bool, defaults: UserDefaults? = nil, probe: PermissionProbe = .live) {
        isPreview = preview
        self.defaults = preview ? nil : defaults
        self.probe = probe
        if preview {
            states = Dictionary(uniqueKeysWithValues: SystemPermission.allCases.map { ($0, .notRequested) })
        } else {
            let saved = defaults?.stringArray(forKey: Self.requestedKey) ?? []
            requested = Set(saved.compactMap(SystemPermission.init(rawValue:)))
        }
    }

    deinit { timer?.invalidate() }

    var grantedCount: Int {
        SystemPermission.allCases.filter { states[$0] == .granted }.count
    }

    var isSummary: Bool { step >= Self.summaryStep }

    func state(for permission: SystemPermission) -> PermissionState {
        states[permission] ?? .notRequested
    }

    func message(for permission: SystemPermission) -> String {
        messages[permission] ?? ""
    }

    func configurePreview(states: [SystemPermission: PermissionState], step: Int = 0,
                          messages: [SystemPermission: String] = [:]) {
        guard isPreview else { return }
        self.states = states
        self.step = step
        self.messages = messages
    }

    func next() {
        step = min(step + 1, Self.summaryStep)
    }

    func previous() {
        step = max(0, step - 1)
    }

    func jump(to index: Int) {
        step = min(max(0, index), Self.summaryStep)
    }

    private func resolved(_ granted: Bool, for permission: SystemPermission) -> PermissionState {
        if granted { return .granted }
        return requested.contains(permission) ? .denied : .notRequested
    }

    private func publish(_ state: PermissionState, for permission: SystemPermission) {
        let old = states[permission]
        if old != state { states[permission] = state }
        if let old, old != .granted, state == .granted {
            messages[permission] = "已检测到授权，可以继续。"
        }
    }

    func refresh() {
        guard !isPreview else { return }
        var updated = states
        updated[.inputMonitoring] = resolved(probe.inputMonitoring(), for: .inputMonitoring)
        updated[.accessibility] = resolved(probe.accessibility(), for: .accessibility)
        updated[.screenRecording] = resolved(probe.screenRecording(), for: .screenRecording)
        if updated != states { states = updated }
        probe.notificationState { [weak self] state in
            guard let self else { return }
            let resolved: PermissionState
            if state == .notRequested && self.requested.contains(.notifications) { resolved = .denied }
            else { resolved = state }
            self.publish(resolved, for: .notifications)
        }
    }

    private func markRequested(_ permission: SystemPermission) {
        guard requested.insert(permission).inserted else { return }
        defaults?.set(requested.map(\.rawValue).sorted(), forKey: Self.requestedKey)
    }

    func request(_ permission: SystemPermission) {
        guard !isPreview else { return }
        markRequested(permission)
        messages[permission] = "正在向系统申请…"
        switch permission {
        case .inputMonitoring:
            let granted = probe.requestInputMonitoring()
            publish(resolved(granted, for: permission), for: permission)
            messages[permission] = granted
                ? "输入监控已授权，键盘记录会自动开始统计。"
                : "已请求输入监控权限。请到「系统设置 → 隐私与安全性 → 输入监控」打开菜鱼，返回后会自动刷新。"
        case .accessibility:
            let granted = probe.requestAccessibility()
            publish(resolved(granted, for: permission), for: permission)
            messages[permission] = granted
                ? "辅助功能已授权，可以继续。打开「窗口」页会自动显示窗口与 CPU / 内存，也可在电池页调整充电上限或整理菜单栏图标。"
                : "已请求辅助功能权限。请在「系统设置 → 隐私与安全性 → 辅助功能」打开菜鱼，返回后会自动刷新。"
        case .screenRecording:
            let granted = probe.requestScreenRecording()
            publish(resolved(granted, for: permission), for: permission)
            messages[permission] = granted
                ? "屏幕录制已授权，可以继续。可到「截图」页使用区域截图或快捷键。"
                : "已请求屏幕录制权限。macOS 可能要求退出并重新打开菜鱼后生效；返回后会自动刷新。"
        case .notifications:
            probe.requestNotifications { [weak self] state, detail in
                guard let self else { return }
                self.publish(state, for: permission)
                switch state {
                case .granted:
                    self.messages[permission] = "通知已授权，「断网时通知」默认开启并自动生效。"
                case .denied:
                    self.messages[permission] = detail.map { "通知授权失败：\($0)" }
                        ?? "未获得通知授权，可在系统设置中手动开启。"
                case .unavailable:
                    self.messages[permission] = detail ?? "无法使用系统通知，请从应用包启动。"
                case .notRequested:
                    self.messages[permission] = "还没有收到通知授权结果，可再次申请或直接去系统设置。"
                }
            }
        }
    }

    func openSettings(_ permission: SystemPermission) {
        guard !isPreview else { return }
        markRequested(permission)
        probe.openSettings(permission)
        refresh()
        if state(for: permission) != .granted {
            messages[permission] = "已打开系统设置。开启后回到菜鱼，状态会自动刷新。"
        }
    }

    func startMonitoring() {
        guard !isPreview, timer == nil else { return }
        refresh()
        let timer = Timer(timeInterval: 1.2, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }
}

/// First-run / settings permission wizard. One permission per card, with live
/// status, request button, direct System Settings link and skip controls.
struct OnboardingView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var center: PermissionCenter
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.pondStaticPreview) private var staticPreview
    private var reduced: Bool { systemReduced || staticPreview }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if center.isSummary { summary } else { permissionStep }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("onboarding.page")
        .onAppear {
            center.refresh()
            center.startMonitoring()
        }
        .onDisappear { center.stopMonitoring() }
        .onChange(of: model.popoverVisible) { visible in
            if visible {
                center.refresh()
                center.startMonitoring()
            } else {
                center.stopMonitoring()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            center.refresh()
        }
    }

    private var permissions: [SystemPermission] { SystemPermission.allCases }

    private func permission(at step: Int) -> SystemPermission {
        permissions[min(max(step, 0), permissions.count - 1)]
    }

    private func color(for state: PermissionState) -> Color {
        switch state {
        case .granted: return model.mint
        case .denied: return model.pondWarmInk
        case .notRequested: return model.muted
        case .unavailable: return model.coral
        }
    }

    private var permissionStep: some View {
        let permission = permission(at: center.step)
        let state = center.state(for: permission)
        return VStack(alignment: .leading, spacing: 9) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Label("按需授权 · 全部可选", systemImage: "wand.and.stars")
                        .font(.system(size: 11.5, weight: .semibold)).foregroundColor(model.mint)
                    Spacer(minLength: 4)
                    Text("\(min(center.step + 1, permissions.count)) / \(permissions.count)")
                        .font(.system(size: 10.5, weight: .medium)).monospacedDigit().foregroundColor(model.muted)
                }
                Text("不用一次全开。只申请你需要的权限；未授权也能使用电池、硬件、活动与剪贴板。")
                    .font(.system(size: 11)).foregroundColor(model.muted)
                    .fixedSize(horizontal: false, vertical: true)
                stepBar
            }
            ScrollView {
                permissionCard(permission, state: state)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.bottom, 3)
            }
            .scrollIndicators(.visible)
            actions(permission, state: state)
        }
        .transition(.opacity)
    }

    private var stepBar: some View {
        HStack(spacing: 4) {
            ForEach(permissions) { permission in
                let state = center.state(for: permission)
                Capsule()
                    .fill(state == .granted ? model.mint : state == .denied ? model.apricot : model.muted.opacity(0.22))
                    .frame(height: 4)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("权限进度 \(min(center.step + 1, permissions.count)) / \(permissions.count)")
    }

    private func permissionCard(_ permission: SystemPermission, state: PermissionState) -> some View {
        let ink = color(for: state)
        let message = center.message(for: permission)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous).fill(ink.opacity(0.12))
                    Image(systemName: permission.icon).font(.system(size: 16, weight: .semibold)).foregroundColor(ink)
                }
                .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(permission.title).font(.system(size: 17, weight: .bold, design: .rounded))
                    Text(permission.subtitle).font(.system(size: 10.5)).foregroundColor(model.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                StatusChip(text: state.label, icon: state.icon, color: ink)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(permission.purpose).font(.system(size: 12.5)).foregroundColor(model.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(permission.privacy).font(.system(size: 11)).foregroundColor(model.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(9).frame(maxWidth: .infinity, alignment: .leading)
            .background(model.mint.opacity(model.light ? 0.055 : 0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            if !message.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: state == .granted ? "checkmark.circle" : "info.circle")
                        .font(.system(size: 10, weight: .semibold)).padding(.top, 1)
                    Text(message).font(.system(size: 10.5)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundColor(state == .granted ? model.mint : model.pondWarmInk)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(permission.location).font(.system(size: 9.5)).foregroundColor(model.muted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button { center.openSettings(permission) } label: {
                        Label("打开系统设置 ↗", systemImage: "gearshape").font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.link)
                    .accessibilityLabel("打开系统设置：\(permission.title)")
                    if state != .granted {
                        Button { center.refresh() } label: {
                            Label("重新检测", systemImage: "arrow.clockwise").font(.system(size: 11, weight: .medium))
                        }
                        .buttonStyle(.link)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .caiyuCard(model, radius: 16, padding: 13)
    }

    private func primaryTitle(_ permission: SystemPermission, _ state: PermissionState) -> String {
        let last = center.step == permissions.count - 1
        switch state {
        case .granted: return last ? "查看总览" : "下一步"
        case .denied: return "打开系统设置"
        case .unavailable: return last ? "查看总览" : "下一步"
        case .notRequested: return "申请\(permission.title)"
        }
    }

    private func primaryIcon(_ state: PermissionState) -> String {
        switch state {
        case .granted, .unavailable: return "arrow.right"
        case .denied: return "gearshape"
        case .notRequested: return "hand.raised"
        }
    }

    private func actions(_ permission: SystemPermission, state: PermissionState) -> some View {
        VStack(spacing: 8) {
            Button {
                switch state {
                case .granted, .unavailable:
                    center.next()
                case .denied:
                    center.openSettings(permission)
                case .notRequested:
                    center.request(permission)
                }
            } label: {
                Label(primaryTitle(permission, state), systemImage: primaryIcon(state))
                    .frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(PondActionStyle(model: model, prominent: true))
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("onboarding.primary")
            HStack(spacing: 10) {
                Button(center.step == 0 ? "稍后设置" : "上一步") {
                    if center.step == 0 { onClose() } else { center.previous() }
                }
                .buttonStyle(.link).font(.system(size: 11.5))
                Spacer(minLength: 4)
                if state != .granted {
                    Button("跳过此项") { center.next() }
                        .buttonStyle(.link).font(.system(size: 11.5))
                        .accessibilityLabel("跳过\(permission.title)")
                } else {
                    Text(center.step == permissions.count - 1 ? "最后一项" : "已授权，继续下一项")
                        .font(.system(size: 10.5)).foregroundColor(model.muted)
                }
            }
        }
        .animation(reduced ? nil : .easeOut(duration: 0.16), value: center.step)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("权限检查总览").font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer(minLength: 4)
                StatusChip(text: "已授权 \(center.grantedCount) / \(permissions.count)",
                           icon: "checkmark.shield", color: center.grantedCount == permissions.count ? model.mint : model.muted)
            }
            Text("全部权限都可选。之后可在「设置 → 新手设置与权限」重新打开；系统设置改变后这里会自动刷新。")
                .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(permissions) { permission in
                        let state = center.state(for: permission)
                        Button {
                            if let index = permissions.firstIndex(of: permission) { center.jump(to: index) }
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: permission.icon)
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(color(for: state))
                                    .frame(width: 25, height: 25)
                                    .background(color(for: state).opacity(0.11), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(permission.title).font(.system(size: 13, weight: .semibold))
                                    Text(permission.subtitle).font(.system(size: 10)).foregroundColor(model.muted)
                                        .lineLimit(1).minimumScaleFactor(0.8)
                                }
                                Spacer(minLength: 4)
                                StatusChip(text: state.label, icon: state.icon, color: color(for: state))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .semibold)).foregroundColor(model.muted)
                            }
                            .padding(.horizontal, 9).padding(.vertical, 8)
                            .background(model.surface.opacity(model.light ? 0.84 : 0.72), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(CaiyuPressStyle(scale: 0.98))
                        .accessibilityLabel("\(permission.title)，\(state.label)，查看该项")
                    }
                }
                .padding(.horizontal, 1).padding(.bottom, 3)
            }
            .scrollIndicators(.visible)
            Button { onClose() } label: {
                Label("完成并返回", systemImage: "checkmark").frame(maxWidth: .infinity, minHeight: 30)
            }
            .buttonStyle(PondActionStyle(model: model, prominent: true))
            .keyboardShortcut(.defaultAction)
            HStack(spacing: 10) {
                Button("重新检查全部") { center.refresh() }
                    .buttonStyle(.link).font(.system(size: 11.5))
                Spacer(minLength: 4)
                Text("不授权不影响核心功能")
                    .font(.system(size: 10.5)).foregroundColor(model.muted)
            }
        }
        .transition(.opacity)
    }
}

enum OnboardingCheck {
    private static func expect(_ condition: Bool, _ name: String) {
        if !condition {
            FileHandle.standardError.write(Data("OnboardingCheck failed: \(name)\n".utf8))
            exit(1)
        }
    }

    static func run() {
        expect(SystemPermission.allCases.count == 4, "permission count")
        expect(SystemPermission.allCases.map(\.title) == ["输入监控", "辅助功能", "屏幕录制", "通知"], "permission titles")
        expect(SystemPermission.allCases.allSatisfy { !$0.settingsURLs.isEmpty && !$0.purpose.isEmpty && !$0.privacy.isEmpty }, "catalog copy and urls")
        expect(PermissionState.granted.label == "已授权" && PermissionState.denied.label == "未授权", "state labels")
        expect(PermissionCenter.summaryStep == 4, "summary index")

        let suite = "io.github.cykx-ok.caiyu-mac.onboarding-check.\(UUID())"
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        let flags = MockFlags()
        var events: [String] = []
        let probe = PermissionProbe(
            inputMonitoring: { flags.input },
            accessibility: { flags.accessibility },
            screenRecording: { flags.screen },
            notificationState: { done in done(flags.notification) },
            requestInputMonitoring: { flags.input = true; events.append("request.input"); return true },
            requestAccessibility: { events.append("request.ax"); flags.accessibility = false; return false },
            requestScreenRecording: { events.append("request.screen"); flags.screen = false; return false },
            requestNotifications: { done in events.append("request.notifications"); flags.notification = .granted; done(.granted, nil) },
            openSettings: { permission in events.append("open.\(permission.rawValue)") }
        )
        let center = PermissionCenter(preview: false, defaults: store, probe: probe)
        center.refresh()
        expect(SystemPermission.allCases.allSatisfy { center.state(for: $0) == .notRequested }, "initial states")
        expect(center.grantedCount == 0 && !center.isSummary, "initial count")
        expect(center.step == 0, "initial step")

        center.request(.inputMonitoring)
        expect(center.state(for: .inputMonitoring) == .granted && center.grantedCount == 1, "request input granted")
        expect(center.message(for: .inputMonitoring).contains("已授权"), "input message")
        expect(center.requested.contains(.inputMonitoring), "requested input persisted")
        expect(store.stringArray(forKey: PermissionCenter.requestedKey)?.contains("inputMonitoring") == true, "store requested key")

        center.request(.accessibility)
        expect(center.state(for: .accessibility) == .denied, "request accessibility denied")
        expect(center.message(for: .accessibility).contains("自动刷新"), "accessibility guidance")
        expect(events.contains("request.ax"), "request ax invoked")

        center.request(.notifications)
        expect(center.state(for: .notifications) == .granted && center.grantedCount == 2, "notification granted")
        expect(center.message(for: .notifications).contains("断网时通知"), "notification message")

        center.openSettings(.screenRecording)
        expect(events.contains("open.screenRecording"), "open settings invoked")
        expect(center.state(for: .screenRecording) == .denied, "open settings marks requested")
        expect(center.message(for: .screenRecording).contains("系统设置"), "open settings message")

        center.jump(to: 99)
        expect(center.isSummary && center.step == 4, "jump clamp high")
        center.previous()
        expect(center.step == 3 && !center.isSummary, "previous")
        center.next()
        expect(center.isSummary, "next to summary")
        center.previous(); center.previous(); center.previous(); center.previous(); center.previous()
        expect(center.step == 0, "previous clamp low")
        center.jump(to: 2)
        expect(center.step == 2, "jump")
        center.stopMonitoring()
        center.stopMonitoring()

        let reopened = PermissionCenter(preview: false, defaults: store, probe: probe)
        reopened.refresh()
        expect(reopened.state(for: .accessibility) == .denied && reopened.state(for: .notifications) == .granted, "reload states")
        expect(reopened.requested.contains(.screenRecording), "reload requested")

        let preview = PermissionCenter(preview: true)
        preview.configurePreview(states: [.inputMonitoring: .granted, .accessibility: .denied],
                                 step: 1, messages: [.accessibility: "测试提示"])
        expect(preview.state(for: .inputMonitoring) == .granted && preview.state(for: .accessibility) == .denied, "preview states")
        expect(preview.grantedCount == 1 && preview.step == 1 && preview.message(for: .accessibility) == "测试提示", "preview config")
        preview.request(.inputMonitoring)
        expect(events.filter { $0 == "request.input" }.count == 1, "preview request no-op")

        let model = Monitor(preview: true)
        expect(!model.showOnboarding, "preview onboarding off")
        model.permissions.jump(to: 2)
        model.beginOnboarding()
        expect(model.showOnboarding && model.permissions.step == 0, "begin onboarding resets step")
        model.navigateToLab(.wifi)
        expect(!model.showOnboarding && model.page == AppPage.wifi, "navigation exits onboarding")
        model.beginOnboarding()
        model.finishOnboarding()
        expect(!model.showOnboarding, "finish onboarding")
        expect(Dashboard.size(for: AppPage.battery, onboarding: true).width == 396, "onboarding size width")
        print("Onboarding checks passed: catalog, request states, persistence, navigation, preview isolation")
    }

    private final class MockFlags {
        var input = false
        var accessibility = false
        var screen = false
        var notification = PermissionState.notRequested
    }
}
