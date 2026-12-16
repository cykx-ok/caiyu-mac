import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PondReportView: View {
    @ObservedObject var model: Monitor
    let log: PondLog
    let now: Date
    let sample: Bool

    @State private var feedback: PondReportFeedback?

    var body: some View {
        let snapshot = PondWeekSnapshot(log: log, now: now)
        let colors = PondReportColors(light: model.light)
        VStack(alignment: .leading, spacing: 10) {
            PondReportHeading(snapshot: snapshot, colors: colors, sample: sample)
            HStack(spacing: 8) {
                Button {
                    save()
                } label: {
                    Label("保存 PNG…", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(PondActionStyle(model: model))
                .accessibilityIdentifier("pond.report.save")
                PondReportShareButton(light: model.light, action: share)
                    .fixedSize()
                Spacer(minLength: 0)
            }
            if let feedback {
                Text(feedback.text).font(.caption.weight(.medium))
                    .foregroundColor(feedback.isError ? colors.warm : colors.mint)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pond.report.feedback")
            }
            Text("图片只有汇总。菜鱼不会上传；选择系统分享项后才会将图片交给该服务。")
                .font(.caption).foregroundColor(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
            PondReportDetails(snapshot: snapshot, colors: colors)
        }
        .foregroundColor(colors.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: sample) { _ in feedback = nil }
    }

    @MainActor private func save() {
        feedback = nil
        // 先冻结点击时的范围，避免保存面板停留到跨日后再取数。
        let poster = ReportExport.makePoster(light: model.light, log: log, now: now, sample: sample)
        let panel = NSSavePanel()
        panel.title = "保存菜鱼周报"
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = poster.suggestedFilename
        // 菜单栏窗口是 transient popover，保存面板不依附在它的短生命周期上。
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ReportExport.write(poster, to: url)
            feedback = .success("已保存：\(url.lastPathComponent)")
        } catch {
            feedback = .failure("保存失败：\(error.localizedDescription)")
        }
    }

    @MainActor private func share(from button: NSButton) {
        feedback = nil
        let poster = ReportExport.makePoster(light: model.light, log: log, now: now, sample: sample)
        let status = $feedback
        do {
            try PondReportShare.show(poster, from: button) { status.wrappedValue = $0 }
        } catch {
            feedback = .failure("无法准备分享：\(error.localizedDescription)")
        }
    }
}

/// 海报与页面使用相同的统计组件；海报不依赖工作台或监视器实例。
struct ReportPoster: View {
    let light: Bool
    let snapshot: PondWeekSnapshot
    let sample: Bool

    // 旧诊断调用只传各自计算的汇总，不能保证取数时点相同。兼容入口从样本 log
    // 统一生成快照；有明确时间的调用应使用 init(light:snapshot:sample:)。
    init(light: Bool, log: PondLog, week _: PondLog.Day, today _: PondLog.Day) {
        self.init(light: light, snapshot: PondWeekSnapshot(log: log, now: Date()), sample: true)
    }

    init(light: Bool, snapshot: PondWeekSnapshot, sample: Bool) {
        self.light = light
        self.snapshot = snapshot
        self.sample = sample
    }

    var body: some View {
        let colors = PondReportColors(light: light)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                PondReportHeading(snapshot: snapshot, colors: colors, sample: false, titleSize: 26)
                Spacer(minLength: 8)
                Art.fish.resizable().scaledToFit().frame(width: 48).accessibilityHidden(true)
            }
            if sample {
                Text("示例数据 · 非真实记录")
                    .font(.system(size: 14, weight: .bold)).foregroundColor(colors.warm)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    .background(colors.warm.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityIdentifier("pond.report.sample-watermark")
            }
            PondReportDetails(snapshot: snapshot, colors: colors)
            Text("菜鱼 Mac 小助手 · 本机汇总 · 快照 \(timestamp(format: "yyyy-MM-dd HH:mm"))")
                .font(.caption).foregroundColor(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundColor(colors.ink)
        .background(colors.background)
        .environment(\.colorScheme, light ? .light : .dark)
    }

    var suggestedFilename: String {
        "\(sample ? "菜鱼示例周报" : "菜鱼周报")-\(timestamp(format: "yyyy-MM-dd-HHmm")).png"
    }

    private func timestamp(format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = snapshot.calendar
        formatter.timeZone = snapshot.calendar.timeZone
        formatter.dateFormat = format
        return formatter.string(from: snapshot.revisionDate)
    }
}

private struct PondReportColors {
    let light: Bool
    var background: Color { Color(hex: light ? 0xF7F9FC : 0x121A32) }
    var surface: Color { Color(hex: light ? 0xFFFEFA : 0x1A2340) }
    var ink: Color { Color(hex: light ? 0x192849 : 0xF6F7FF) }
    var muted: Color { Color(hex: light ? 0x536887 : 0xB1BDDC) }
    var mint: Color { Color(hex: light ? 0x096F80 : 0x83EDDA) }
    var warm: Color { Color(hex: light ? 0x804323 : 0xFFBF8E) }
    var apricot: Color { Color(hex: light ? 0xED905E : 0xFFBF8E) }
    var line: Color { muted.opacity(light ? 0.14 : 0.18) }
}

private struct PondReportHeading: View {
    let snapshot: PondWeekSnapshot
    let colors: PondReportColors
    let sample: Bool
    var titleSize: CGFloat = 18

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("菜鱼周报").font(.system(size: titleSize, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text("\(snapshot.dateRange) · 本机近 7 天")
                .font(.caption).foregroundColor(colors.muted).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("pond.report.range")
            if sample {
                Text("示例数据 · 非真实记录").font(.caption.weight(.semibold)).foregroundColor(colors.warm)
            }
        }
    }
}

private struct PondReportDetails: View {
    let snapshot: PondWeekSnapshot
    let colors: PondReportColors

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            section("每日敲击记录") {
                HStack(alignment: .top, spacing: 8) {
                    metric("近 7 天", count: snapshot.week.total)
                    metric("今天（截至快照）", count: snapshot.today.total)
                }
                chart
                if let mean = snapshot.meanOnRecordedDays {
                    note("有记录 \(snapshot.recordedDays)/7 天 · 有记录日均约 \(mean.formatted()) 次")
                }
                note("— 表示无记录，不代表没有敲击；今天不是全天统计。")
            }
            section("与昨天同一时段比较") {
                if let comparison = snapshot.comparison {
                    note("\(comparison.timeLabel) 内，两天均有记录的 \(comparison.pairedHours) 个已结束小时。")
                    row(dated("今天", entry: snapshot.entries.last), "\(comparison.today.formatted()) 次")
                    row(dated("昨天", entry: snapshot.entries.dropLast().last), "\(comparison.yesterday.formatted()) 次")
                    let difference = comparison.difference == 0 ? "0 次（持平）" : comparison.differenceLabel
                    Text("记录差值：\(difference)").font(.callout.weight(.semibold)).foregroundColor(colors.mint)
                } else {
                    Text("暂无可比记录").font(.callout.weight(.semibold))
                    note("需要两天都有记录的同一已结束小时；非 24 小时的日期不比较。")
            }
                note("只比较已记录的次数，无法知道两天是否都持续记录。")
            }
            section("键区与按键类别") {
                let habits = snapshot.habits
                if habits.total > 0 {
                    let other = max(0, habits.total - habits.left - habits.right)
                    row("左键区", percent(habits.percent(habits.left)))
                    row("右键区", percent(habits.percent(habits.right)))
                    row("共用或未归类", percent(habits.percent(other)))
                    note("以近 7 天所有已记录敲击为分母；键区不代表实际使用的手。")
                    Divider().overlay(colors.line)
                    row("删除键占比", percent(habits.deleteRate))
                    note("包括退格和向前删除，不是输入错误率。")
                    Divider().overlay(colors.line)
                    ForEach(habits.parts.filter { $0.count > 0 }) { part in
                        row(part.name, "\(part.count.formatted()) 次 · \(percent(part.share * 100))")
                    }
                } else {
                    note("近 7 天没有键位记录，不能计算键区比例和删除键占比。")
                }
            }
            section("自然使用") {
                row("有记录的自然日", "\(snapshot.recordedDays) / 7 天")
                note("休息日不影响等级；阶段和里程碑只按累计记录解锁。")
            }
        }
    }

    private var chart: some View {
        let maximum = CGFloat(max(1, snapshot.busiest?.count ?? 0))
        return HStack(spacing: 3) {
            ForEach(snapshot.entries) { entry in
                let date = snapshot.calendar.dateComponents([.month, .day], from: entry.date)
                let isToday = entry.id == snapshot.entries.last?.id
                let description = "\(snapshot.dateLabel(entry.date))，\(entry.count.map { "\($0.formatted()) 次" } ?? "无记录")"
                VStack(spacing: 3) {
                    Text(entry.count.map { $0.formatted() } ?? "—")
                        .font(.system(size: 10, weight: .medium)).foregroundColor(colors.ink)
                    ZStack(alignment: .bottom) {
                        let shape = RoundedRectangle(cornerRadius: 3)
                        if let count = entry.count {
                            shape.fill(colors.line)
                            shape.fill(isToday ? colors.apricot : colors.mint)
                                .frame(height: max(1, 46 * CGFloat(count) / maximum))
                        } else {
                            shape.strokeBorder(colors.muted, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                                .frame(height: 6)
                        }
                    }
                    .frame(width: 14, height: 46, alignment: .bottom)
                    Text("\(date.month ?? 0)/\(date.day ?? 0)")
                        .font(.system(size: 10, weight: isToday ? .semibold : .regular))
                        .foregroundColor(isToday ? colors.warm : colors.muted)
                }
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                .frame(minWidth: 0, maxWidth: .infinity)
                .help(description)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(description)
            }
        }
    }

    private func dated(_ label: String, entry: PondWeekSnapshot.Entry?) -> String {
        entry.map { "\(label) · \(snapshot.dateLabel($0.date))" } ?? label
    }

    private func percent(_ value: Double) -> String {
        if value > 0 && value < 0.1 { return "<0.1%" }
        return (value / 100).formatted(.percent.precision(.fractionLength(0...1)))
    }

    private func metric(_ label: String, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            note(label)
            Text(count > 0 ? "\(count.formatted()) 次" : "无记录")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(value).multilineTextAlignment(.trailing).monospacedDigit()
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundColor(colors.muted).fixedSize(horizontal: false, vertical: true)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold)).accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.surface, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(colors.line))
    }
}

