import SwiftUI
import UniformTypeIdentifiers

/// 设置页：通用开关、桌面组件和键盘记录备份都收在这里，避免占用首页标签。
struct SettingsView: View {
    @ObservedObject var model: Monitor
    @ObservedObject private var pond: Pond
    @ObservedObject private var permissions: PermissionCenter
    @State private var backupMessage = ""
    @State private var importing = false
    @State private var exportKind: SettingsExport = .pondBackup
    @State private var exportDocument: PondArchiveDocument?
    @State private var confirmReset = false
    @State private var confirmClearActivity = false
    @State private var activityMessage = ""
    @State private var settingsQuery = ""

    init(model: Monitor) {
        self.model = model
        self.pond = model.pond
        _permissions = ObservedObject(wrappedValue: model.permissions)
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 10.5, weight: .semibold)).foregroundColor(model.muted)
                    TextField("搜索设置快捷开关，例如 提醒 / 风扇 / 加密 / 胶囊", text: $settingsQuery)
                        .textFieldStyle(.plain).font(.system(size: 11.5))
                        .accessibilityLabel("搜索设置")
                    if !settingsQuery.isEmpty {
                        Button { settingsQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 10.5)).foregroundColor(model.muted)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9).padding(.vertical, 6)
                .background(model.surface.opacity(0.78), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(model.hairline, lineWidth: 1))
                if !settingsQuery.isEmpty {
                    SettingsQuickFind(model: model, query: settingsQuery)
                }
                section("新手设置与权限") {
                    HStack(spacing: 8) {
                        label("sparkles", "权限向导", "逐项检测输入监控、辅助功能、屏幕录制与通知")
                        Spacer(minLength: 4)
                        Button("打开向导") { model.beginOnboarding() }
                            .buttonStyle(PondActionStyle(model: model, prominent: true))
                    }
                    Text("当前已授权 \(permissions.grantedCount) / \(SystemPermission.allCases.count) 项 · 全部可选，不授权也能使用核心功能；也可以点击右上角菜单栏图标 → 右键「新手设置与权限…」。")
                        .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                }
                section("通用") {
                    HStack {
                        label("power", "开机自动启动", "登录后在菜单栏待命，不打开窗口")
                        Spacer(minLength: 6)
                        CaiyuSwitch(model: model, label: "开机自动启动", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                    }
                    HStack {
                        label("circle.lefthalf.filled", "界面主题", "日间清爽，深海沉浸")
                        Spacer(minLength: 6)
                        CaiyuSegmented(
                            model: model,
                            options: [("日间", true), ("深海", false)],
                            selection: $model.light,
                            compact: true
                        )
                        .frame(width: 112)
                    }
                    if !model.settingsMessage.isEmpty {
                        Text(model.settingsMessage).font(.caption).foregroundColor(model.coral)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                section("快捷面板与快捷键") {
                    settingRow("macwindow.on.rectangle", "左键点击菜单栏图标打开全景调度台",
                               "默认关闭：左键打开小面板；开启后左键直达全屏界面，右键菜单不变", isOn: $model.menuClickOverview)
                    ShortcutRecorderRow(model: model, action: .windowSwitcher)
                    Divider().opacity(0.5)
                    ShortcutRecorderRow(model: model, action: .commandCenter)
                    Divider().opacity(0.5)
                    ShortcutRecorderRow(model: model, action: .regionCapture)
                    HStack(spacing: 8) {
                        Button {
                            CommandCenterController.shared.show()
                        } label: {
                            Label("立即打开全景调度台", systemImage: "rectangle.3.group")
                        }
                        .buttonStyle(PondActionStyle(model: model, prominent: true))
                        .disabled(model.pond.isPreview)
                        Spacer(minLength: 0)
                        Text("全屏查看窗口与 CPU / 内存").font(.system(size: 10.5)).foregroundColor(model.muted)
                    }
                }
                section("活动与网络") {
                    settingRow("arrow.up.arrow.down", "菜单栏显示实时网速", "下载与上传速率；关闭后恢复菜鱼图标", isOn: $model.menuBarNetwork)
                    if let issue = model.activityStorageIssue {
                        Label("活动与网络历史已暂停记录", systemImage: "exclamationmark.triangle")
                            .font(.caption.bold()).foregroundColor(model.pondWarmInk)
                        Text(issue + " 下方两个记录开关仅决定清除后的记录方式。")
                            .font(.caption).foregroundColor(model.pondWarmInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Button("另存活动与网络原档…") { prepareExport(.activityOriginal) }
                            .disabled(model.activityRecoveryArchive == nil)
                            .controlSize(.small)
                    }
                    settingRow("macbook", "应用与屏幕统计", "前台用时、切换与开屏次数；连续 5 分钟无输入后计为空闲", isOn: $model.trackingActivity)
                    if !model.workApps.isEmpty && model.activityStorageIssue == nil {
                        HStack {
                            Text("已标记 \(model.workApps.count) 款工作应用")
                            Spacer()
                            Button("取消全部标记") { model.clearWorkApps() }.buttonStyle(.link)
                        }.font(.system(size: 12)).foregroundColor(model.muted)
                        .help("工作标记是本机偏好，保留到你取消或清除数据。")
                    }
                    settingRow("chart.xyaxis.line", "保存网络历史", "按日记录流量、上下行峰值和路径断连，保留 30 天", isOn: $model.trackingNetwork)
                    settingRow("wifi", "断网时通知", "网络路径从可用变为不可用时提醒；默认开启，需允许系统通知", isOn: $model.networkAlerts)
                    Text("活动与键盘记录分开保存。仅本机保留前台应用名称、标识和时长等汇总；不读窗口标题、网页地址或输入内容，也不主动探测外网。断网提醒需允许系统通知。")
                        .font(.system(size: 12)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    if !model.networkAlertMessage.isEmpty {
                        Text(model.networkAlertMessage).font(.system(size: 12)).foregroundColor(model.pondWarmInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if model.activityStorageIssue == nil {
                        Button("导出活动与网络汇总 JSON…") { prepareExport(.activity) }
                            .disabled(model.activity.days.isEmpty)
                            .controlSize(.small)
                        Text("包含近 30 天的应用名称、标识、前台时长与切换，以及按日汇总的活跃、空闲、唤醒、流量、峰值和断连。不含实时曲线和工作标记。")
                            .font(.caption).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    }
                    if !activityMessage.isEmpty {
                        Text(activityMessage).font(.caption).foregroundColor(model.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Divider()
                    HStack {
                        Button(role: .destructive) { confirmClearActivity = true } label: {
                            Label("清除活动与网络数据…", systemImage: "trash")
                        }.buttonStyle(.link).font(.caption)
                            .disabled(!model.canClearActivityData)
                        Spacer()
                        Text("最多保留 30 天").font(.system(size: 9)).foregroundColor(model.muted)
                    }
                }
                section("桌面小组件") {
                    settingRow("waveform.path.ecg", "系统资源", "CPU、内存、磁盘占用与负载提示", isOn: model.binding(for: .resources))
                    settingRow("network", "网络", "实时上下行网速与近 2 分钟趋势", isOn: model.binding(for: .network))
                    settingRow("battery.75", "电池", "电量、电池净功率与充电器额定功率", isOn: model.binding(for: .battery))
                    settingRow("display", "屏幕", "亮度、刷新率与今日活跃时长", isOn: model.binding(for: .screen))
                    settingRow("clock", "时钟", "大号时间、日期问候与今日进度", isOn: model.binding(for: .clock))
                    Text("首次安装默认全部关闭，按需开启；更细的卡片选项、原生预览和模板在「组件」页管理。")
                        .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                }
                section("键盘记录数据") {
                    if let issue = pond.storageIssue {
                        Text(issue).font(.system(size: 10.5)).foregroundColor(model.pondWarmInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if pond.recoveryArchive != nil {
                        Button("另存受保护的键盘记录原档…") { prepareExport(.pondOriginal) }
                            .controlSize(.small)
                    }
                    Text("备份只含键位计数、时段汇总和解锁记录，不含输入内容。恢复时与现有记录合并。")
                        .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("导出备份…") { prepareExport(.pondBackup) }.disabled(pond.isPreview || pond.storageIssue != nil)
                        Button("恢复备份") { backupMessage = ""; importing = true }.disabled(pond.isPreview)
                        Spacer()
                    }.controlSize(.small)
                    Divider()
                    Button(role: .destructive) { confirmReset = true } label: { Label("清空键盘记录…", systemImage: "trash") }
                        .buttonStyle(.link).font(.caption).disabled(model.pond.isPreview)
                    Text("清空会暂停统计并重置等级与解锁记录；可以先导出备份。")
                        .font(.caption2).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    if !backupMessage.isEmpty {
                        Text(backupMessage).font(.caption).foregroundColor(model.ink).fixedSize(horizontal: false, vertical: true)
                    }
                }
                SettingsAdvancedView(model: model)
                    .id("advanced-settings")
                HStack(spacing: 6) {
                    Text("菜鱼 Mac 小助手 v\(version)").font(.caption2).foregroundColor(model.muted)
                    Spacer()
                    Button("GitHub ↗") { NSWorkspace.shared.open(URL(string: "https://github.com/cykx-ok/caiyu-mac")!) }
                        .buttonStyle(.link).font(.caption2)
                }.padding(.horizontal, 2)
            }
        }
        .scrollIndicators(.visible)
        .alert("清空键盘记录？", isPresented: $confirmReset) {
            Button("取消", role: .cancel) {}
            Button("清空并暂停", role: .destructive) {
                model.pond.reset()
                backupMessage = "键盘记录已清空，统计已暂停。"
            }
        } message: { Text("将删除本机键位统计、经验、解锁记录和受保护的键盘记录原档，不能撤销。已导出的文件不受影响。") }
        .alert("清除本机活动与网络数据？", isPresented: $confirmClearActivity) {
            Button("取消", role: .cancel) {}
            Button("确认清除", role: .destructive) {
                guard model.canClearActivityData else { return }
                model.clearActivityData()
                activityMessage = "应用活动与网络统计已清除。"
            }
        } message: {
            Text("将永久删除本机全部应用与屏幕统计、工作标记、网络历史、实时曲线和受保护的活动原档。此操作不可撤销，请先另存需要的原档。键盘记录和已导出的文件不受影响。清除后按当前开关重新记录。")
        }
        .onAppear {
            model.refreshLaunchAtLogin()
            permissions.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            permissions.refresh()
        }
        .fileExporter(isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
                      document: exportDocument,
                      contentType: exportKind.contentType,
                      defaultFilename: exportKind.filename) { [exportKind] result in
            setExportMessage(SettingsExport.message(for: result), for: exportKind)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    try model.pond.restoreBackup(from: url)
                    backupMessage = "已合并备份：\(url.lastPathComponent)"
                } catch {
                    guard !SettingsExport.isCancellation(error) else { return }
                    backupMessage = "恢复失败：\(error.localizedDescription)"
                }
            case .failure(let error):
                guard !SettingsExport.isCancellation(error) else { return }
                backupMessage = "恢复失败：\(error.localizedDescription)"
            }
        }
    }

    private func prepareExport(_ kind: SettingsExport) {
        guard exportDocument == nil else { return }
        setExportMessage("", for: kind)
        do {
            exportKind = kind
            exportDocument = try kind.document(from: model)
        } catch {
            setExportMessage(SettingsExport.message(for: .failure(error)), for: kind)
        }
    }

    private func setExportMessage(_ message: String, for kind: SettingsExport) {
        switch kind {
        case .activity, .activityOriginal: activityMessage = message
        case .pondBackup, .pondOriginal: backupMessage = message
        }
    }

    private func settingRow(_ icon: String, _ title: String, _ detail: String, isOn: Binding<Bool>) -> some View {
        HStack {
            label(icon, title, detail)
            Spacer(minLength: 6)
            CaiyuSwitch(model: model, label: title, isOn: isOn)
        }
    }

    private func label(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundColor(model.mint)
                .frame(width: 25, height: 25)
                .background(model.mint.opacity(0.11), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 14, weight: .medium))
                Text(detail).font(.system(size: 12)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(model.muted).padding(.leading, 2)
            VStack(alignment: .leading, spacing: 6) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .caiyuCard(model, radius: 14, padding: 9, shadow: false)
        }
    }

}

struct SettingsQuickFind: View {
    @ObservedObject var model: Monitor
    let query: String
    @ObservedObject private var fan: FanControl

    init(model: Monitor, query: String) {
        self.model = model
        self.query = query
        _fan = ObservedObject(wrappedValue: model.fan)
    }

    private var entries: [(title: String, detail: String, keywords: String, binding: Binding<Bool>?)] {
        [
            ("菜单栏实时网速", "两行 / 合并 CPU 槽位", "menubar network 网速 菜单栏", $model.menuBarNetwork),
            ("菜单栏拥挤预警", "图标过多时提示", "menubar crowding 拥挤 菜单栏", $model.menuBarCrowdingWarn),
            ("菜单栏图标整理", "三分区 / 预设 / 单项热键", "menubar organizer 菜单栏 整理", Binding(get: { model.menuBarOrganizerEnabled }, set: { model.setMenuBarOrganizer($0) })),
            ("省电模式", "后台 6 秒采样", "efficiency power 省电 采样 能效", $model.efficiencyMode),
            ("自适应采样", "电池供电时 4 秒采样", "adaptive sampling 采样 电池", $model.adaptiveSampling),
            ("状态胶囊", "顶部浮动资源条", "glance capsule 胶囊 状态", $model.glanceBarEnabled),
            ("剪贴板加密落盘", "AES-GCM + 钥匙串密钥", "clipboard encrypt 加密 剪贴板 隐私", $model.clipboardPersist),
            ("剪贴板隐私暂停", "暂停记录新复制内容", "clipboard pause 剪贴板 暂停 隐私", $model.clipboardPaused),
            ("电池养护计划", "80% 上限 / 定时 / 温度提醒", "battery care 电池 养护 上限 温度", Binding(get: { model.batteryPlan.enabled }, set: { var p = model.batteryPlan; p.enabled = $0; model.batteryPlan = p })),
            ("风扇温控曲线", "四段温度曲线 / 交直流预设", "fan curve 风扇 曲线 温控", Binding(get: { fan.curve.enabled }, set: { fan.setCurveEnabled($0) })),
            ("CPU 提醒阈值", "阈值、静音与记录在「本页 → 统一提醒中心」", "alert cpu 提醒 阈值 通知", Binding(get: { model.alertRules.cpuEnabled }, set: { var r = model.alertRules; r.cpuEnabled = $0; model.alertRules = r })),
            ("设置备份与诊断", "导出 / 导入 / 诊断包在「本页 → 备份、历史、诊断与更新」", "backup diagnostic 备份 诊断 导出", nil),
        ]
    }

    private var filtered: [(title: String, detail: String, keywords: String, binding: Binding<Bool>?)] {
        let tokens = query.lowercased().split(whereSeparator: { $0 == " " }).map(String.init)
        return entries.filter { entry in
            let haystack = (entry.title + " " + entry.detail + " " + entry.keywords).lowercased()
            return tokens.allSatisfy { haystack.contains($0) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("设置搜索 · \(filtered.count) 项").font(.system(size: 10, weight: .semibold)).foregroundColor(model.muted)
                Spacer(minLength: 0)
                Text("与下方开关同步").font(.system(size: 9.5)).foregroundColor(model.muted)
            }
            if filtered.isEmpty {
                Text("没有找到匹配的快捷开关；可输入「提醒」「风扇」「剪贴板」「电池」。")
                    .font(.system(size: 10.5)).foregroundColor(model.muted).padding(.vertical, 4)
            } else {
                ForEach(Array(filtered.enumerated()), id: \.offset) { _, entry in
                    HStack(spacing: 7) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(entry.title).font(.system(size: 11.5, weight: .medium))
                            Text(entry.detail).font(.system(size: 9.5)).foregroundColor(model.muted).lineLimit(1)
                        }
                        Spacer(minLength: 3)
                        if let binding = entry.binding {
                            CaiyuSwitch(model: model, label: entry.title, isOn: binding)
                        } else {
                            Text("见下方").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(model.muted.opacity(0.10), in: Capsule())
                        }
                    }
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(model.surface.opacity(0.66), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
        }
        .padding(8)
        .background(model.mint.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(model.mint.opacity(0.18), lineWidth: 1))
    }
}

struct PondArchiveDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .data] }
    let data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
