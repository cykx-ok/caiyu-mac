import AppKit
import ApplicationServices

enum Charge {
    static let settings = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!
    static let options = [80, 85, 90, 95, 100]

    static func apply(_ target: Int, model: Monitor) {
        guard options.contains(target), !model.applying else { return }
        guard AXIsProcessTrusted() else {
            model.message = "请在「辅助功能」允许菜鱼 Mac 小助手，再点一次。也可手动设置。"
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            return
        }
        model.applying = true
        model.message = "正在打开系统电池设置…"
        NSWorkspace.shared.open(settings)
        DispatchQueue.global(qos: .userInitiated).async {
            let result = change(target)
            DispatchQueue.main.async { model.message = result; model.applying = false }
        }
    }

    static func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }

    static func elements(_ root: AXUIElement) -> [AXUIElement] {
        var queue = [root]
        var index = 0
        while index < queue.count && index < 450 {
            if let children = attribute(queue[index], kAXChildrenAttribute) as? [AXUIElement] { queue += children }
            index += 1
        }
        return queue
    }

    static func labels(_ element: AXUIElement) -> [String] {
        [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute].compactMap { attribute(element, $0) as? String }
    }

    static func change(_ target: Int) -> String {
        let fallback = "未确认上限，请在「电池 → 充电 ⓘ」手动检查。"
        var opened = false
        for _ in 0..<14 {
            Thread.sleep(forTimeInterval: 0.35)
            guard let process = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first, process.isActive else { continue }
            let app = AXUIElementCreateApplication(process.processIdentifier)
            guard let window = (attribute(app, kAXWindowsAttribute) as? [AXUIElement])?.first else { continue }
            let nodes = elements(window)
            let buttons = nodes.filter { attribute($0, kAXRoleAttribute) as? String == kAXButtonRole }
            let hasLimit = nodes.contains { labels($0).contains { $0.contains("充电上限") || $0.localizedCaseInsensitiveContains("Charge Limit") } }
            if hasLimit {
                let sliders = nodes.filter { attribute($0, kAXRoleAttribute) as? String == kAXSliderRole && (attribute($0, kAXMinValueAttribute) as? NSNumber)?.doubleValue == 80 && (attribute($0, kAXMaxValueAttribute) as? NSNumber)?.doubleValue == 100 }
                guard sliders.count == 1, let slider = sliders.first, process.isActive else { return fallback }
                guard AXUIElementSetAttributeValue(slider, kAXValueAttribute as CFString, NSNumber(value: target)) == .success else { return fallback }
                Thread.sleep(forTimeInterval: 0.2)
                guard (attribute(slider, kAXValueAttribute) as? NSNumber)?.intValue == target else { return fallback }
                let done = buttons.filter { labels($0).contains { ["完成", "Done"].contains($0) } }
                if done.count == 1, process.isActive, AXUIElementPerformAction(done[0], kAXPressAction as CFString) == .success {
                    return "已提交 \(target)% 上限，请以系统显示为准。"
                }
                return "滑块已调至 \(target)%，请在系统设置中点「完成」。"
            }
            if !opened {
                let charging = buttons.filter { button in
                    labels(button).contains { ["Charging", "Charging…", "Charging Info", "Charging information", "充电", "充电…", "充电信息"].contains($0) }
                }
                if charging.count == 1 && process.isActive {
                    opened = AXUIElementPerformAction(charging[0], kAXPressAction as CFString) == .success
                }
            }
        }
        return fallback
    }
}
