import AppKit
import ImageIO
import UniformTypeIdentifiers

/// 用 `--check` 渲染的截图合成一张界面轮播 GIF（无需录屏权限）。
/// 用法：./build/slideshow build screenshots/demo.gif [current|insights|pond]

struct Slide {
    let file: String
    let caption: String
    let width: CGFloat
}

let root = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build"
let output = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "screenshots/demo.gif"
let general: [Slide] = [
    Slide(file: "night-insights.png", caption: "活动 · 网络吞吐与本机活动", width: 520),
    Slide(file: "day-0.png", caption: "电池 · 健康度与养护建议", width: 520),
    Slide(file: "day-clipboard.png", caption: "剪贴板 · 置顶、搜索与一键复制", width: 520),
    Slide(file: "day-2.png", caption: "组件 · 五张桌面卡片", width: 520),
    Slide(file: "day-widget-resource.png", caption: "系统资源卡片", width: 468),
    Slide(file: "day-widget-network.png", caption: "网络卡片 · 实时上下行", width: 468),
    Slide(file: "day-widget-battery.png", caption: "电池卡片 · 净功率与电源适配器", width: 468),
    Slide(file: "day-widget-screen.png", caption: "屏幕卡片 · 亮度与刷新率", width: 468),
    Slide(file: "day-widget-clock.png", caption: "桌面时钟 · 问候与今日进度", width: 468),
    Slide(file: "day-1.png", caption: "硬件 · 内核、负载与逐核状态", width: 520),
    Slide(file: "day-4.png", caption: "温度 · 机内传感器", width: 520),
    Slide(file: "night-2.png", caption: "键盘记录 · 深海主题", width: 520),
    Slide(file: "day-7.png", caption: "热力图 · Mac / Windows 键盘布局", width: 520),
    Slide(file: "day-9.png", caption: "里程碑 · 键帽式记录", width: 520),
]
let slides: [Slide]
switch CommandLine.arguments.dropFirst(3).first {
case "pond":
    slides = [
        Slide(file: "night-2.png", caption: "键盘记录 · 回顾累计记录", width: 520),
        Slide(file: "day-7.png", caption: "Mac 键盘 · 查看各键分布", width: 520),
        Slide(file: "night-11.png", caption: "Windows 布局 · 切换修饰键", width: 520),
        Slide(file: "day-8.png", caption: "成就 · 自然解锁", width: 520),
        Slide(file: "night-9.png", caption: "里程碑 · 键位与累计记录", width: 520),
        Slide(file: "day-10.png", caption: "周报 · 回看近七天", width: 520),
        Slide(file: "report-night.png", caption: "导出周报 · 分享统计摘要", width: 530),
    ]
case "insights":
    slides = [
        Slide(file: "day-insights-off.png", caption: "活动统计 · 按需开启", width: 520),
        Slide(file: "sea-insights.png", caption: "今日 · 用机节奏与开屏次数", width: 520),
        Slide(file: "day-apps.png", caption: "应用 · 标记工作应用", width: 520),
        Slide(file: "sea-network.png", caption: "网络 · 实时吞吐与流量汇总", width: 520),
        Slide(file: "day-insights-settings.png", caption: "设置 · 把菜单栏切换为网速", width: 520),
    ]
case "current":
    slides = [
        Slide(file: "sea-onboarding.png", caption: "新手设置 · 逐项检测并申请系统权限", width: 470),
        Slide(file: "day-onboarding-summary.png", caption: "权限总览 · 已授权状态一眼可见", width: 470),
        Slide(file: "sea-hardware-kernel.png", caption: "硬件 · 内核态、P/E 逐核与负载", width: 500),
        Slide(file: "sea-hardware-screen.png", caption: "屏幕 · 实时帧率与亮度时间流", width: 500),
        Slide(file: "sea-hardware-clicks.png", caption: "点击 · 今日、会话与近 7 天左右键", width: 500),
        Slide(file: "sea-battery.png", caption: "电池 · 健康度、净功率与预计时间", width: 500),
        Slide(file: "sea-battery-plugged.png", caption: "电池 · 插电时电源适配器怎么读", width: 500),
        Slide(file: "sea-lab-wifi.png", caption: "实验室 · Wi‑Fi 测点与距离粗估", width: 500),
        Slide(file: "sea-lab-windows.png", caption: "实验室 · 窗口标签管理", width: 500),
        Slide(file: "sea-lab-screenshot.png", caption: "实验室 · 截图钉桌面与本机 OCR", width: 500),
        Slide(file: "sea-widgets-center.png", caption: "组件中心 · 原生预览与探索模板", width: 500),
        Slide(file: "sea-widget-battery.png", caption: "电池卡片 · 净功率 / 电源适配器", width: 468),
        Slide(file: "sea-insights.png", caption: "活动 · 活跃时段与开屏次数", width: 500),
        Slide(file: "sea-276-heatmap.png", caption: "键盘热力图 · 窄屏 Mac 布局", width: 470),
        Slide(file: "sea-356-overview.png", caption: "键盘记录 · 阶段与今日统计", width: 470),
        Slide(file: "sea-356-collection.png", caption: "里程碑 · 键帽式记录与解锁", width: 470),
    ]
default: slides = general
}

