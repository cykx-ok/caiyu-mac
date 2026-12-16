import SwiftUI

struct WidgetGlass: View {
    @ObservedObject var model: Monitor
    let tint: Color

    var body: some View {
        ZStack {
            LinearGradient(colors: [model.surface.opacity(0.97), model.surface.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [tint.opacity(model.light ? 0.15 : 0.18), .clear], center: .topLeading, startRadius: 4, endRadius: 170)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct NetworkCard: View {
    @ObservedObject var model: Monitor

    private var history: [NetworkSample] { model.networkHistory }
    private var downValues: [Double] { history.map(\.down) }
    private var upValues: [Double] { history.map(\.up) }

    var body: some View {
        let online = model.networkConnection.available
        let showUpload = model.widgets.networkUpload
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "network").font(.system(size: 11, weight: .semibold)).foregroundColor(model.mint)
                Text("网络").font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer(minLength: 3)
                Circle().fill(online ? model.mint : model.coral).frame(width: 5, height: 5)
                Text(model.networkConnection.title).font(.system(size: 10, weight: .medium))
                    .foregroundColor(online ? model.muted : model.pondWarmInk).lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                rate(title: "↓ 下载", value: model.speedText(model.usage.networkDown), color: model.mint)
                if showUpload {
                    rate(title: "↑ 上传", value: model.speedText(model.usage.networkUp), color: model.sky)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    if history.count > 1 {
                        CaiyuSparkline(model: model, values: downValues, color: model.mint)
                            .frame(height: 22)
                    } else {
                        Text(model.networkConnection.available ? "采样中，每约 2 秒更新" : "网络路径不可用")
                            .font(.system(size: 10)).foregroundColor(model.muted)
                    }
                    if showUpload && history.count > 1 {
                        CaiyuSparkline(model: model, values: upValues, color: model.sky)
                            .frame(height: 16)
                    }
                }
                Spacer(minLength: 0)
                if history.count > 1, let latest = history.last {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("近 2 分钟").font(.system(size: 9)).foregroundColor(model.muted)
                        Text("↓ \(Usage.compactRate(downValues.max() ?? latest.down))")
                            .font(.system(size: 10, weight: .medium)).foregroundColor(model.mint).monospacedDigit()
                        if showUpload {
                            Text("↑ \(Usage.compactRate(upValues.max() ?? latest.up))")
                                .font(.system(size: 10, weight: .medium)).foregroundColor(model.sky).monospacedDigit()
                        }
                    }
                }
            }
        }
        .padding(15)
        .frame(width: 356, height: 148, alignment: .topLeading)
        .foregroundColor(model.ink)
        .background { WidgetGlass(model: model, tint: model.mint) }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.09 : 0.28), radius: 14, x: 0, y: 6)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("网络，\(model.networkConnection.title)，下载 \(model.speedText(model.usage.networkDown))，上传 \(model.speedText(model.usage.networkUp))")
    }

    private func rate(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
            Text(value).font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundColor(color).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

struct BatteryCard: View {
    @ObservedObject var model: Monitor

    private var chargeText: String {
        if let charge = model.battery.charge { return "\(charge)%" }
        return model.power.charge
    }

    private var stateText: String {
        if model.battery.watts != nil {
            if model.battery.charging == true { return "充电中" }
            if model.battery.external == true { return "已接电源" }
            return "使用电池"
        }
        return model.power.state
    }

    private var netLabel: String {
        guard let watts = model.battery.watts else { return "功率不可用" }
        if watts > 0 { return "充入电池" }
        if watts < 0 { return "电池放电" }
        return "净功率为 0"
    }

    var body: some View {
        let chargeNumber = Int(chargeText.replacingOccurrences(of: "%", with: "")) ?? 0
        let fraction = min(1, max(0, Double(chargeNumber) / 100))
        let capacityNote = model.battery.capacity.map { "\($0) mAh" } ?? "—"
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "battery.75").font(.system(size: 11, weight: .semibold)).foregroundColor(model.apricot)
                Text("电池").font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer(minLength: 3)
                Text(stateText).font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                Text(chargeText).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(model.mint).monospacedDigit()
            }
            CaiyuProgress(model: model, value: fraction, total: 1, color: model.mint, height: 5)
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("电池净功率").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(model.battery.powerText).font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(model.mint).monospacedDigit().lineLimit(1)
                    Text(netLabel).font(.system(size: 9.5)).foregroundColor(model.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text("适配器功率").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(model.battery.adapter.map { "\($0) W" } ?? "—").font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(model.apricot).monospacedDigit().lineLimit(1)
                    Text(model.battery.adapter == nil ? "未报告适配器" : "额定功率，非实时输入").font(.system(size: 9.5)).foregroundColor(model.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if model.widgets.batteryDetails {
                Text("健康 \(model.power.health) · 循环 \(model.power.cycles) · 容量 \(capacityNote)")
                    .font(.system(size: 10)).foregroundColor(model.muted).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(15)
        .frame(width: 356, height: 148, alignment: .topLeading)
        .foregroundColor(model.ink)
        .background { WidgetGlass(model: model, tint: model.apricot) }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.09 : 0.28), radius: 14, x: 0, y: 6)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("电池，电量 \(chargeText)，\(stateText)，电池净功率 \(model.battery.powerText)，适配器功率 \(model.battery.adapter.map { "\($0) 瓦" } ?? "未连接")")
    }
}

