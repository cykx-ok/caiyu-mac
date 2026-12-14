// 列出某个进程当前在屏幕上的窗口（含层级），用来确认弹窗是否真的显示。
// 用法：windows <进程名>
import CoreGraphics
import Foundation

let owner = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Caiyu"
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for window in list where (window[kCGWindowOwnerName as String] as? String) == owner {
    let bounds = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
    print("layer \(window[kCGWindowLayer as String] ?? 0) name \(window[kCGWindowName as String] ?? "-") bounds \(bounds)")
}