let width = 640
let height = 960
let rgb = CGColorSpaceCreateDeviceRGB()
let canvasRect = CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height))

func makeRep() -> NSBitmapImageRep {
    NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
}

func render(_ slide: Slide) -> CGImage? {
    let url = URL(fileURLWithPath: "\(root)/\(slide.file)")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        fputs("missing \(slide.file)\n", stderr)
        return nil
    }
    let rep = makeRep()
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    guard let graphics = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = graphics
    let ctx = graphics.cgContext

    let background = NSGradient(colors: [
        NSColor(calibratedRed: 0.075, green: 0.13, blue: 0.25, alpha: 1),
        NSColor(calibratedRed: 0.028, green: 0.05, blue: 0.115, alpha: 1),
    ])!
    background.draw(in: NSBezierPath(rect: canvasRect), angle: 90)

    let mintGlow = CGGradient(colorsSpace: rgb, colors: [
        NSColor(calibratedRed: 0.36, green: 0.82, blue: 0.74, alpha: 0.14).cgColor,
        NSColor.clear.cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(mintGlow, startCenter: CGPoint(x: 560, y: 860), startRadius: 6, endCenter: CGPoint(x: 560, y: 860), endRadius: 300, options: [])
    let warmGlow = CGGradient(colorsSpace: rgb, colors: [
        NSColor(calibratedRed: 0.95, green: 0.63, blue: 0.45, alpha: 0.10).cgColor,
        NSColor.clear.cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(warmGlow, startCenter: CGPoint(x: 70, y: 110), startRadius: 6, endCenter: CGPoint(x: 70, y: 110), endRadius: 280, options: [])

    var rawW = slide.width
    var rawH = rawW * CGFloat(image.height) / CGFloat(image.width)
    let maxH: CGFloat = 780
    if rawH > maxH {
        rawH = maxH
        rawW = rawH * CGFloat(image.width) / CGFloat(image.height)
    }
    let cardRect = CGRect(x: (CGFloat(width) - rawW) / 2, y: (CGFloat(height) - rawH) / 2 + 16, width: rawW, height: rawH)
    let shape = CGPath(roundedRect: cardRect, cornerWidth: 24, cornerHeight: 24, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 34, color: NSColor.black.withAlphaComponent(0.5).cgColor)
    ctx.addPath(shape)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    nsImage.draw(in: cardRect, from: .zero, operation: .sourceOver, fraction: 1)
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.setLineWidth(1.5)
    ctx.strokePath()
    ctx.restoreGState()

    let center = NSMutableParagraphStyle()
    center.alignment = .center
    let caption = slide.caption as NSString
    let captionAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 19, weight: .semibold),
        .foregroundColor: NSColor(calibratedWhite: 0.95, alpha: 0.95),
        .paragraphStyle: center,
    ]
    let captionSize = caption.size(withAttributes: captionAttrs)
    caption.draw(at: NSPoint(x: (CGFloat(width) - captionSize.width) / 2, y: 42), withAttributes: captionAttrs)

    let brand = "菜鱼 Mac 小助手 · Caiyu Mac Assistant" as NSString
    let brandAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11, weight: .medium),
        .foregroundColor: NSColor(calibratedWhite: 0.82, alpha: 0.58),
        .paragraphStyle: center,
    ]
    let brandSize = brand.size(withAttributes: brandAttrs)
    brand.draw(at: NSPoint(x: (CGFloat(width) - brandSize.width) / 2, y: CGFloat(height) - 34), withAttributes: brandAttrs)

    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage
}

func blend(_ a: CGImage, _ b: CGImage, _ alpha: CGFloat) -> CGImage? {
    let rep = makeRep()
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    guard let graphics = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = graphics
    let ctx = graphics.cgContext
    ctx.draw(a, in: canvasRect)
    ctx.setAlpha(alpha)
    ctx.draw(b, in: canvasRect)
    ctx.setAlpha(1)
    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage
}

let frames = slides.compactMap(render)
guard frames.count == slides.count else {
    fputs("incomplete slide set\n", stderr)
    exit(1)
}
let outURL = URL(fileURLWithPath: output)
try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
let fadeSteps = 3
guard let destination = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.gif.identifier as CFString, frames.count * (fadeSteps + 1), nil) else {
    fputs("cannot create gif destination\n", stderr)
    exit(1)
}
CGImageDestinationSetProperties(destination, [
    kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
] as CFDictionary)

func add(_ image: CGImage, delay: Double) {
    CGImageDestinationAddImage(destination, image, [
        kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFDelayTime: delay,
            kCGImagePropertyGIFUnclampedDelayTime: delay,
        ]
    ] as CFDictionary)
}

let hold = 1.8
let fadeDelay = 0.08
for (index, frame) in frames.enumerated() {
    add(frame, delay: hold)
    let next = frames[(index + 1) % frames.count]
    for step in 1...fadeSteps {
        if let mixed = blend(frame, next, CGFloat(step) / CGFloat(fadeSteps + 1)) {
            add(mixed, delay: fadeDelay)
        }
    }
}
guard CGImageDestinationFinalize(destination) else {
    fputs("failed to finalize gif\n", stderr)
    exit(1)
}
print("wrote \(output) with \(frames.count) slides")
