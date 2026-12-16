import SwiftUI
import IOKit

final class TemperatureReader {
    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias Match = @convention(c) (CFTypeRef, CFDictionary) -> Void
    private typealias Services = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias Property = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias Event = @convention(c) (CFTypeRef, Int32, Int64, Int32) -> Unmanaged<CFTypeRef>?
    private typealias Value = @convention(c) (CFTypeRef, Int32) -> Double

    private static func symbol<Function>(_ name: String, as type: Function.Type) -> Function? {
        guard let pointer = dlsym(UnsafeMutableRawPointer(bitPattern: -2), name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }

    private let services = symbol("IOHIDEventSystemClientCopyServices", as: Services.self)
    private let property = symbol("IOHIDServiceClientCopyProperty", as: Property.self)
    private let event = symbol("IOHIDServiceClientCopyEvent", as: Event.self)
    private let value = symbol("IOHIDEventGetFloatValue", as: Value.self)
    private let client: CFTypeRef?

    init() {
        let create = Self.symbol("IOHIDEventSystemClientCreate", as: Create.self)
        let match = Self.symbol("IOHIDEventSystemClientSetMatching", as: Match.self)
        client = create?(kCFAllocatorDefault)?.takeRetainedValue()
        if let client, let match {
            match(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        }
    }

    static func group(_ name: String) -> String? {
        let label = name.lowercased()
        // Apple Silicon exposes CPU/SoC die readings as PMU tdie<N> / PMU2 tdie<N>.
        // Do not include tdev (board) or tcal (calibration reference, not a temperature).
        if label.hasPrefix("pacc mtr temp") || label.hasPrefix("eacc mtr temp")
            || label.hasPrefix("soc mtr temp") || label.hasPrefix("pmu tdie") || label.hasPrefix("pmu2 tdie") { return "CPU" }
        if label.hasPrefix("gpu mtr temp") { return "GPU" }
        if label == "gas gauge battery" { return "电池" }
        if label.hasPrefix("nand ") && label.contains("temp") { return "闪存" }
        if label.contains("keyboard") && !label.contains("backlight") && (label.contains("temp") || label == "keyboard") { return "键盘" }
        return nil
    }

    static let order = ["CPU", "GPU", "电池", "闪存"]

    /// Only groups with a current numeric reading keep a card. Missing sensors are
    /// removed from the page rather than shown as a dash or filled with a nearby value.
    static func visibleKeys(in readings: [String: Double]) -> [String] {
        order.filter { key in
            guard let value = readings[key] else { return false }
            return value.isFinite && value > 0 && value < 130
        }
    }

    func sample() -> [String: Double] {
        guard let client, let property, let event, let value,
              let sensors = services?(client)?.takeRetainedValue() as? [AnyObject] else { return [:] }
        var result: [String: Double] = [:]
        for sensor in sensors {
            guard let name = property(sensor, "Product" as CFString)?.takeRetainedValue() as? String,
                  let group = Self.group(name), let reading = event(sensor, 15, 0, 0)?.takeRetainedValue() else { continue }
            let degrees = value(reading, 15 << 16)
            guard degrees.isFinite, degrees > 0, degrees < 130 else { continue }
            result[group] = max(result[group] ?? 0, degrees)
        }
        return result
    }
}

final class TemperatureSession: ObservableObject {
    private let reader = TemperatureReader()
    @Published private(set) var readings: [String: Double] = [:]

    init() { refresh() }
    func refresh() { readings = reader.sample() }
}

struct TemperatureView: View {
    @ObservedObject var model: Monitor
    @StateObject private var session = TemperatureSession()
    private var keys: [String] { TemperatureReader.visibleKeys(in: session.readings) }
    private var keyboardReading: Double? {
        guard let value = session.readings["键盘"], value.isFinite, value > 0, value < 130 else { return nil }
        return value
    }

    func formatted(_ key: String) -> String {
        session.readings[key].map { String(format: "%.1f °C", $0) } ?? "—"
    }

    private func icon(for key: String) -> String {
        switch key {
        case "CPU": return "cpu"
        case "GPU": return "square.stack.3d.up.fill"
        case "电池": return "battery.75"
        default: return "internaldrive"
        }
    }

    private func color(for key: String) -> Color {
        switch key {
        case "CPU": return model.mint
        case "GPU": return model.sky
        case "电池": return model.apricot
        default: return model.coral
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let keyboardReading {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(model.mint.opacity(0.12)).frame(width: 42, height: 42)
                        Image(systemName: "keyboard").font(.system(size: 17, weight: .semibold)).foregroundColor(model.mint)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("键盘温度").font(.system(size: 13, weight: .semibold, design: .rounded))
                        Text("独立传感器读数 · 不代表键帽表面").font(.system(size: 10)).foregroundColor(model.muted)
                    }
                    Spacer(minLength: 4)
                    Text(String(format: "%.1f °C", keyboardReading))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(model.mint).monospacedDigit()
                }
                .caiyuCard(model, radius: 18, padding: 12)
            }

            if keys.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("此 Mac 暂未提供可读的温度测点", systemImage: "thermometer").font(.system(size: 13, weight: .semibold))
                    Text("读不到的传感器不会显示占位卡。请稍后重试，或查看风扇与系统状态。")
                        .font(.system(size: 11)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .caiyuCard(model, radius: 14, padding: 11, shadow: false)
            } else {
                HStack {
                    Text("机内温度").font(.system(size: 13, weight: .semibold, design: .rounded))
                    Spacer(minLength: 4)
                    Text("每 2 秒更新 · 同组取最高值").font(.system(size: 10)).foregroundColor(model.muted)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(keys, id: \.self) { key in
                        let reading = session.readings[key]
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 5) {
                                Image(systemName: icon(for: key)).font(.system(size: 11, weight: .semibold)).foregroundColor(color(for: key))
                                Text(key).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
                                Spacer()
                            }
                            Text(formatted(key)).font(.system(size: 19, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(model.muted.opacity(0.14))
                                    Capsule().fill(color(for: key)).frame(width: proxy.size.width * min(1, max(0, (reading ?? 20) / 100)))
                                }
                            }.frame(height: 4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            Text("只显示本次实测可读的项目，读不到的传感器已隐藏。机内温度不代表键帽或皮肤温度。")
                .font(.system(size: 10.5)).foregroundColor(model.muted).padding(.horizontal, 2)
                .fixedSize(horizontal: false, vertical: true)
            thermalTip
            Spacer(minLength: 0)
        }
        .onAppear { session.refresh() }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            if model.popoverVisible || CommandLine.arguments.contains("--check") { session.refresh() }
        }
    }

    private var thermalTip: some View {
        let peak = keys.compactMap { session.readings[$0] }.max()
        let tip: (icon: String, title: String, detail: String, color: Color)
        if let peak, peak >= 85 {
            tip = ("exclamationmark.triangle.fill", "机内温度偏高", "建议检查风扇状态或暂时降低高负载任务。", model.coral)
        } else if let peak, peak >= 70 {
            tip = ("thermometer.medium", "温度适中", "散热压力正常，继续留意持续高负载。", model.apricot)
        } else if peak == nil {
            tip = ("thermometer", "等待传感器", "部分机型没有公开温度传感器，属正常现象。", model.muted)
        } else {
            tip = ("leaf.fill", "温度舒适", "当前机内温度平稳，状态良好。", model.mint)
        }
        return HStack(spacing: 9) {
            Image(systemName: tip.icon).font(.system(size: 12, weight: .semibold)).foregroundColor(tip.color)
                .frame(width: 28, height: 28)
                .background(tip.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(tip.title).font(.system(size: 11, weight: .semibold))
                Text(tip.detail).font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(model.surface.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(model.hairline, lineWidth: 1))
    }
}
