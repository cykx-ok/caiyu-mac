import SwiftUI

/// 小面积的星海签名；只有独立鱼缸会展开环境。固定文字不随水纹移动。
struct PondScene: View {
    let light: Bool
    let stage: Int
    var companions: [CGFloat] = []
    var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.pondStaticPreview) private var staticPreview

    private var still: Bool { paused || reduced || staticPreview || CommandLine.arguments.contains("--check") }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 160
            let scale = min(proxy.size.width / 108, proxy.size.height / 72)
            TimelineView(.animation(minimumInterval: 1.0/12, paused: still)) { tick in
                let phase = still ? 0 : tick.date.timeIntervalSinceReferenceDate * .pi / 3
                ZStack {
                    backdrop(phase: phase, wide: wide)
                    if wide {
                        ForEach(companions.indices, id: \.self) { index in
                            FishGlyph(kind: index == 1 ? .ray : .fish,
                                      skin: Color(hex: index == 1 ? 0xFFBF8E : 0x91B6FF),
                                      fin: Color(hex: index == 1 ? 0xDF8175 : 0x62BDD9),
                                      size: companions[index] * scale, phase: phase + Double(index))
                                .offset(x: -proxy.size.width * 0.31 + CGFloat(index) * 12 * scale,
                                        y: scale * (CGFloat(index-1) * 16 + CGFloat(sin(phase + Double(index))) * 2))
                        }
                    }
                    FishGlyph(kind: stage >= 7 ? .whale : stage == 3 ? .swordfish : .fish,
                              skin: Color(hex: light ? 0x70D9C8 : 0x9EF6D7),
                              fin: Color(hex: light ? 0x318AB4 : 0x62BDD9),
                              size: CGFloat(68 + min(stage, 9) * 4) * scale, spots: stage >= 2, phase: phase)
                        .offset(x: CGFloat(sin(phase)) * (wide ? 6 : 2),
                                y: CGFloat(cos(phase)) * (wide ? 3 : 1))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func backdrop(phase: Double, wide: Bool) -> some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let teal = Color(hex: light ? 0x318AB4 : 0x83EDDA)
            let apricot = Color(hex: light ? 0xBC5D34 : 0xFFBF8E)
            for index in 0..<6 {
                let y = h * (0.37 + CGFloat(index) * 0.075) + CGFloat(sin(phase * 0.6)) * 1.8
                let path = Path {
                    $0.move(to: .init(x: -7, y: y + h * 0.12))
                    $0.addCurve(to: .init(x: w+8, y: y-h*0.22),
                                control1: .init(x: w*0.34, y: y+h*0.08),
                                control2: .init(x: w*0.69, y: y-h*0.36))
                }
                context.stroke(path, with: .color(teal.opacity(index == 1 ? 0.31 : 0.14)), lineWidth: wide ? 1 : 0.65)
            }
            for (index, point) in [(0.17,0.26),(0.86,0.32),(0.72,0.78)].enumerated() {
                let x = w * point.0, y = h * point.1, r = CGFloat(5-index) * (wide ? 1.25 : 1)
                let star = Path {
                    $0.move(to: .init(x: x, y: y-r))
                    $0.addQuadCurve(to: .init(x: x+r, y: y), control: .init(x: x+r*0.12, y: y-r*0.12))
                    $0.addQuadCurve(to: .init(x: x, y: y+r), control: .init(x: x+r*0.12, y: y+r*0.12))
                    $0.addQuadCurve(to: .init(x: x-r, y: y), control: .init(x: x-r*0.12, y: y+r*0.12))
                    $0.addQuadCurve(to: .init(x: x, y: y-r), control: .init(x: x-r*0.12, y: y-r*0.12))
                }
                context.fill(star, with: .color(apricot.opacity(0.76 + 0.23 * sin(phase * 1.5 + Double(index)))))
            }
            let bubbles: [(CGFloat, CGFloat, CGFloat)] = [
                (0.81,0.17,2.2), (0.89,0.11,1.3), (0.19,0.69,2.5), (0.12,0.55,1.5), (0.94,0.62,1.9),
            ]
            for (index, bubble) in bubbles.enumerated() {
                let x = w*bubble.0, y = h*bubble.1 + CGFloat(sin(phase + Double(index))) * 1.8
                let r = bubble.2 * (wide ? 1.42 : 1)
                context.stroke(Path(ellipseIn: .init(x: x-r, y: y-r, width: 2*r, height: 2*r)),
                               with: .color(teal.opacity(0.49)), lineWidth: 0.7)
            }
            if wide {
                for index in 0..<12 {
                    let left = index < 6
                    let x = left ? CGFloat(12+index*6) : w-CGFloat(12+(index-6)*6)
                    let growth = h * (0.16 + CGFloat(index*7%9) * 0.022)
                    let sway = CGFloat(sin(phase+Double(index))) * 4
                    let weed = Path {
                        $0.move(to: .init(x: x, y: h))
                        $0.addQuadCurve(to: .init(x: x+sway-3, y: h-growth),
                                        control: .init(x: x+9, y: h-growth*0.6))
                    }
                    context.stroke(weed, with: .color((left ? teal : apricot).opacity(0.35)),
                                   style: .init(lineWidth: CGFloat(index%3)+1, lineCap: .round))
                }
            }
        }
    }
}

struct AquariumView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var pond: Pond

    var body: some View {
        let log = pond.log
        let today = log.data(for: .today)
        let maxCount = max(1, today.counts.values.max() ?? 1)
        let companions = today.counts.values.filter { $0 > 0 }.sorted(by: >).prefix(3).map {
            12 + 14 * CGFloat($0) / CGFloat(maxCount)
        }
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("桌面鱼缸").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("Lv.\(log.stage + 1) · \(log.zone)").font(.caption.weight(.semibold)).foregroundColor(model.mint)
            }
            PondScene(light: model.light, stage: log.stage, companions: companions, paused: model.aquariumOccluded)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    RadialGradient(colors: [model.sky.opacity(0.20), model.mint.opacity(0.035)],
                                   center: .topTrailing, startRadius: 8, endRadius: 235)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            HStack {
                Text(PondLog.titles[log.stage]).foregroundColor(model.ink)
                Spacer()
                Text(pond.isPreview ? "海域示例" : pond.recordingStatus.title)
            }.font(.caption.weight(.medium)).foregroundColor(model.muted)
        }
        .padding(14).frame(width: 356, height: 206)
        .background(model.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.08 : 0.28), radius: 14, x: 0, y: 6)
        .foregroundColor(model.ink)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
    }
}