enum ReportExport {
    static let width: CGFloat = 560

    /// 可注入时钟测试跨日：普通导出在点击时取新时间，示例不调用时钟。
    static func makePoster(light: Bool, log: PondLog, now: Date, sample: Bool,
                           clock: () -> Date = { Date() }) -> ReportPoster {
        let snapshot = PondWeekSnapshot(log: log, now: sample ? now : clock())
        return ReportPoster(light: light, snapshot: snapshot, sample: sample)
    }

    @MainActor static func pngData(_ view: some View, scale: CGFloat = 2) throws -> Data {
        guard scale.isFinite, scale > 0, scale <= 4 else { throw ExportError.invalidScale }
        // 宽度固定，按内容求高度，避免无记录/键类较多时裁掉正文或水印。
        let renderer = ImageRenderer(content: view.frame(width: width).fixedSize(horizontal: false, vertical: true))
        renderer.scale = scale
        guard let image = renderer.cgImage else { throw ExportError.renderFailed }
        guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw ExportError.encodingFailed
        }
        return data
    }

    // 兼容 Swift 5.9 中由 AppKit 主线程入口调用的旧 Diagnostics.run()。
    @preconcurrency @MainActor
    static func write(_ view: some View, to url: URL, scale: CGFloat = 2) throws {
        try pngData(view, scale: scale).write(to: url, options: .atomic)
    }

    /// 主动执行的内存验收：检查日间、深海和空记录 PNG 的解码与倍率，不写文件。
    @MainActor static func checkSampleExport() throws {
        // 固定在本地中午，让示例同时覆盖比较和缺档。
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_797_332_400))
        let now = calendar.date(byAdding: .hour, value: 12, to: day) ?? day
        let sample = PondLog.workspaceSample(now: now)
        let cases: [(light: Bool, scale: CGFloat, log: PondLog)] = [
            (true, 1, sample), (false, 2, sample), (false, 1, PondLog()),
        ]
        for (light, scale, log) in cases {
            let poster = makePoster(light: light, log: log, now: now, sample: true)
            let png = try pngData(poster, scale: scale)
            guard png.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]),
                  let bitmap = NSBitmapImageRep(data: png),
                  bitmap.pixelsWide == Int(width * scale), bitmap.pixelsHigh > 0 else {
                throw ExportError.encodingFailed
            }
        }
    }

    @MainActor fileprivate static func makeShareFile(_ poster: ReportPoster) throws -> URL {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent("caiyu-pond-share-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false,
                                    attributes: [.posixPermissions: 0o700])
        let file = directory.appendingPathComponent(poster.suggestedFilename, isDirectory: false)
        do {
            try write(poster, to: file)
            return file
        } catch {
            try? manager.removeItem(at: directory)
            throw error
        }
    }

    fileprivate enum ExportError: LocalizedError {
        case invalidScale, renderFailed, encodingFailed, shareAnchorUnavailable

        var errorDescription: String? {
            switch self {
            case .invalidScale: return "图片倍率必须大于 0 且不超过 4。"
            case .renderFailed: return "无法渲染周报图片。"
            case .encodingFailed: return "无法编码或读取周报 PNG。"
            case .shareAnchorUnavailable: return "请先打开周报窗口。"
            }
        }
    }
}

