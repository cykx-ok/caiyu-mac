import AppKit
import CoreWLAN
import SwiftUI

struct WiFiReading: Equatable {
    var rssi: Int?
    var channel: Int?
    var band: String?
    var txRate: Double?

    /// Reads the current link only. No scan, SSID or BSSID is requested.
    static func read() -> WiFiReading {
        guard let interface = CWWiFiClient.shared().interface(), interface.powerOn() else { return WiFiReading() }
        let rawRSSI = interface.rssiValue()
        let channel = interface.wlanChannel()
        var band: String?
        if let channel {
            switch channel.channelBand {
            case .band2GHz: band = "2.4 GHz"
            case .band5GHz: band = "5 GHz"
            case .band6GHz: band = "6 GHz"
            default: band = nil
            }
        }
        let rate = interface.transmitRate()
        return WiFiReading(
            rssi: (-126...(-1)).contains(rawRSSI) ? rawRSSI : nil,
            channel: channel.map { (1...233).contains($0.channelNumber) ? $0.channelNumber : nil } ?? nil,
            band: band,
            txRate: rate.isFinite && rate > 0 && rate <= 100_000 ? rate : nil
        )
    }
}

struct WiFiCalibration: Codable, Equatable {
    var reference = -45
    var exponent = 2.7

    var isValid: Bool { (-90...(-20)).contains(reference) && exponent.isFinite && (1.2...6).contains(exponent) }
}

struct WiFiMeasurement: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var place: String
    var rssi: Int
    var channel: Int?
    var band: String?
    var txRate: Double?
}

struct WiFiPlaceSummary: Identifiable, Equatable {
    var id: String { place }
    var place: String
    var count: Int
    var average: Int
    var minimum: Int
    var maximum: Int
    var latest: Date
}

struct WiFiLabStore: Codable, Equatable {
    static let storage = "local.wifilab.v1"
    static let placeLimit = 24
    static let measurementLimit = 200
    static let placeLengthLimit = 24