struct ScreenCard: View {
    @ObservedObject var model: Monitor

    private var activityText: String {
        guard model.widgets.screenActivity else { return "已隐藏今日活跃" }
        guard model.recordsActivity else { return "用机统计未开启" }
        let seconds = model.activity.dayFor(model.activityDate).activeSeconds
        return "今日活跃 \(ActivityFormatting.duration(seconds))"
    }

    var body: some View {
        let brightness = model.display.brightness
        let fraction = Double(brightness ?? 0) / 100
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "display").font(.system(size: 11, weight: .semibold)).foregroundColor(model.sky)
                Text("屏幕").font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer(minLength: 3)
                Text(model.display.builtIn ? "内置屏" : "当前屏幕").font(.system(size: 10)).foregroundColor(model.muted)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("亮度").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(brightness.map { "\($0)%" } ?? "不可用").font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(model.mint).monospacedDigit().lineLimit(1)
                }
                Spacer(minLength: 3)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("刷新率").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    Text(model.display.frequency).font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(model.sky).monospacedDigit().lineLimit(1)
                }
            }
            if brightness != nil {
                CaiyuProgress(model: model, value: max(0, fraction), total: 1, color: model.mint, height: 4)
            }
            Text(activityText).font(.system(size: 10.5, weight: .medium)).foregroundColor(model.muted)
                .lineLimit(1).minimumScaleFactor(0.85)
        }
        .padding(15)
        .frame(width: 356, height: 148, alignment: .topLeading)
        .foregroundColor(model.ink)
        .background { WidgetGlass(model: model, tint: model.sky) }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.09 : 0.28), radius: 14, x: 0, y: 6)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("屏幕，亮度 \(brightness.map { "\($0)%" } ?? "不可用")，刷新率 \(model.display.frequency)，\(activityText)")
    }
}

/// Renders the real native card for the Widget Center previews.
struct WidgetPreviewCard: View {
    @ObservedObject var model: Monitor
    let kind: WidgetKind

    var body: some View {
        switch kind {
        case .resources:
            ResourceCard(model: model)
        case .network:
            NetworkCard(model: model)
        case .battery:
            BatteryCard(model: model)
        case .screen:
            ScreenCard(model: model)
        case .clock:
            ClockWidget(model: model, fixedDate: model.pond.isPreview ? model.activityDate : nil)
        case .aquarium:
            AquariumView(model: model, pond: model.pond).frame(width: 356, height: 206)
        }
    }
}
