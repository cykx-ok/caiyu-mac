import Foundation

/// 0.11 只读命令行：`--version` / `--status` / `--json-status` / `--pages` / `--help`。
/// 不启动界面、不请求权限、不写任何文件或偏好。
enum CLIStatus {
    private static let pageNames: [(Int, String, String)] = [
        (AppPage.battery, "battery", "电池与电源"),
        (AppPage.fan, "fan", "风扇"),
        (AppPage.hardware, "hardware", "硬件与内核"),
        (AppPage.keyboard, "keyboard", "键盘记录"),
        (AppPage.activity, "activity", "用机活动"),
        (AppPage.clipboard, "clipboard", "剪贴板"),
        (AppPage.widgets, "widgets", "桌面组件"),
        (AppPage.windows, "windows", "窗口"),
        (AppPage.screenshot, "screenshot", "截图工作台"),
        (AppPage.wifi, "wifi", "Wi-Fi 实验室"),
        (AppPage.menuBar, "menubar", "菜单栏整理"),
        (AppPage.settings, "settings", "设置"),
    ]

    static func runIfRequested(arguments: [String] = CommandLine.arguments) -> Bool {
        let args = Set(arguments.dropFirst())
        let wantsVersion = args.contains("--version") || args.contains("-v")
        let wantsStatus = args.contains("--status")
        let wantsJSON = args.contains("--json-status")
        let wantsPages = args.contains("--pages")
        let wantsHelp = args.contains("--help") || args.contains("-h")
        guard wantsVersion || wantsStatus || wantsJSON || wantsPages || wantsHelp else { return false }
        if wantsHelp {
            print("""
            菜鱼 Mac 小助手 只读 CLI（0.11）
              --version       打印版本号
              --status        打印一次性系统摘要（CPU / 内存 / 电池 / 风扇 / 网络）
              --json-status   与 --status 相同，输出 JSON
              --pages         列出页面 key 与对应 caiyu:// URL
              --help          显示帮助
            只读：不启动界面、不请求权限、不修改设置。
            """)
            return true
        }
        if wantsPages {
            for page in pageNames {
                print("\(page.1)\t\(page.2)\tcaiyu://\(page.1)")
            }
            return true
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        if wantsVersion && !wantsStatus && !wantsJSON {
            print(version)
            return true
        }
        let power = Power.read()
        var usage = Usage()
        usage.sampleResources()
        Thread.sleep(forTimeInterval: 0.35)
        usage.sampleResources()
        let fan = FanControl(readHardware: true)
        let fanReading = fan.readings.first
        let network = WiFiReading.read()
        if wantsJSON || wantsStatus {
            var dict: [String: Any] = [
                "version": version,
                "macOS": ProcessInfo.processInfo.operatingSystemVersionString,
                "cpuPercent": usage.cpu ?? -1,
                "memoryPercent": usage.memory ?? -1,
                "diskPercent": usage.disk ?? -1,
                "batteryCharge": power.charge,
                "batteryState": power.state,
                "batteryHealth": power.health,
                "batteryCycles": power.cycles,
                "fanRPM": fanReading?.actual ?? -1,
                "wifiRSSI": network.rssi ?? 0,
            ]
            if wantsJSON {
                dict["readonly"] = true
                let data = (try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys])) ?? Data("{}".utf8)
                print(String(decoding: data, as: UTF8.self))
            } else {
                print("菜鱼 Mac 小助手 \(version)")
                print("CPU: \(usage.cpu.map { "\($0)%" } ?? "—") · 内存: \(usage.memory.map { "\($0)%" } ?? "—") · 磁盘: \(usage.disk.map { "\($0)%" } ?? "—")")
                print("电池: \(power.charge) · \(power.state) · 健康 \(power.health) · 循环 \(power.cycles)")
                print("风扇: \(fanReading.map { "\($0.actual) RPM" } ?? "—")")
                print("Wi‑Fi 信号: \(network.rssi.map { "\($0) dBm" } ?? "—")")
            }
        }
        if wantsVersion { print(version) }
        return true
    }
}