    var places: [String] = []
    var measurements: [WiFiMeasurement] = []
    var calibration = WiFiCalibration()

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let places = try container.decode([String].self, forKey: .places)
        let measurements = try container.decode([WiFiMeasurement].self, forKey: .measurements)
        let calibration = try container.decode(WiFiCalibration.self, forKey: .calibration)
        guard places.count <= Self.placeLimit, measurements.count <= Self.measurementLimit, calibration.isValid,
              places.allSatisfy({ Self.validPlace($0, normalized: true) }),
              measurements.allSatisfy(Self.validMeasurement) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.places = places
        self.measurements = measurements
        self.calibration = calibration
    }

    private static func validPlace(_ value: String, normalized: Bool) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !value.contains("\n") && !trimmed.isEmpty && value.count <= placeLengthLimit
            && (!normalized || trimmed == value)
    }

    private static func validMeasurement(_ item: WiFiMeasurement) -> Bool {
        validPlace(item.place, normalized: true)
            && (-126...(-1)).contains(item.rssi)
            && item.date > .distantPast && item.date < .distantFuture
            && (item.channel == nil || (1...233).contains(item.channel!))
            && (item.band == nil || (item.band == "2.4 GHz" || item.band == "5 GHz" || item.band == "6 GHz"))
            && (item.txRate == nil || (item.txRate!.isFinite && item.txRate! > 0 && item.txRate! <= 100_000))
    }

    static func load(from defaults: UserDefaults?) -> (store: WiFiLabStore, issue: String?) {
        guard let defaults, let stored = defaults.object(forKey: storage) else { return (WiFiLabStore(), nil) }
        do {
            guard let data = stored as? Data else { throw CocoaError(.fileReadCorruptFile) }
            return (try JSONDecoder().decode(WiFiLabStore.self, from: data), nil)
        } catch {
            return (WiFiLabStore(), "Wi-Fi 测点存档无法读取，已暂停写入。清除后可重新记录。")
        }
    }

    static func save(_ store: WiFiLabStore, to defaults: UserDefaults?) {
        guard let defaults, let data = try? JSONEncoder().encode(store) else { return }
        defaults.set(data, forKey: storage)
    }

    static func clear(from defaults: UserDefaults?) {
        defaults?.removeObject(forKey: storage)
    }

    @discardableResult
    mutating func record(place: String, reading: WiFiReading, at date: Date, id: UUID = UUID()) -> Bool {
        let trimmed = place.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.validPlace(trimmed, normalized: true), let rssi = reading.rssi, (-126...(-1)).contains(rssi),
              date > .distantPast, date < .distantFuture else { return false }
        let canonical = places.first { $0.caseInsensitiveCompare(trimmed) == .orderedSame } ?? trimmed
        places.removeAll { $0.caseInsensitiveCompare(canonical) == .orderedSame }
        places.insert(canonical, at: 0)
        if places.count > Self.placeLimit { places.removeLast(places.count - Self.placeLimit) }
        let item = WiFiMeasurement(
            id: id, date: date, place: canonical, rssi: rssi,
            channel: reading.channel.flatMap { (1...233).contains($0) ? $0 : nil },
            band: reading.band.flatMap { ["2.4 GHz", "5 GHz", "6 GHz"].contains($0) ? $0 : nil },
            txRate: reading.txRate.flatMap { $0.isFinite && $0 > 0 && $0 <= 100_000 ? $0 : nil }
        )
        measurements.insert(item, at: 0)
        if measurements.count > Self.measurementLimit { measurements.removeLast(measurements.count - Self.measurementLimit) }
        return true
    }

    mutating func remove(id: UUID) {
        measurements.removeAll { $0.id == id }
        let used = Set(measurements.map(\.place))
        places.removeAll { !used.contains($0) }
    }

    mutating func clearMeasurements() {
        measurements = []
    }

    mutating func setExponent(_ value: Double) {
        guard value.isFinite, (1.2...6).contains(value) else { return }
        calibration.exponent = value
    }

    @discardableResult
    mutating func calibrate(reference rssi: Int) -> Bool {
        guard (-90...(-20)).contains(rssi) else { return false }
        calibration.reference = rssi
        return true
    }

    static func distance(rssi: Int, calibration: WiFiCalibration) -> Double? {
        guard (-126...(-1)).contains(rssi), calibration.isValid else { return nil }
        let value = pow(10, Double(calibration.reference - rssi) / (10 * calibration.exponent))
        return value.isFinite && value > 0 ? value : nil
    }

    func summaries() -> [WiFiPlaceSummary] {
        var grouped: [String: [WiFiMeasurement]] = [:]
        for item in measurements { grouped[item.place, default: []].append(item) }
        return grouped.map { place, items in
            let values = items.map(\.rssi)
            let average = Int((Double(values.reduce(0, +)) / Double(items.count)).rounded())
            return WiFiPlaceSummary(place: place, count: items.count, average: average,
                                    minimum: values.min() ?? 0, maximum: values.max() ?? 0,
                                    latest: items.map(\.date).max() ?? .distantPast)
        }.sorted { if $0.latest != $1.latest { return $0.latest > $1.latest }; return $0.place < $1.place }
    }
}

@MainActor
final class WiFiLabModel: ObservableObject {
    @Published private(set) var store = WiFiLabStore()
    @Published private(set) var current = WiFiReading()
    @Published var place = ""
    @Published fileprivate(set) var message = ""
    @Published private(set) var storageIssue: String?
    let preview: Bool
    private let defaults: UserDefaults?
    private let now: Date
    private var timer: Timer?

