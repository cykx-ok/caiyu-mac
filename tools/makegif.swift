// 把录屏转成 GIF：按固定帧率抽帧、裁剪弹窗区域、缩小后用 ImageIO 写入。
// 用法：makegif <video.mov> <out.gif> [fps=8] [width=640] [x y w h(像素，左上角原点)] [start秒] [end秒]
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count >= 3 else {
    print("usage: makegif <video> <out.gif> [fps] [width] [x y w h] [start] [end]")
    exit(1)
}
let videoURL = URL(fileURLWithPath: arguments[1])
let outputURL = URL(fileURLWithPath: arguments[2])
let fps = arguments.count > 3 ? Double(arguments[3]) ?? 8 : 8
let targetWidth = arguments.count > 4 ? Double(arguments[4]) ?? 640 : 640
let crop: CGRect? = arguments.count >= 9 ? CGRect(x: Double(arguments[5]) ?? 0, y: Double(arguments[6]) ?? 0, width: Double(arguments[7]) ?? 0, height: Double(arguments[8]) ?? 0) : nil
let start = arguments.count > 9 ? Double(arguments[9]) ?? 0 : 0
var seconds = start

let asset = AVURLAsset(url: videoURL)
let duration = CMTimeGetSeconds(asset.duration)
guard duration.isFinite, duration > 0 else {
    print("cannot read duration")
    exit(1)
}
let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5 / fps, preferredTimescale: 600)

let end = arguments.count > 10 ? (Double(arguments[10]) ?? duration) : duration
guard let destination = CGImageDestinationCreateWithURL(outputURL as CFURL, UTType.gif.identifier as CFString, Int(max(0, end - start) * fps) + 1, nil) else {
    print("cannot create destination")
    exit(1)
}
CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)

var frameCount = 0
while seconds < min(duration, end) {
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    guard let image = try? generator.copyCGImage(at: time, actualTime: nil) else { break }
    var rect = crop ?? CGRect(x: 0, y: 0, width: image.width, height: image.height)
    rect = rect.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
    guard rect.width > 0, rect.height > 0 else { break }
    let scale = min(1, targetWidth / rect.width)
    let size = CGSize(width: (rect.width * scale).rounded(), height: (rect.height * scale).rounded())
    guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { break }
    context.interpolationQuality = .high
    // CGContext 原点在左下角：把裁剪区域（左上角原点）换算成整幅图像的绘制偏移。
    let drawRect = CGRect(x: -rect.minX * scale, y: (rect.height + rect.minY - Double(image.height)) * scale,
                          width: Double(image.width) * scale, height: Double(image.height) * scale)
    context.draw(image, in: drawRect)
    if let drawn = context.makeImage() {
        CGImageDestinationAddImage(destination, drawn, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / fps]] as CFDictionary)
        frameCount += 1
    }
    seconds += 1 / fps
}
guard CGImageDestinationFinalize(destination) else {
    print("finalize failed")
    exit(1)
}
print("frames \(frameCount) -> \(outputURL.path)")
