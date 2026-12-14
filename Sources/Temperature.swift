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
        if label.contains("keyboard") && !label.contains("backlight") && (label.contains("temp") || label == "keyboard") { return "键盘" }
        if label.hasPrefix("pacc mtr temp") || label.hasPrefix("eacc mtr temp") { return "CPU" }
        if label.hasPrefix("gpu mtr temp") { return "GPU" }
        if label == "gas gauge battery" { return "电池" }
        if label.hasPrefix("nand ") && label.contains("temp") { return "闪存" }
        return nil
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

    func formatted(_ key: String) -> String {
        session.readings[key].map { String(format: "%.1f °C", $0) } ?? "不可用"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("键盘温度", systemImage: "keyboard").font(.headline)
                    Spacer()
                    Text(formatted("键盘")).font(.title3.bold()).foregroundColor(model.mint).monospacedDigit()
                }
                Text(session.readings["键盘"] == nil ? "未读取到独立键盘测温点。下方是机内温度，不代表键帽表面温度。" : "键盘传感器读数，不代表每个键帽的表面温度。")
                    .foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            }.padding(16).background(model.surface, in: RoundedRectangle(cornerRadius: 16))
            HStack {
                Text("机内温度").font(.headline)
                Spacer()
                Text("每 2 秒更新 · 同组取最高值").font(.caption).foregroundColor(model.muted)
            }
            ForEach(["CPU", "GPU", "电池", "闪存"], id: \.self) { key in
                HStack {
                    Text(key)
                    Spacer()
                    Text(formatted(key)).monospacedDigit().fontWeight(.semibold)
                }.accessibilityElement(children: .combine)
            }
        }
        .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
            session.refresh()
        }
    }
}