    init(preview: Bool, defaults: UserDefaults?, now: Date = Date()) {
        self.preview = preview
        self.defaults = defaults
        self.now = now
        if preview {
            var sample = WiFiLabStore()
            sample.places = ["课桌", "沙发", "窗边"]
            sample.measurements = [
                WiFiMeasurement(date: now.addingTimeInterval(-10 * 60), place: "课桌", rssi: -52, channel: 44, band: "5 GHz", txRate: 866),
                WiFiMeasurement(date: now.addingTimeInterval(-35 * 60), place: "沙发", rssi: -67, channel: 44, band: "5 GHz", txRate: 433),
                WiFiMeasurement(date: now.addingTimeInterval(-2 * 3600), place: "窗边", rssi: -74, channel: 149, band: "5 GHz", txRate: 390),
            ]
            store = sample
            current = WiFiReading(rssi: -57, channel: 44, band: "5 GHz", txRate: 866)
            place = "课桌"
        } else {
            let loaded = WiFiLabStore.load(from: defaults)
            store = loaded.store
            storageIssue = loaded.issue
            place = loaded.store.places.first ?? ""
            current = WiFiReading.read()
        }
    }

    func start() {
        guard !preview, timer == nil else { return }
        current = WiFiReading.read()
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.sample() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func sample() {
        current = WiFiReading.read()
    }

    private func save() {
        guard storageIssue == nil else { return }
        WiFiLabStore.save(store, to: defaults)
    }

    var distanceText: String {
        guard let rssi = current.rssi, let distance = WiFiLabStore.distance(rssi: rssi, calibration: store.calibration) else {
            return "不可用"
        }
        return distance < 10 ? String(format: "约 %.1f 米", distance) : String(format: "约 %.0f 米", distance)
    }

    func record() {
        message = ""
        guard storageIssue == nil else {
            message = "存档暂时受保护，请先清除损坏的测点记录。"
            return
        }
        guard current.rssi != nil else {
            message = "当前没有可用的 Wi-Fi 信号读数。"
            return
        }
        guard store.record(place: place, reading: current, at: preview ? now : Date()) else {
            message = "请输入 1–24 个字符的位置名称。"
            return
        }
        place = store.places.first ?? place
        save()
        message = "已记录：\(place) · \(current.rssi!) dBm"
    }

    func remove(_ id: UUID) {
        guard storageIssue == nil else { return }
        store.remove(id: id)
        if !store.places.contains(place) { place = store.places.first ?? "" }
        save()
    }

    func clearAll() {
        store = WiFiLabStore()
        storageIssue = nil
        place = ""
        message = ""
        WiFiLabStore.clear(from: defaults)
    }

    func setExponent(_ value: Double) {
        guard storageIssue == nil else { return }
        store.setExponent(value)
        save()
    }

    func calibrate() {
        guard storageIssue == nil, let rssi = current.rssi else {
            message = "当前没有可用于校准的信号读数。"
            return
        }
        guard store.calibrate(reference: rssi) else {
            message = "当前信号超出 1 米校准的合理范围（-90 至 -20 dBm）。"
            return
        }
        save()
        message = "已把当前信号 \(rssi) dBm 设为 1 米参考。"
    }
}

struct WiFiLabView: View {
    @ObservedObject var model: Monitor
    let active: Bool
    @StateObject private var lab: WiFiLabModel
    @State private var confirmClear = false