private struct PondReportFeedback {
    let text: String
    let isError: Bool

    static func success(_ text: String) -> Self { Self(text: text, isError: false) }
    static func failure(_ text: String) -> Self { Self(text: text, isError: true) }
}

/// 用原生按钮锚定系统分享菜单，鼠标在 mouseDown 触发；仍保留原生键盘和辅助功能操作。
private struct PondReportShareButton: NSViewRepresentable {
    let light: Bool
    let action: @MainActor (NSButton) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: "分享…", target: context.coordinator, action: #selector(Coordinator.press(_:)))
        button.bezelStyle = .rounded
        button.image = NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: nil)
        button.imagePosition = .imageLeading
        _ = button.sendAction(on: [.leftMouseDown])
        button.setAccessibilityIdentifier("pond.report.share")
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        button.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
    }

    final class Coordinator: NSObject {
        var action: @MainActor (NSButton) -> Void
        init(action: @escaping @MainActor (NSButton) -> Void) { self.action = action }

        @MainActor @objc func press(_ button: NSButton) { action(button) }
    }
}

private final class PondReportShare: NSObject, NSSharingServicePickerDelegate, NSSharingServiceDelegate {
    // Picker 和服务的委托是弱引用。切页、刷新 Timeline 或关闭工作台都不能释放正在分享的文件。
    private static var active: [ObjectIdentifier: PondReportShare] = [:]
    private let file: URL
    private let picker: NSSharingServicePicker
    private weak var sourceWindow: NSWindow?
    private let feedback: (PondReportFeedback) -> Void
    private var selectedService: NSSharingService?

