import SwiftUI

/// 工作台预览先于菜单栏服务启动。只注入示例，不读取真实偏好或创建采集监听。
enum PondWorkstationPreview {
    static let bundleID = "io.github.cykx-ok.caiyu-mac.pond-preview"

    static var requested: Bool {
        let arguments = CommandLine.arguments
        return Bundle.main.bundleIdentifier == bundleID || arguments.contains("--pond-preview") || arguments.contains("--pond-ui-check")
    }

    static var referenceDate: Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 14, minute: 30)) ?? .now
    }

    @MainActor static func open(model: Monitor) -> NSWindow {
        precondition(model.pond.isPreview && !model.pond.enabled)
        let date = referenceDate
        let sample = PondLog.workspaceSample(now: date)
        model.pond.preview(sample)
        model.popoverVisible = true
        model.page = 5
        let audit = CommandLine.arguments.contains("--pond-ui-check") ? PondPreviewAuditProbe() : nil
        if audit != nil { model.pondTab = 1 }
        NSApp.setActivationPolicy(.regular)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 438, height: 670),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "菜鱼 · 键盘工作台预览"
        window.titlebarAppearsTransparent = false
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 300, height: 405)
        window.contentViewController = NSHostingController(rootView: PondPreviewDashboard(model: model, date: date, sample: sample, audit: audit))
        if audit != nil { window.setContentSize(NSSize(width: 300, height: 665)) }
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if let audit {
            Task { @MainActor in
                do {
                    try await audit.run(in: window, model: model)
                    exit(0)
                } catch {
                    FileHandle.standardError.write(Data("Pond keyboard audit: \(error.localizedDescription)\n".utf8))
                    exit(1)
                }
            }
        }
        return window
    }
}

private struct PondPreviewDashboard: View {
    @ObservedObject var model: Monitor
    let date: Date
    let sample: PondLog
    let audit: PondPreviewAuditProbe?
    @State private var empty = false
    @State private var staticMotion = false
    @State private var showCard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            header
            if showCard {
                PondWidget(model: model, pond: model.pond, fixedDate: date, width: nil)
                    .frame(maxWidth: 356).frame(maxWidth: .infinity, alignment: .center)
            }
            PondView(model: model, pond: model.pond, tab: $model.pondTab, fixedDate: date, onHeatmapInteraction: audit?.observe)
        }
        .padding(13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { CanvasBackdrop(model: model) }
        .foregroundColor(model.ink)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .environment(\.pondStaticPreview, staticMotion || audit != nil)
        .onAppear {
            model.revealTodayHeatmap = { [weak model] in model?.navigateToPond(todayHeatmap: true) }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("独立预览", systemImage: "testtube.2").font(.caption.weight(.semibold)).foregroundColor(model.mint)
                Spacer(minLength: 4)
                Button { model.light.toggle() } label: {
                    Label(model.light ? "日间" : "深海", systemImage: model.light ? "sun.max" : "moon.stars")
                }.buttonStyle(PondActionStyle(model: model)).keyboardShortcut("d", modifiers: .command)
                Menu {
                    Toggle("显示空记录", isOn: $empty)
                    Toggle("预览减少动态", isOn: $staticMotion)
                    Toggle("在工作台上方预览桌面卡", isOn: $showCard)
                } label: { Label("试用选项", systemImage: "slider.horizontal.3") }
                .menuStyle(.borderlessButton).fixedSize()
            }
            Text("合成样本 · 不读取你的鱼塘或剪贴板，不请求权限。")
                .font(.caption2).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: empty) { model.pond.preview($0 ? PondLog() : sample) }
    }
}

/// State comes from the installed SwiftUI focus/selection handlers, never from replaying the layout's pure navigation.
private final class PondPreviewAuditProbe {
    private(set) var focused = false
    private(set) var code: Int?

    func observe(_ focused: Bool, _ code: Int?) {
        self.focused = focused
        self.code = code
    }

    @MainActor func run(in window: NSWindow, model: Monitor) async throws {
        let tabCount = try await PondUIAudit.tabInto(in: window) { self.focused }
        guard tabCount > 0, code == 0 else { throw PondUIAudit.Failure(message: "Tab did not select A (0) on entry.") }
        print("PASS: Tab reached A (0) after \(tabCount) stops in the complete 300pt preview")
        let readCode: @MainActor () -> String? = { self.focused ? self.code.map(String.init) : nil }
        let readFocus: @MainActor () -> String? = { self.focused ? "grid" : "outside" }
        let readTheme: @MainActor () -> String? = { model.light ? "day" : "deep sea" }
        let steps: [PondUIAudit.Step] = [
            .init(key: .right, from: "0", to: "1", watch: readCode),
            .init(key: .up, from: "1", to: "13", watch: readCode),
            .init(key: .down, from: "13", to: "1", watch: readCode),
            .init(key: .left, from: "1", to: "0", watch: readCode),
            .init(key: .theme, from: "deep sea", to: "day", watch: readTheme),
            .init(key: .tab, from: "grid", to: "outside", watch: readFocus),
            .init(key: .backTab, from: "outside", to: "grid", watch: readFocus),
            .init(key: .tab, from: "grid", to: "outside", watch: readFocus),
            .init(key: .enterGrid, from: "outside", to: "grid", watch: readFocus),
        ]
        let evidence = try await PondUIAudit.run(in: window, steps: steps)
        evidence.forEach { print("PASS: \($0)") }
        guard model.pond.isPreview && !model.pond.enabled else { throw PondUIAudit.Failure(message: "Preview isolation was lost.") }
    }
}
