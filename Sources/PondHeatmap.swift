import AppKit
import SwiftUI

struct PondHeatmap: View {
    @ObservedObject var model: Monitor
    let log: PondLog
    let scope: PondLog.Range
    var now: Date = Date()
    /// 只观察真实键区焦点与选择；不主动抢焦点，也不因数据刷新而回调。
    var onInteraction: ((Bool, Int?) -> Void)? = nil

    @State private var interaction = Interaction()
    @State private var showAllRanks = false
    @State private var locationRequest: LocationRequest?
    @FocusState private var gridHasFocus: Bool
    @FocusState private var focusedRank: Int?
    @FocusState private var rankingToggleFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.pondStaticPreview) private var staticPreview

    private struct Interaction: Equatable {
        var focused = false
        var selected: Int?
    }

    private struct LocationRequest: Equatable {
        let code: Int
        let isOnLayout: Bool
        private let id = UUID()
    }

    private var windows: Bool { model.keyboardLayout == 1 }
    private var reduced: Bool { systemReduced || staticPreview }

    var body: some View {
        let snapshot = PondHeatmapSnapshot(counts: log.data(for: scope, now: now).counts, windows: windows)
        return VStack(alignment: .leading, spacing: 9) {
            header(snapshot)
            coverage(snapshot)
            keyboard(snapshot)
            detail(snapshot)
                .background {
                    ScrollAnchor(request: locationRequest?.isOnLayout == false ? locationRequest : nil)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            heatLegend(snapshot)
            ranking(snapshot)
            Text(mappingNote).font(.caption).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundColor(model.ink)
        .onChange(of: interaction) { onInteraction?($0.focused, $0.selected) }
        .transaction {
            if reduced { $0.animation = nil; $0.disablesAnimations = true }
        }
    }

    private func header(_ snapshot: PondHeatmapSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("键盘布局").font(.headline).lineLimit(1).minimumScaleFactor(0.76)
                Spacer(minLength: 3)
                layoutPicker
                focusButton
            }
            Text("\(scope.title) · \(snapshot.total.formatted()) 次按键")
                .font(.caption).monospacedDigit().foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
            if scope == .lifetime && log.lifetime != snapshot.total {
                Text(snapshot.total == 0 ? "旧存档只有累计成长总数，没有键位明细。" :
                        "此处只用现有键位明细，不等同于累计成长总数。")
                    .font(.caption2).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var focusButton: some View {
        Button { gridHasFocus = true } label: { Label("选键", systemImage: "viewfinder") }
            .buttonStyle(PondActionStyle(model: model))
            .keyboardShortcut("h", modifiers: [.command, .shift])
            .help("把键盘焦点移到键区（⌘⇧H）")
            .accessibilityLabel("进入热力图键区")
            .accessibilityIdentifier("pond.heatmap.enter-grid")
            .fixedSize()
    }

    private var layoutPicker: some View {
        CaiyuSegmented(model: model, options: [("Mac", 0), ("Windows", 1)], selection: $model.keyboardLayout, compact: true)
            .frame(width: 114)
            .accessibilityLabel("键盘布局")
    }

    private func coverage(_ snapshot: PondHeatmapSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("当前布局覆盖 \(snapshot.covered) / \(snapshot.layoutKeyCount) 键")
                .fontWeight(.semibold)
            Text("布局外：\(snapshot.outsideKeyCount) 个键位 · \(snapshot.outsidePresses.formatted()) 次")
                .foregroundColor(model.muted)
        }
        .font(.caption).monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pond.heatmap.coverage")
    }

    private func keyboard(_ snapshot: PondHeatmapSnapshot) -> some View {
        let layout = snapshot.layout
        return VStack(alignment: .leading, spacing: 3) {
            ScrollViewReader { proxy in
                GeometryReader { geometry in
                    let viewport = geometry.size.width
                    let width = layout.contentWidth(for: viewport)
                    ScrollView(.horizontal) {
                        KeyCanvas(diagram: layout, width: width) {
                            ForEach(layout.positions) { key in
                                let frame = layout.frame(for: key, width: width)
                                keycap(key, snapshot: snapshot)
                                    .frame(width: frame.width, height: frame.height)
                                    .layoutValue(key: KeyPosition.self, value: key)
                                    .id(key.code)
                            }
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(.bottom, width > viewport ? 8 : 0)
                    }
                    .scrollIndicators(width > viewport ? .visible : .hidden, axes: .horizontal)
                }
                .frame(height: layout.height + 16)
                .background {
                    ScrollAnchor(request: locationRequest?.isOnLayout == true ? locationRequest : nil)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                .focusable()
                .focused($gridHasFocus)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("键盘热力图键区")
                .accessibilityValue(Text(gridValue(snapshot)))
                .accessibilityHint("方向键移动并选择；Tab 或 Shift Tab 离开键区。")
                .accessibilityIdentifier("pond.heatmap.grid")
                .onMoveCommand { command in
                    if gridHasFocus { move(command, in: snapshot, proxy: proxy) }
                }
                .onChange(of: gridHasFocus) { focused in
                    var next = interaction
                    next.focused = focused
                    if focused {
                        if next.selected.flatMap({ layout.position(for: $0) }) == nil {
                            next.selected = KeyboardLayout.defaultCode
                        }
                        if let code = next.selected { reveal(code, in: layout, with: proxy) }
                    }
                    interaction = next
                }
                .onChange(of: locationRequest) { request in
                    if let request, request.isOnLayout { reveal(request.code, in: layout, with: proxy) }
                }
            }
            GeometryReader { geometry in
                let scrolls = layout.contentWidth(for: geometry.size.width) > geometry.size.width
                Text(scrolls ? "↔ 横向滚动 · ⌘⇧H 进入 · 方向键选键" : "⌘⇧H 进入 · 方向键选键 · Tab 离开")
                    .font(.system(size: 11)).foregroundColor(scrolls ? model.mint : model.muted)
                    .lineLimit(1).minimumScaleFactor(0.9)
            }.frame(height: 16)
        }
    }

    private struct KeyPosition: LayoutValueKey { static let defaultValue: KeyboardLayout.Position? = nil }

    /// 外层纵向 ScrollView 由工作台持有；滚动请求通过实际在该视口内的 AppKit 锚点定位。
    private struct ScrollAnchor: NSViewRepresentable {
        let request: LocationRequest?

        final class AnchorView: NSView {
            var lastRequest: LocationRequest?

            func reveal() {
                guard let scroll = enclosingScrollView else { return }
                let clip = scroll.contentView
                let rect = clip.convert(bounds, from: self)
                let y = clip.isFlipped ? rect.minY - 4 : rect.maxY - clip.bounds.height + 4
                let target = clip.bounds.offsetBy(dx: 0, dy: y - clip.bounds.minY)
                clip.scroll(to: clip.constrainBoundsRect(target).origin)
                scroll.reflectScrolledClipView(clip)
            }
        }

        func makeNSView(context: Context) -> AnchorView { AnchorView() }

        func updateNSView(_ view: AnchorView, context: Context) {
            guard request != view.lastRequest else { return }
            view.lastRequest = request
            guard let request else { return }
            DispatchQueue.main.async { [weak view] in
                guard let view, view.lastRequest == request, view.window != nil else { return }
                view.reveal()
            }
        }

        static func dismantleNSView(_ view: AnchorView, coordinator: ()) { view.lastRequest = nil }
    }

    /// 不用 position 修饰键帽，以便 ScrollViewReader 拿到各键真实的滚动目标矩形。
    private struct KeyCanvas: Layout {
        let diagram: KeyboardLayout.Diagram
        let width: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            CGSize(width: width, height: diagram.height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for subview in subviews {
                guard let key = subview[KeyPosition.self] else { continue }
                let frame = diagram.frame(for: key, width: width)
                subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                              anchor: .topLeading, proposal: ProposedViewSize(frame.size))
            }
        }
    }

    private func keycap(_ key: KeyboardLayout.Position, snapshot: PondHeatmapSnapshot) -> some View {
        let code = key.code
        let selected = interaction.selected == code
        let focused = gridHasFocus && selected
        let level = snapshot.heatLevel(for: code) ?? 0
        let count = snapshot.count(for: code)
        let shape = RoundedRectangle(cornerRadius: key.band == .full ? 5 : 3, style: .continuous)
        let title = name(code)
        let peak = level == 5
        let spoken = keyValue(code, snapshot: snapshot)
        return VStack(spacing: 0) {
            if key.band == .full {
                Text(verbatim: key.label).font(.system(size: 9.5, weight: peak ? .bold : .medium))
                    .lineLimit(1).minimumScaleFactor(0.75)
                HStack(spacing: 1) {
                    if peak { Image(systemName: "star.fill").font(.system(size: 5)) }
                    Text(verbatim: shortCount(count)).font(.system(size: 7.5)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            } else {
                HStack(spacing: 1) {
                    Text(verbatim: key.label).font(.system(size: 9, weight: peak ? .bold : .medium))
                    Text(verbatim: peak ? "★" : shortCount(count)).font(.system(size: 6.5)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(fill(level)))
        .overlay {
            shape.strokeBorder(focused ? model.ink : selected ? model.mint : model.ink.opacity(0.28),
                               style: StrokeStyle(lineWidth: focused ? 2 : selected ? 1.5 : 0.75,
                                                  dash: selected && !focused ? [2, 1] : []))
        }
        .contentShape(Rectangle())
        .onTapGesture {
            select(code)
            gridHasFocus = true
        }
        .help("\(title) · \(spoken)")
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(spoken))
        .accessibilityAction { select(code) }
        .accessibilityIdentifier("pond.heatmap.key.\(code)")
    }

    private func reveal(_ code: Int, in layout: KeyboardLayout.Diagram, with proxy: ScrollViewProxy) {
        if layout.position(for: code) != nil { proxy.scrollTo(code, anchor: .center) }
    }

    private func move(_ command: MoveCommandDirection, in snapshot: PondHeatmapSnapshot, proxy: ScrollViewProxy) {
        let direction: KeyboardLayout.Direction
        switch command {
        case .left: direction = .left
        case .right: direction = .right
        case .up: direction = .up
        case .down: direction = .down
        @unknown default: return
        }
        let layout = snapshot.layout
        let next: Int
        if let code = interaction.selected, layout.position(for: code) != nil {
            guard let neighbor = layout.neighbor(from: code, toward: direction) else { return }
            next = neighbor
        } else {
            // 切换布局不覆盖已选详情；若原键无键帽，下一个方向命令才回到 A。
            next = KeyboardLayout.defaultCode
        }
        select(next)
        reveal(next, in: layout, with: proxy)
        if NSWorkspace.shared.isVoiceOverEnabled, let app = NSApp {
            NSAccessibility.post(element: app, notification: .announcementRequested, userInfo: [
                .announcement: "\(name(next))，\(keyValue(next, snapshot: snapshot))",
                .priority: NSAccessibilityPriorityLevel.medium.rawValue,
            ])
        }
    }

    private func select(_ code: Int) {
        if interaction.selected != code { interaction.selected = code }
    }

    private func heatLegend(_ snapshot: PondHeatmapSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if snapshot.total == 0 {
                Text("此范围暂无按键记录。仍可选择键位查看类别。").foregroundColor(model.muted)
            } else {
                let ties = snapshot.peakCodes.count
                Text(ties > 1 ? "全范围峰值 \(snapshot.peak.formatted()) 次 · \(ties) 键并列"
                     : "全范围峰值 \(snapshot.peak.formatted()) 次 · \(snapshot.peakCodes.first.map(name) ?? "")")
                    .fontWeight(.semibold).accessibilityIdentifier("pond.heatmap.peak")
                if snapshot.layoutPeak == 0 {
                    Text("此范围的记录均在布局外。").foregroundColor(model.muted)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) { heatScale; scaleCaption(snapshot).fixedSize() }
                VStack(alignment: .leading, spacing: 3) { heatScale; scaleCaption(snapshot) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(snapshot.layoutPeak == 0 ? "布局内无峰值。"
                : "星号标记布局内峰值，\(snapshot.layoutPeak) 次，共 \(snapshot.layoutPeakCodes.count) 键。")
        }
        .font(.caption2).monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
    }

    private var heatScale: some View {
        HStack(spacing: 4) {
            Text("0 次")
            ForEach(0..<6) { level in
                RoundedRectangle(cornerRadius: 2).fill(fill(level)).frame(width: 9, height: 7)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(model.ink.opacity(0.3)))
            }
            Text("相对次数 ↑")
        }
        .foregroundColor(model.muted)
    }

    private func scaleCaption(_ snapshot: PondHeatmapSnapshot) -> some View {
        let peak = snapshot.layoutPeak
        return Text(peak == 0 ? "布局内无峰值" : "★ 布局内峰值 \(peak.formatted()) 次 · \(snapshot.layoutPeakCodes.count) 键")
            .foregroundColor(model.muted)
    }

    private func detail(_ snapshot: PondHeatmapSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("键位详情").font(.caption).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            if let code = interaction.selected {
                let outside = snapshot.layout.position(for: code) == nil
                Text("\(name(code)) · 键码 \(code)").font(.subheadline.weight(.semibold))
                Text("\(snapshot.count(for: code).formatted()) 次 · \(shareText(code, snapshot: snapshot))")
                    .font(.caption).monospacedDigit()
                Text("类别：\(Pond.keyCategory(code)) · 区域：\(zone(code)) · \(status(code, snapshot: snapshot))")
                    .font(.caption2).foregroundColor(model.muted)
                if outside {
                    Text("布局外：没有可定位的键帽，次数不分摊给其他键位。")
                        .font(.caption2).foregroundColor(model.muted)
                }
            } else {
                Text("点选键帽或排行，查看准确次数、占比和类别。")
                    .font(.caption).foregroundColor(model.muted)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 10, padding: 8, shadow: false)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("pond.heatmap.detail")
    }

    private func ranking(_ snapshot: PondHeatmapSnapshot) -> some View {
        let preview = snapshot.leadingRanks(5)
        let entries = showAllRanks ? snapshot.ranking[...] : preview
        return VStack(alignment: .leading, spacing: 3) {
            Text("键位排行 · 含布局外").font(.caption).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            if snapshot.ranking.isEmpty {
                Text("暂无排行").font(.caption2).foregroundColor(model.muted)
            } else {
                LazyVStack(spacing: 2) {
                    ForEach(entries) { entry in
                        rankRow(entry, snapshot: snapshot)
                    }
                }
                if snapshot.ranking.count > preview.count {
                    Button(showAllRanks ? "收起排行" : "查看全部 \(snapshot.ranking.count) 个键位") {
                        showAllRanks.toggle()
                    }
                    .font(.caption).buttonStyle(.link)
                    .focused($rankingToggleFocused)
                    .overlay(RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(rankingToggleFocused ? model.ink : .clear, lineWidth: 1.5))
                    .accessibilityIdentifier("pond.heatmap.ranking.expand")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 10, padding: 8, shadow: false)
    }

    private func rankRow(_ entry: PondHeatmapSnapshot.RankedKey, snapshot: PondHeatmapSnapshot) -> some View {
        let code = entry.code
        let selected = interaction.selected == code
        let location = entry.isOnLayout ? "定位" : "布局外"
        let marker = selected ? "已选中 · \(location)" : location
        let title = "\(entry.rank). \(name(code))"
        let count = "\(entry.count.formatted()) 次"
        return Button {
            select(code)
            locationRequest = LocationRequest(code: code, isOnLayout: entry.isOnLayout)
        } label: {
            HStack(spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Text(title).fontWeight(.medium).fixedSize()
                        Spacer(minLength: 0)
                        Text(count).monospacedDigit().fixedSize()
                        Text(marker).font(.caption2).foregroundColor(model.muted).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).fontWeight(.medium)
                        Text("\(count) · \(marker)").monospacedDigit()
                    }
                }
                if entry.rank == 1 {
                    Image(systemName: "star.fill").font(.system(size: 8))
                        .foregroundColor(model.pondWarmInk).accessibilityHidden(true)
                }
            }
            .font(.caption).foregroundColor(model.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 5).padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focusedRank, equals: code)
        .background(selected ? model.mint.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5)
            .strokeBorder(focusedRank == code ? model.ink : .clear, lineWidth: 1.5))
        .accessibilityLabel(Text("第 \(entry.rank) 名，\(name(code))"))
        .accessibilityValue(Text(keyValue(code, snapshot: snapshot)))
        .accessibilityHint(entry.isOnLayout ? "定位到键盘上的键帽。" : "查看详情；当前布局没有对应键帽。")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("pond.heatmap.rank.\(code)")
    }

    private var mappingNote: String {
        let labels = windows ? "左 / 右 Win" : "左 / 右 ⌘"
        return "ANSI 紧凑示意 · \(labels) 按 macOS 键码 55 / 54 分开显示；未上报或重映射的实体键无法反推。"
    }

    private func name(_ code: Int) -> String {
        switch code {
        case 123: return "左方向键"
        case 124: return "右方向键"
        case 125: return "下方向键"
        case 126: return "上方向键"
        default: return Pond.name(code, windows: windows)
        }
    }

    private func zone(_ code: Int) -> String {
        switch Pond.keyZone(code) {
        case .left: return "左区"
        case .right: return "右区"
        case .both: return "共用 / 未分区"
        }
    }

    private func status(_ code: Int, snapshot: PondHeatmapSnapshot) -> String {
        switch snapshot.activity(for: code) {
        case .zero: return "未记录"
        case .peak(let tied): return tied ? "全范围并列峰值" : "全范围峰值"
        case .active:
            if snapshot.heatLevel(for: code) == 5 {
                return snapshot.layoutPeakCodes.count > 1 ? "布局内并列峰值" : "布局内峰值"
            }
            return "已记录"
        }
    }

    private func shareText(_ code: Int, snapshot: PondHeatmapSnapshot) -> String {
        guard let share = snapshot.share(for: code) else { return "无记录，无法计算占比" }
        let count = snapshot.count(for: code)
        let percent: String
        if count > 0 && share < Decimal(sign: .plus, exponent: -4, significand: 1) {
            percent = "<0.01%"
        } else if count < snapshot.total && share > Decimal(sign: .plus, exponent: -4, significand: 9999) {
            percent = ">99.99%"
        } else {
            percent = share.formatted(.percent.precision(.fractionLength(0...2)))
        }
        return "占 \(percent)（\(count.formatted()) / \(snapshot.total.formatted())）"
    }

    private func keyValue(_ code: Int, snapshot: PondHeatmapSnapshot) -> String {
        let location = snapshot.layout.position(for: code) == nil ? "，布局外" : ""
        return "\(snapshot.count(for: code).formatted()) 次，\(shareText(code, snapshot: snapshot))，"
            + "\(Pond.keyCategory(code))，\(zone(code))，\(status(code, snapshot: snapshot))\(location)"
    }

    private func gridValue(_ snapshot: PondHeatmapSnapshot) -> String {
        guard let code = interaction.selected else { return "未选键；进入时从 A 开始。" }
        return "已选 \(name(code))，键码 \(code)，\(keyValue(code, snapshot: snapshot))"
    }

    private func shortCount(_ count: Int) -> String {
        if count >= 10_000 { return "\(count / 10_000)万" }
        if count >= 1_000 { return "\(count / 1_000)k" }
        return String(count)
    }

    private func fill(_ level: Int) -> Color { Color(hex: (model.light ? Self.dayFills : Self.nightFills)[level]) }
    private static let dayFills = [0xEFF3F7, 0xE1F4F1, 0xBDEBE2, 0x86D8C9, 0x76CDBE, 0xF7CEB1]
    private static let nightFills = [0x26324D, 0x24443F, 0x285950, 0x306B60, 0x367867, 0x75462F]
}