    private init(file: URL, sourceWindow: NSWindow, feedback: @escaping (PondReportFeedback) -> Void) {
        self.file = file
        self.sourceWindow = sourceWindow
        self.feedback = feedback
        picker = NSSharingServicePicker(items: [file])
        super.init()
        picker.delegate = self
    }

    @MainActor static func show(_ poster: ReportPoster, from button: NSButton,
                                feedback: @escaping (PondReportFeedback) -> Void) throws {
        guard let window = button.window, window.isVisible else { throw ReportExport.ExportError.shareAnchorUnavailable }
        let share = PondReportShare(file: try ReportExport.makeShareFile(poster), sourceWindow: window, feedback: feedback)
        active[ObjectIdentifier(share)] = share
        if NSApp.currentEvent?.type == .leftMouseDown {
            share.picker.show(relativeTo: button.bounds, of: button, preferredEdge: button.isFlipped ? .maxY : .minY)
        } else {
            // show(relativeTo:...) 要求 mouseDown；键盘或辅助功能由系统标准菜单项接手。
            let menu = NSMenu()
            let item = share.picker.standardShareMenuItem
            menu.addItem(item)
            let below = NSPoint(x: button.bounds.minX, y: button.isFlipped ? button.bounds.maxY : button.bounds.minY)
            if !menu.popUp(positioning: item, at: below, in: button) { share.finish(nil) }
        }
    }

    func sharingServicePicker(_ picker: NSSharingServicePicker,
                              delegateFor service: NSSharingService) -> NSSharingServiceDelegate? {
        selectedService = service
        return self
    }

    func sharingServicePicker(_ picker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if let service {
            selectedService = service
        } else if selectedService == nil {
            finish(nil)
        }
    }

    func sharingService(_ service: NSSharingService, didShareItems items: [Any]) {
        finish(.success("已交给系统分享服务。"))
    }

    func sharingService(_ service: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        let cancelled = (error as? CocoaError)?.code == .userCancelled
        finish(cancelled ? nil : .failure("分享失败：\(error.localizedDescription)"))
    }

    func sharingService(_ service: NSSharingService, didCompleteForItems items: [Any], error: Error?) {
        if let error { sharingService(service, didFailToShareItems: items, error: error) }
        else { sharingService(service, didShareItems: items) }
    }

    private func finish(_ result: PondReportFeedback?) {
        guard Self.active.removeValue(forKey: ObjectIdentifier(self)) != nil else { return }
        // 仅在取消选择或服务给出终态后删除；无回调时不猜安全时限，由系统回收临时目录。
        var status = result
        do {
            try FileManager.default.removeItem(at: file.deletingLastPathComponent())
        } catch {
            let note = "清理分享临时文件失败：\(error.localizedDescription)"
            status = .failure(result.map { "\($0.text) \(note)" } ?? note)
        }
        if let status {
            feedback(status)
            // 可能已被系统分享面板关闭的菜单栏工作台无法显示内联错误。
            if status.isError && sourceWindow?.isVisible != true {
                let alert = NSAlert()
                alert.messageText = "无法完成周报分享"
                alert.informativeText = status.text
                alert.alertStyle = .warning
                alert.runModal()
            }
        }
    }
}
