import SwiftUI

struct WidgetCenterView: View {
    enum CenterTab: String, CaseIterable {
        case mine = "我的组件"
        case explore = "探索模板"
    }

    @ObservedObject var model: Monitor
    @State private var tab: CenterTab = .mine
    @State private var selected: WidgetKind?
    @State private var query = ""
    @State private var templateMessage = ""
    @FocusState private var searchFocused: Bool

    private let coreKinds: [WidgetKind] = [.resources, .network, .battery, .screen, .clock]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let selected {
                configuration(selected)
            } else {
                main
            }
        }
        .onChange(of: tab) { _ in selected = nil; query = ""; templateMessage = "" }
    }

    // MARK: Main list / templates

    private var main: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                CaiyuSegmented(model: model, options: CenterTab.allCases.map { ($0.rawValue, $0) },
                               selection: $tab, compact: true, labelSize: 12)
                    .frame(maxWidth: 210)
                Spacer(minLength: 2)
                Text(tab == .mine ? "\(model.widgets.enabled.count) / \(WidgetKind.allCases.count) 已开" : "\(WidgetTemplateCatalog.all.count) 个模板")
                    .font(.system(size: 10.5, weight: .medium)).foregroundColor(model.muted).monospacedDigit()
                Button { searchFocused = true } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 11, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .foregroundColor(model.muted)
                        .background(model.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(model.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .keyboardShortcut("f", modifiers: .command)
                .help("搜索组件或模板（⌘F）")
                .accessibilityLabel("搜索组件或模板")
            }
            searchField
            if tab == .mine {
                sceneStrip
                statusPill
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if tab == .mine { mineList } else { templateList }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 1).padding(.bottom, 4)
            }
            .scrollIndicators(.visible)
        }
    }

    private var sceneStrip: some View {
        HStack(spacing: 5) {
            ForEach(WidgetScenePreset.allCases, id: \.rawValue) { scene in
                let active = model.widgetScene == scene
                Button { model.applyWidgetScene(scene) } label: {
                    HStack(spacing: 4) {
                        Image(systemName: scene.icon).font(.system(size: 9.5, weight: .semibold))
                        Text(scene.title).font(.system(size: 10.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 5)
                    .foregroundColor(active ? model.mint : model.ink.opacity(0.8))
                    .background(active ? model.mint.opacity(0.14) : model.muted.opacity(0.075), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(active ? model.mint.opacity(0.28) : model.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain).help(scene.detail).accessibilityLabel("应用\(scene.title)组件场景")
            }
        }
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            StatusChip(text: "状态胶囊", icon: "capsule", color: model.mint)
            StatusChip(text: "CPU \(model.usage.cpu.map { "\($0)%" } ?? "—")", icon: "cpu", color: model.apricot)
            StatusChip(text: "电量 \(model.power.charge)", icon: "battery.75", color: model.mint)
            Spacer(minLength: 0)
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundColor(model.muted)
            TextField(tab == .mine ? "搜索组件" : "搜索模板或组件名", text: $query)
                .textFieldStyle(.plain).font(.system(size: 12)).focused($searchFocused)
                .accessibilityLabel(tab == .mine ? "搜索组件" : "搜索模板")
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundColor(model.muted).accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 9).padding(.vertical, 6)
        .background(model.muted.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(searchFocused ? model.mint.opacity(0.45) : model.hairline, lineWidth: 1))
    }

    private var filteredKinds: [WidgetKind] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return WidgetKind.allCases }
        return WidgetKind.allCases.filter { $0.title.localizedCaseInsensitiveContains(term) || $0.detail.localizedCaseInsensitiveContains(term) }
    }

    @ViewBuilder private var mineList: some View {
        let kinds = filteredKinds
        if kinds.isEmpty {
            Text("没有匹配的组件，试试“网络”“时钟”等关键词。").font(.system(size: 12)).foregroundColor(model.muted)
                .frame(maxWidth: .infinity, alignment: .leading).caiyuCard(model, radius: 12, padding: 11, shadow: false)
        } else {
            ForEach(kinds, id: \.self) { kind in
                componentRow(kind)
            }
        }
        footerCard
    }

    private func componentRow(_ kind: WidgetKind) -> some View {
        let on = model.isWidgetOn(kind)
        let tint = tint(for: kind)
        return HStack(spacing: 8) {
            Button { selected = kind } label: {
                HStack(spacing: 8) {
                    Image(systemName: kind.icon).font(.system(size: 13, weight: .semibold)).foregroundColor(tint)
                        .frame(width: 28, height: 28)
                        .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(kind.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                        Text(kind.detail).font(.system(size: 10)).foregroundColor(model.muted).lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundColor(model.muted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("配置\(kind.title)组件")
            .help("打开\(kind.title)的原生预览与二级配置")
            CaiyuSwitch(model: model, label: kind.title, isOn: model.binding(for: kind))
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .background(model.surface.opacity(on ? 0.9 : 0.55), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(on ? tint.opacity(0.22) : model.hairline, lineWidth: 1))
    }

    private var footerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: "pin").font(.system(size: 11, weight: .semibold)).foregroundColor(model.muted).frame(width: 26, height: 26)
                    .background(model.muted.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("置于其他窗口上方").font(.system(size: 12, weight: .medium))
                    Text("所有桌面组件都会浮在最前").font(.system(size: 10)).foregroundColor(model.muted)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "置于其他窗口上方", isOn: $model.floating)
            }
            .opacity(model.widgets.enabled.isEmpty ? 0.5 : 1)
            .disabled(model.widgets.enabled.isEmpty)
            HStack(spacing: 12) {
                Button {
                    let allOn = coreKinds.allSatisfy { model.isWidgetOn($0) }
                    var updated = model.widgets
                    if allOn {
                        updated.enabled = []
                    } else {
                        for kind in coreKinds { updated.enabled.insert(kind) }
                    }
                    model.widgets = updated
                } label: {
                    Label(coreKinds.allSatisfy { model.isWidgetOn($0) } ? "全部收起" : "全部开启", systemImage: coreKinds.allSatisfy { model.isWidgetOn($0) } ? "rectangle.compress.vertical" : "square.grid.2x2")
                        .font(.system(size: 10.5, weight: .medium)).foregroundColor(model.mint)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 2)
                Button {
                    model.resetWidgets?()
                } label: {
                    Label("重置位置", systemImage: "arrow.counterclockwise").font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(model.widgets.enabled.isEmpty ? model.muted : model.mint)
                }
                .buttonStyle(.plain)
                .disabled(model.widgets.enabled.isEmpty)
                .help("把桌面组件放回屏幕边缘的默认位置")
            }
            Text("桌面组件是应用管理的浮动小窗，不是系统小组件。拖到屏幕边缘会吸附，位置自动记住；收起不丢位置。键盘统计只在键盘记录页。")
                .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, radius: 13, padding: 9, shadow: false)
    }

    @ViewBuilder private var templateList: some View {
        let templates = WidgetTemplateCatalog.filtered(query)
        if !templateMessage.isEmpty {
            Text(templateMessage).font(.system(size: 11.5)).foregroundColor(model.mint)
                .fixedSize(horizontal: false, vertical: true)
        }
        if templates.isEmpty {
            Text("没有匹配的模板，试试“时钟”“电池”或“极简”。").font(.system(size: 12)).foregroundColor(model.muted)
                .frame(maxWidth: .infinity, alignment: .leading).caiyuCard(model, radius: 12, padding: 11, shadow: false)
        }
        ForEach(templates) { template in
            templateCard(template)
        }
        Text("模板只添加缺失的组件，不会关闭已有组件、改动配置或重置位置。")
            .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2)
    }

    private func templateCard(_ template: WidgetTemplate) -> some View {
        let missing = template.kinds.filter { !model.isWidgetOn($0) }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: template.icon).font(.system(size: 12, weight: .semibold)).foregroundColor(model.mint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(template.title).font(.system(size: 13, weight: .semibold))
                    Text(template.detail).font(.system(size: 10.5)).foregroundColor(model.muted).lineLimit(2)
                }
                Spacer(minLength: 4)
                Button {
                    model.applyTemplate(template)
                    templateMessage = missing.isEmpty ? "「\(template.title)」已包含，无需重复添加。" : "已添加「\(template.title)」的 \(missing.count) 个组件，原有组件与设置保持不变。"
                } label: {
                    Text(missing.isEmpty ? "已包含" : (missing.count == template.kinds.count ? "添加" : "补齐 \(missing.count)"))
                        .font(.system(size: 11, weight: .semibold))
                        .frame(minWidth: 46)
                }
                .buttonStyle(PondActionStyle(model: model, prominent: !missing.isEmpty))
                .disabled(missing.isEmpty)
                .help(missing.isEmpty ? "这个模板的组件已经全部开启" : "只添加缺失的组件，不关闭任何已有组件")
            }
            HStack(spacing: 8) {
                ForEach(Array(template.kinds.prefix(2)), id: \.self) { kind in
                    WidgetMiniPreview(model: model, kind: kind, width: 166)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 5) {
                ForEach(template.kinds, id: \.self) { kind in
                    Text(model.isWidgetOn(kind) ? "✓ \(kind.title)" : kind.title)
                        .font(.system(size: 9.5, weight: .medium))
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .foregroundColor(model.isWidgetOn(kind) ? model.mint : model.muted)
                        .background((model.isWidgetOn(kind) ? model.mint : model.muted).opacity(0.10), in: Capsule())
                }
            }
        }
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    // MARK: Second-level configuration

    private func configuration(_ kind: WidgetKind) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    Button { selected = nil } label: {
                        Label("我的组件", systemImage: "chevron.left").font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.plain).foregroundColor(model.mint)
                    .keyboardShortcut("[", modifiers: .command)
                    .accessibilityLabel("返回我的组件")
                    Spacer(minLength: 4)
                    Text("在桌面显示").font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
                    CaiyuSwitch(model: model, label: "在桌面显示\(kind.title)", isOn: model.binding(for: kind))
                }
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 7) {
                        Image(systemName: kind.icon).font(.system(size: 14, weight: .semibold)).foregroundColor(tint(for: kind))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(kind.title).font(.system(size: 16, weight: .bold, design: .rounded))
                            Text(kind.detail).font(.system(size: 11)).foregroundColor(model.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    geometryPreview(kind)
                }
                .caiyuCard(model, radius: 15, padding: 10, shadow: false)
                optionsCard(kind)
                if model.isWidgetOn(kind) {
                    HStack(spacing: 8) {
                        Button {
                            model.resetWidget?(kind)
                        } label: { Label("复位这张卡片", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity) }
                        .buttonStyle(PondActionStyle(model: model))
                        Button { selected = nil } label: { Label("完成", systemImage: "checkmark").frame(maxWidth: .infinity) }
                        .buttonStyle(PondActionStyle(model: model, prominent: true))
                    }
                } else {
                    Button { selected = nil } label: { Label("返回我的组件", systemImage: "chevron.left").frame(maxWidth: .infinity) }
                        .buttonStyle(PondActionStyle(model: model))
                }
                Text("预览与桌面小窗使用同一张原生卡片，修改立即同步。拖到屏幕边缘会吸附，收起不丢位置。")
                    .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2)
            }
            .padding(.horizontal, 1).padding(.bottom, 4)
        }
        .scrollIndicators(.visible)
    }

    private func geometryPreview(_ kind: WidgetKind) -> some View {
        let scale: CGFloat = 336 / 356
        return WidgetPreviewCard(model: model, kind: kind)
            .frame(width: 356, height: kind.size.height)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: 336, height: kind.size.height * scale, alignment: .topLeading)
            .clipped()
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityLabel("\(kind.title)组件原生预览")
    }

    @ViewBuilder private func optionsCard(_ kind: WidgetKind) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("卡片选项").font(.system(size: 12.5, weight: .semibold))
            switch kind {
            case .resources:
                optionRow("显示底部网络与电量", "关闭后只保留 CPU、内存和磁盘仪表", option(\.resourceFooter))
            case .network:
                optionRow("显示上传速率", "关闭后只显示下载速率与趋势", option(\.networkUpload))
            case .battery:
                optionRow("显示健康度与循环", "底部显示健康度、循环次数和当前容量", option(\.batteryDetails))
            case .screen:
                optionRow("显示今日活跃时长", "需开启「应用与屏幕统计」才有数据", option(\.screenActivity))
            case .clock:
                optionRow("显示时段问候", "例如“上午好，专注一会儿”", option(\.clockGreeting))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
    }

    private func option(_ keyPath: WritableKeyPath<WidgetSettings, Bool>) -> Binding<Bool> {
        Binding(get: { model.widgets[keyPath: keyPath] }, set: { model.widgets[keyPath: keyPath] = $0 })
    }

    private func optionRow(_ title: String, _ detail: String, _ binding: Binding<Bool>) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 12, weight: .medium))
                Text(detail).font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            CaiyuSwitch(model: model, label: title, isOn: binding)
        }
        .padding(.vertical, 2)
    }

    private func tint(for kind: WidgetKind) -> Color {
        switch kind {
        case .resources: return model.mint
        case .network: return model.mint
        case .battery: return model.apricot
        case .screen: return model.sky
        case .clock: return model.mint
        }
    }
}

/// A scaled, clipped rendering of the real native card. It is decorative only.
struct WidgetMiniPreview: View {
    @ObservedObject var model: Monitor
    let kind: WidgetKind
    var width: CGFloat = 166

    var body: some View {
        let scale = width / 356
        WidgetPreviewCard(model: model, kind: kind)
            .frame(width: 356, height: kind.size.height)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: width, height: kind.size.height * scale, alignment: .topLeading)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(model.hairline, lineWidth: 1))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
