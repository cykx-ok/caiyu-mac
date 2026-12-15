import SwiftUI
import UniformTypeIdentifiers

/// 设置页：通用开关、桌面组件和鱼塘备份都收在这里，避免占用首页标签。
struct SettingsView: View {
    @ObservedObject var model: Monitor
    @State private var backupMessage = ""
    @State private var importing = false

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.4.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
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
                section("桌面小组件") {
                    settingRow("waveform.path.ecg", "系统资源卡片", "CPU、内存、磁盘、网络与电量", isOn: $model.card)
                    settingRow("chart.bar.xaxis", "今日鱼塘", "等级进度、今日敲击与 24 小时节奏", isOn: $model.pondWidget)
                    settingRow("fish", "桌面鱼缸", "让小鱼在桌面上慢慢游", isOn: $model.aquarium)
                    settingRow("clock", "桌面时钟", "大号时间、日期问候与今日进度", isOn: $model.clockWidget)
                }
                section("鱼塘数据") {
                    Text("备份只含键位计数、累计经验和解锁记录，不含输入内容。恢复时与现有记录合并，只增不减。")
                        .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("导出备份") { exportBackup() }
                        Button("恢复备份") { importing = true }
                        Spacer()
                    }.controlSize(.small)
                    if !backupMessage.isEmpty {
                        Text(backupMessage).font(.caption).foregroundColor(model.mint).fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 6) {
                    Text("菜鱼小助手 v\(version)").font(.caption2).foregroundColor(model.muted)
                    Spacer()
                    Button("GitHub ↗") { NSWorkspace.shared.open(URL(string: "https://github.com/cykx-ok/caiyu-mac")!) }
                        .buttonStyle(.link).font(.caption2)
                }.padding(.horizontal, 2)
            }
        }
        .scrollIndicators(.visible)
        .onAppear { model.refreshLaunchAtLogin() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    try model.pond.restoreBackup(from: url)
                    backupMessage = "已合并备份：\(url.lastPathComponent)"
                } catch {
                    backupMessage = "恢复失败：\(error.localizedDescription)"
                }
            case .failure(let error):
                backupMessage = "恢复失败：\(error.localizedDescription)"
            }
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
                Text(title).font(.system(size: 12.5, weight: .medium))
                Text(detail).font(.system(size: 10)).foregroundColor(model.muted)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 10, weight: .semibold)).foregroundColor(model.muted).padding(.leading, 2)
            VStack(alignment: .leading, spacing: 6) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .caiyuCard(model, radius: 14, padding: 9, shadow: false)
        }
    }

    private func exportBackup() {
        do {
            let url = try model.pond.exportBackup()
            backupMessage = "已导出到桌面：\(url.lastPathComponent)"
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            backupMessage = "导出失败：\(error.localizedDescription)"
        }
    }
}
