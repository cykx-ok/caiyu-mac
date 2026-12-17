import AppKit
import SwiftUI

/// 0.11 实验功能：可选顶部「状态胶囊」浮动条，紧凑显示 CPU / 内存 / 网速 / 电量。
final class GlanceBarController {
    static let shared = GlanceBarController()
    private var panel: NSPanel?
    private var monitor: Monitor?
    var onClick: (() -> Void)?

    func sync(model: Monitor, enabled: Bool) {
        monitor = model
        if enabled {
            if panel == nil { makePanel(model: model) }
            panel?.orderFrontRegardless()
            reposition()
        } else {
            panel?.orderOut(nil)
        }
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }

    private func makePanel(model: Monitor) {
        let size = NSSize(width: 292, height: 34)
        let newPanel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                               styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        newPanel.level = .floating
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.hidesOnDeactivate = false
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        newPanel.isMovableByWindowBackground = true
        let view = GlanceBarView(model: model) { [weak self] in self?.onClick?() }
        newPanel.contentView = NSHostingView(rootView: view)
        panel = newPanel
        reposition()
    }

    private func reposition() {
        guard let panel, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.maxY - panel.frame.height - 6))
    }
}

struct GlanceBarView: View {
    @ObservedObject var model: Monitor
    let onClick: () -> Void

    private var down: String {
        let lines = model.networkTitleLines
        return lines.first ?? "↓0B"
    }

    private var up: String {
        let lines = model.networkTitleLines
        return lines.count > 1 ? lines[1] : "↑0B"
    }

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 8) {
                Image(nsImage: Self.fishIcon).resizable().interpolation(.high).frame(width: 17, height: 17)
                metric("CPU", model.usage.cpu.map { "\($0)%" } ?? "—", color: model.mint)
                metric("内存", model.usage.memory.map { "\($0)%" } ?? "—", color: model.apricot)
                metric(down, up, color: model.muted)
                metric("电量", model.power.charge, color: model.mint)
            }
            .padding(.horizontal, 12)
            .frame(width: 292, height: 34)
            .background(
                Capsule().fill(model.light ? Color(nsColor: NSColor(calibratedWhite: 0.97, alpha: 0.94)) : Color(nsColor: NSColor(calibratedRed: 0.055, green: 0.115, blue: 0.135, alpha: 0.92)))
            )
            .overlay(Capsule().stroke(model.mint.opacity(0.28), lineWidth: 1))
            .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 4)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("菜鱼 · 点击打开面板；可拖动到其他位置")
        .accessibilityLabel("状态胶囊：CPU \(model.usage.cpu.map { "\($0)%" } ?? "未知")，内存 \(model.usage.memory.map { "\($0)%" } ?? "未知")，电量 \(model.power.charge)")
    }

    private func metric(_ title: String, _ value: String, color: Color) -> some View {
        HStack(spacing: 3) {
            Text(title).font(.system(size: 9, weight: .semibold)).foregroundColor(color)
            Text(value).font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundColor(model.ink).monospacedDigit().lineLimit(1)
        }
    }

    private static let fishIcon: NSImage = {
        let image = (NSImage(named: "AppIcon") ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)).copy() as? NSImage ?? NSImage()
        image.size = NSSize(width: 18, height: 18)
        return image
    }()
}
