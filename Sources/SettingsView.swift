import SwiftUI
import UniformTypeIdentifiers

/// 设置页：通用开关、桌面组件和鱼塘备份都收在这里，避免占用首页标签。
struct SettingsView: View {
    @ObservedObject var model: Monitor
    @State private var backupMessage = ""
    @State private var importing = false

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                section("通用") {
                    Toggle(isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) })) {
                        label("power", "开机自动启动", "登录后在菜单栏待命，不打开窗口")
                    }
                }
                section("桌面") {
                    Toggle(isOn: $model.card) { label("rectangle.on.rectangle", "显示桌面卡片", "CPU、内存和磁盘用量") }
                    Toggle(isOn: $model.aquarium) { label("fish", "桌面鱼缸", "让小鱼在桌面上慢慢游") }
                    Toggle(isOn: $model.floating) { label("pin", "置于其他窗口上方", "卡片和鱼缸都会浮在最前") }
                        .disabled(!model.card && !model.aquarium)
                }
                section("鱼塘数据") {
                    Text("备份只含键位计数、累计经验和解锁记录，不含输入内容。恢复时与现有记录合并，只增不减。")
                        .font(.caption).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button("导出备份") { exportBackup() }
                        Button("恢复备份") { importing = true }
                        Spacer()
                    }
                    if !backupMessage.isEmpty {
                        Text(backupMessage).font(.caption).foregroundColor(model.mint).fixedSize(horizontal: false, vertical: true)
                    }
                    if !model.settingsMessage.isEmpty {
                        Text(model.settingsMessage).font(.caption).foregroundColor(Color(hex: model.light ? 0xC9605F : 0xF0A0A0))
                            .fixedSize(horizontal: false, vertical: true)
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
        .toggleStyle(.switch).tint(model.mint)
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

    private func label(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundColor(model.mint).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.caption2).foregroundColor(model.muted)
            }
        }
    }

    private func row<Content: View>(_ icon: String, _ title: String, _ detail: String, @ViewBuilder trailing: () -> Content) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundColor(model.mint).frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.caption2).foregroundColor(model.muted)
            }
            Spacer(minLength: 6)
            trailing()
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.caption).fontWeight(.semibold).foregroundColor(model.muted).padding(.leading, 2)
            VStack(alignment: .leading, spacing: 9) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(model.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(model.muted.opacity(0.12)))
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