    init(model: Monitor, active: Bool) {
        self.model = model
        self.active = active
        _lab = StateObject(wrappedValue: WiFiLabModel(preview: model.pond.isPreview,
                                                      defaults: model.pond.isPreview ? nil : model.localDataDefaults,
                                                      now: model.activityDate))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            healthCard
            currentCard
            recordCard
            calibrationCard
            savedCard
            Text("测点只保存在本机；不保存热点名称、BSSID 或精确位置。仅在 Wi‑Fi 实验室打开时读取当前连接。")
                .font(.system(size: 12)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { if active { lab.start() } }
        .onDisappear { lab.stop() }
        .onChange(of: active) { value in
            if value { lab.start() } else { lab.stop() }
        }
    }

    private func metric(_ title: String, _ value: String, tint: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
            Text(value).font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(tint ?? model.ink).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var healthCard: some View {
        let reading = lab.current
        let score: Int? = reading.rssi.map { rssi in
            var value: Double
            switch rssi {
            case (-50)...(-1): value = 100
            case (-60)...(-51): value = 100 - Double(-50 - rssi) * 1.5
            case (-70)...(-61): value = 85 - Double(-60 - rssi) * 1.5
            case (-80)...(-71): value = 70 - Double(-70 - rssi) * 2.0
            default: value = max(10, 50 - Double(-80 - rssi) * 3.0)
            }
            if let tx = reading.txRate {
                value += tx >= 400 ? 0 : tx >= 100 ? -6 : -14
            }
            return Int(min(100, max(0, value.rounded())))
        }
        let label: String
        let tint: Color
        if let score {
            if score >= 85 { label = "连接健康 · 很稳"; tint = model.mint }
            else if score >= 65 { label = "连接健康 · 良好"; tint = model.mint }
            else if score >= 45 { label = "连接健康 · 偏弱"; tint = model.apricot }
            else { label = "连接健康 · 较差"; tint = model.coral }
        } else {
            label = "未读取到 Wi‑Fi 信号"
            tint = model.muted
        }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Label("连接健康", systemImage: "waveform.path.ecg.rectangle")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                Spacer(minLength: 3)
                StatusChip(text: label, icon: score == nil ? "wifi.slash" : "checkmark.circle.fill", color: tint)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(score.map { "\($0)" } ?? "—").font(.system(size: 28, weight: .bold, design: .rounded)).foregroundColor(tint).monospacedDigit()
                Text("/ 100").font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
                Spacer(minLength: 3)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(reading.rssi.map { "\($0) dBm" } ?? "RSSI —").font(.system(size: 11.5, weight: .semibold)).monospacedDigit()
                    Text("\(reading.band ?? "—") · \(reading.txRate.map { "\(Int($0)) Mbps" } ?? "速率 —")").font(.system(size: 10)).foregroundColor(model.muted)
                }
            }
            Text(healthAdvice(score: score, reading: reading))
                .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Button("导出诊断报告") { exportReport(score: score) }
                    .buttonStyle(PondActionStyle(model: model, prominent: true))
                Spacer(minLength: 0)
                Text("不含 SSID / BSSID").font(.system(size: 9.5)).foregroundColor(model.muted)
            }
        }
        .caiyuCard(model, shadow: false)
    }

    private func healthAdvice(score: Int?, reading: WiFiReading) -> String {
        guard let score else { return "连接到 Wi‑Fi 后即可给出基于 RSSI 与协商速率的粗估分数；不读取热点名称或位置。" }
        var tips: [String] = []
        if score < 65 { tips.append("离路由器更近一些，或减少墙体遮挡") }
        if let channel = reading.channel, channel <= 14 { tips.append("2.4 GHz 信道较拥挤，可尝试 5 GHz") }
        if let rate = reading.txRate, rate < 200 { tips.append("协商速率偏低，检查是否连接到旧频段") }
        return tips.isEmpty ? "当前信号强度与协商速率都不错；本分数只看 RSSI 与速率粗估，不代表实际测速。" : "建议：" + tips.joined(separator: "；") + "。本分数只看 RSSI 与速率粗估，不代表实际测速。"
    }

    private func exportReport(score: Int?) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Caiyu-WiFi-Report.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let df = ISO8601DateFormatter()
        let reading = lab.current
        let report: [String: Any] = [
            "format": "caiyu-wifi-report",
            "version": 1,
            "generatedAt": df.string(from: Date()),
            "rssi": reading.rssi ?? NSNull(),
            "channel": reading.channel ?? NSNull(),
            "band": reading.band ?? NSNull(),
            "txRate": reading.txRate ?? NSNull(),
            "healthScore": score ?? NSNull(),
            "calibration": ["reference": lab.store.calibration.reference, "exponent": lab.store.calibration.exponent],
            "places": lab.store.summaries().map { ["place": $0.place, "count": $0.count, "averageRSSI": $0.average] },
            "notes": ["仅本机生成，不上传。", "不包含热点名称、BSSID 或精确位置。", "健康分数为 RSSI 与协商速率粗估，不代表实际测速。"],
        ]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: url, options: .atomic)
            lab.message = "已导出：\(url.lastPathComponent)"
        }
    }

    private var currentCard: some View {
        let channel = [lab.current.channel.map(String.init), lab.current.band].compactMap { $0 }.joined(separator: " · ")
        let rate = lab.current.txRate.map { String(format: "%.0f Mbps", $0) } ?? "—"
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("当前 Wi‑Fi", systemImage: "wifi").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                Text("不读热点名称").font(.system(size: 11)).foregroundColor(model.muted)
            }
            HStack(spacing: 8) {
                metric("信号", lab.current.rssi.map { "\($0) dBm" } ?? "不可用", tint: model.mint)
                metric("信道 / 频段", channel.isEmpty ? "—" : channel, tint: model.sky)
                metric("协商速率", rate, tint: model.apricot)
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("距离粗估").font(.system(size: 12, weight: .medium)).foregroundColor(model.muted)
                Text(lab.distanceText).font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(model.mint).monospacedDigit()
                Spacer(minLength: 0)
            }
            Text("单点信号只能粗估距离，不能判断方向；墙体、人体和摆放都会改变读数。")
                .font(.system(size: 12)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var recordCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label("记录测点", systemImage: "mappin.and.ellipse").font(.system(size: 15, weight: .semibold))
            HStack(spacing: 7) {
                TextField("位置名称，例如课桌 / 沙发", text: $lab.place)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("测量位置名称")
                    .padding(.horizontal, 9).padding(.vertical, 7)
                    .background(model.muted.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(model.hairline, lineWidth: 1))
                Button("记录") { lab.record() }
                    .buttonStyle(PondActionStyle(model: model, prominent: true))
                    .accessibilityHint("记录当前位置标签和当前 RSSI")
            }
            if !lab.store.places.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(lab.store.places.prefix(8)), id: \.self) { name in
                            Button {
                                lab.place = name
                            } label: {
                                Text(name).font(.system(size: 11, weight: .medium))
                                    .padding(.horizontal, 8).padding(.vertical, 4)
                                    .background(model.mint.opacity(lab.place == name ? 0.18 : 0.07), in: Capsule())
                                    .overlay(Capsule().stroke(lab.place == name ? model.mint.opacity(0.5) : model.hairline, lineWidth: 1))
                                    .foregroundColor(lab.place == name ? model.mint : model.ink)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("选择位置 \(name)")
                        }
                    }
                }
            }
            if !lab.message.isEmpty {
                Text(lab.message).font(.system(size: 12))
                    .foregroundColor(lab.message.hasPrefix("已记录") || lab.message.hasPrefix("已把") ? model.mint : model.pondWarmInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("只保存位置标签、RSSI、信道、协商速率和记录时间；不存热点名称、BSSID 或精确位置。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var calibrationCard: some View {
        let options: [(String, Double)] = [("开阔 2.0", 2.0), ("室内 2.7", 2.7), ("隔墙 3.4", 3.4)]
        let exponent = Binding<Double>(
            get: { lab.store.calibration.exponent },
            set: { lab.setExponent($0) }
        )
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("距离粗估校准", systemImage: "ruler").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                Text("1 米参考 \(lab.store.calibration.reference) dBm")
                    .font(.system(size: 12, weight: .medium)).foregroundColor(model.muted).monospacedDigit()
            }
            Text("环境衰减").font(.system(size: 11, weight: .medium)).foregroundColor(model.muted)
            CaiyuSegmented(model: model, options: options, selection: exponent, labelSize: 12)
                .accessibilityLabel("环境传播衰减系数")
            HStack(spacing: 8) {
                Button {
                    lab.calibrate()
                } label: {
                    Label("用当前信号作 1 米校准", systemImage: "scope")
                }
                .buttonStyle(PondActionStyle(model: model))
                Spacer(minLength: 0)
            }
            Text("默认 -45 dBm / 室内 2.7。把电脑放在距路由器约 1 米处点校准，会让粗估更贴近现场；数值仍是估算。")
                .font(.system(size: 11)).foregroundColor(model.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .caiyuCard(model, shadow: false)
    }

    private var savedCard: some View {
        let summaries = lab.store.summaries()
        let recent = Array(lab.store.measurements.prefix(6))
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("位置测点", systemImage: "list.bullet.rectangle").font(.system(size: 15, weight: .semibold))
                Spacer(minLength: 3)
                if !lab.store.measurements.isEmpty {
                    Button("清除") { confirmClear = true }
                        .buttonStyle(.plain).font(.system(size: 11, weight: .medium)).foregroundColor(model.coral)
                }
            }
            if let issue = lab.storageIssue {
                Text(issue).font(.system(size: 12)).foregroundColor(model.pondWarmInk)
                    .fixedSize(horizontal: false, vertical: true)
            } else if summaries.isEmpty {
                Text("还没有测点。在卧室、书桌或客厅各记录几次，就能对比信号差异。")
                    .font(.system(size: 12)).foregroundColor(model.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(Array(summaries.prefix(5))) { item in
                    HStack(spacing: 7) {
                        Text(item.place).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Spacer(minLength: 3)
                        Text("平均 \(item.average) dBm · \(item.minimum)…\(item.maximum) dBm")
                            .font(.system(size: 11)).foregroundColor(model.muted).monospacedDigit()
                        Text("\(item.count) 次").font(.system(size: 11, weight: .medium)).foregroundColor(model.mint)
                    }
                    .accessibilityElement(children: .combine)
                }
                Divider()
                ForEach(recent) { item in
                    HStack(spacing: 6) {
                        Text(item.place).font(.system(size: 12, weight: .medium)).lineLimit(1)
                        Text("\(item.rssi) dBm").font(.system(size: 12)).monospacedDigit().foregroundColor(model.mint)
                        if let channel = item.channel {
                            Text("ch \(channel)").font(.system(size: 11)).foregroundColor(model.muted).monospacedDigit()
                        }
                        Spacer(minLength: 2)
                        Text(item.date.formatted(date: .omitted, time: .shortened))
                            .font(.system(size: 10)).foregroundColor(model.muted).lineLimit(1)
                        if lab.storageIssue == nil && !lab.preview {
                            Button {
                                lab.remove(item.id)
                            } label: {
                                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundColor(model.muted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("删除 \(item.place) 测点")
                        }
                    }
                }
            }
            Text("最多保存 200 个测点、24 个位置标签。")
                .font(.system(size: 11)).foregroundColor(model.muted)
        }
        .caiyuCard(model, shadow: false)
        .alert("清除全部 Wi‑Fi 测点？", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) { lab.clearAll() }
        } message: {
            Text("会删除本机保存的测点、位置标签和距离校准设置。")
        }
    }
}

enum WiFiLabCheck {
    @MainActor
    static func run() {
        let suite = "io.github.cykx-ok.caiyu-mac.wifi-check.\(UUID())"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let calibration = WiFiCalibration(reference: -45, exponent: 2.7)
        let one = WiFiLabStore.distance(rssi: -45, calibration: calibration)!
        precondition(abs(one - 1) < 0.0001)
        let ten = WiFiLabStore.distance(rssi: -72, calibration: calibration)!
        precondition(abs(ten - 10) < 0.0001)
        precondition(WiFiLabStore.distance(rssi: 4, calibration: calibration) == nil)
        precondition(WiFiLabStore.distance(rssi: -60, calibration: WiFiCalibration(reference: 0, exponent: 2.7)) == nil)
        precondition(WiFiLabStore.distance(rssi: -60, calibration: WiFiCalibration(reference: -45, exponent: 0.1)) == nil)

        var store = WiFiLabStore()
        let reading = WiFiReading(rssi: -58, channel: 44, band: "5 GHz", txRate: 866)
        precondition(!store.record(place: "  ", reading: reading, at: now))
        precondition(!store.record(place: "书桌", reading: WiFiReading(rssi: 0), at: now))
        precondition(!store.record(place: String(repeating: "a", count: 25), reading: reading, at: now))
        precondition(store.record(place: " 课桌 ", reading: reading, at: now, id: UUID()))
        precondition(store.record(place: "沙发", reading: WiFiReading(rssi: -70, channel: 999), at: now.addingTimeInterval(10)))
        precondition(store.places == ["沙发", "课桌"])
        precondition(store.measurements.first?.place == "沙发" && store.measurements.first?.channel == nil)
        let again = store.record(place: "课桌", reading: WiFiReading(rssi: -52, channel: 44, band: "5 GHz", txRate: 866), at: now.addingTimeInterval(20))
        precondition(again && store.places == ["课桌", "沙发"] && store.measurements.first?.rssi == -52)
        let summaries = store.summaries()
        precondition(summaries.first?.place == "课桌" && summaries.first?.count == 2 && summaries.first?.average == -55)
        let removedID = store.measurements.first!.id
        store.remove(id: removedID)
        precondition(store.measurements.count == 2 && store.places == ["课桌", "沙发"])
        precondition(!store.calibrate(reference: -95) && store.calibrate(reference: -60) && store.calibration.reference == -60)
        store.setExponent(0)
        precondition(store.calibration.exponent == 2.7)
        store.setExponent(3.4)
        precondition(store.calibration.exponent == 3.4)

        for index in 0..<260 {
            store.record(place: "位置 \(index % 40)", reading: reading, at: now.addingTimeInterval(Double(index + 30)))
        }
        precondition(store.measurements.count == WiFiLabStore.measurementLimit)
        precondition(store.places.count == WiFiLabStore.placeLimit)

        var fresh = WiFiLabStore()
        fresh.record(place: "书桌", reading: reading, at: now)
        fresh.setExponent(2.0)
        fresh.calibrate(reference: -50)
        WiFiLabStore.save(fresh, to: defaults)
        let loaded = WiFiLabStore.load(from: defaults)
        precondition(loaded.issue == nil && loaded.store == fresh)
        let encoded = try! JSONEncoder().encode(fresh)
        let decoded = try! JSONDecoder().decode(WiFiLabStore.self, from: encoded)
        precondition(decoded == fresh)
        var badObject = try! JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        var badMeasurement = (badObject["measurements"] as! [[String: Any]])[0]
        badMeasurement["rssi"] = 12
        badObject["measurements"] = [badMeasurement]
        let corrupt = try! JSONSerialization.data(withJSONObject: badObject)
        precondition((try? JSONDecoder().decode(WiFiLabStore.self, from: corrupt)) == nil)
        defaults.set(corrupt, forKey: WiFiLabStore.storage)
        let broken = WiFiLabStore.load(from: defaults)
        precondition(broken.store.measurements.isEmpty && broken.issue != nil)
        WiFiLabStore.clear(from: defaults)
        precondition(defaults.object(forKey: WiFiLabStore.storage) == nil)

        let preview = WiFiLabModel(preview: true, defaults: nil, now: now)
        precondition(preview.store.places.count == 3 && preview.distanceText.hasPrefix("约 "))
        precondition(preview.store.summaries().count == 3)
        print("Wi-Fi lab checks passed: distance calibration, places, 200-point limit, validated archive, preview")
    }
}
