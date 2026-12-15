import SwiftUI

/// 品牌鱼的矢量版本：同一姿态（右上 14°、弧形尾鳍、浅色鱼腹、带高光的眼睛），按鱼种换色。
struct FishGlyph: View {
    enum Kind { case fish, whale, jelly, ray }
    let kind: Kind
    let skin: Color
    let fin: Color
    let size: CGFloat
    var spots = false

    private let dark = Color(hex: 0x10273D)

    var body: some View {
        Group {
            switch kind {
            case .whale: whale
            case .jelly: jelly
            case .ray: ray
            case .fish: fish
            }
        }
        .frame(width: size, height: size * 0.72)
        .rotationEffect(.degrees(-14))
    }

    /// Path 以左上角为原点；这里把居中坐标换算进 size × size×0.72 的画布，调用方再固定尺寸。
    private func shape(_ build: (inout Path, _ cx: CGFloat, _ cy: CGFloat) -> Void) -> Path {
        Path { path in build(&path, size / 2, size * 0.36) }
    }

    private var fish: some View {
        ZStack {
            shape { path, cx, cy in
                path.move(to: CGPoint(x: cx + size * -0.28, y: cy))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.52, y: cy + size * -0.26), control: CGPoint(x: cx + size * -0.40, y: cy + size * -0.12))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.42, y: cy), control: CGPoint(x: cx + size * -0.40, y: cy + size * -0.08))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.52, y: cy + size * 0.26), control: CGPoint(x: cx + size * -0.40, y: cy + size * 0.08))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.28, y: cy), control: CGPoint(x: cx + size * -0.40, y: cy + size * 0.12))
                path.closeSubpath()
            }.fill(fin).frame(width: size, height: size * 0.72)
            Ellipse().fill(skin).frame(width: size * 0.80, height: size * 0.50).offset(x: size * 0.05)
            shape { path, cx, cy in
                path.move(to: CGPoint(x: cx + size * -0.02, y: cy + size * -0.20))
                path.addQuadCurve(to: CGPoint(x: cx + size * 0.22, y: cy + size * -0.22), control: CGPoint(x: cx + size * 0.08, y: cy + size * -0.40))
                path.addQuadCurve(to: CGPoint(x: cx + size * 0.26, y: cy + size * -0.16), control: CGPoint(x: cx + size * 0.18, y: cy + size * -0.2))
                path.closeSubpath()
            }.fill(fin).frame(width: size, height: size * 0.72)
            shape { path, cx, cy in
                path.move(to: CGPoint(x: cx + size * 0.02, y: cy + size * 0.20))
                path.addQuadCurve(to: CGPoint(x: cx + size * 0.14, y: cy + size * 0.36), control: CGPoint(x: cx + size * 0.12, y: cy + size * 0.26))
                path.addQuadCurve(to: CGPoint(x: cx + size * 0.18, y: cy + size * 0.18), control: CGPoint(x: cx + size * 0.14, y: cy + size * 0.2))
                path.closeSubpath()
            }.fill(fin).frame(width: size, height: size * 0.72)
            Ellipse().fill(Color.white.opacity(0.35)).frame(width: size * 0.50, height: size * 0.14).offset(x: size * 0.10, y: size * 0.12)
            Circle().fill(Color.white).frame(width: size * 0.15).offset(x: size * 0.33, y: -size * 0.06)
            Circle().fill(dark).frame(width: size * 0.08).offset(x: size * 0.35, y: -size * 0.06)
            Circle().fill(Color.white).frame(width: size * 0.03).offset(x: size * 0.37, y: -size * 0.09)
            if spots {
                ForEach(0..<3) { index in
                    Circle().fill(fin.opacity(0.55)).frame(width: size * 0.09)
                        .offset(x: CGFloat(index - 1) * size * 0.14 - size * 0.02, y: size * 0.0)
                }
            }
        }
    }

    private var whale: some View {
        ZStack {
            shape { path, cx, cy in
                path.move(to: CGPoint(x: cx + size * -0.30, y: cy))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.50, y: cy + size * -0.24), control: CGPoint(x: cx + size * -0.44, y: cy + size * -0.06))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.40, y: cy), control: CGPoint(x: cx + size * -0.42, y: cy + size * -0.08))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.50, y: cy + size * 0.24), control: CGPoint(x: cx + size * -0.44, y: cy + size * 0.08))
                path.closeSubpath()
            }.fill(fin).frame(width: size, height: size * 0.72)
            Capsule().fill(skin).frame(width: size * 0.76, height: size * 0.46).offset(x: size * 0.08)
            Capsule().fill(Color.white.opacity(0.35)).frame(width: size * 0.48, height: size * 0.12).offset(x: size * 0.10, y: size * 0.12)
            Ellipse().fill(fin).frame(width: size * 0.18, height: size * 0.09).rotationEffect(.degrees(30)).offset(x: size * 0.02, y: size * 0.20)
            Circle().fill(Color.white).frame(width: size * 0.11).offset(x: size * 0.30, y: -size * 0.07)
            Circle().fill(dark).frame(width: size * 0.06).offset(x: size * 0.31, y: -size * 0.07)
            ForEach(0..<3) { index in
                Capsule().fill(dark.opacity(0.25)).frame(width: size * 0.22, height: size * 0.012)
                    .offset(x: size * 0.18, y: size * 0.05 + CGFloat(index) * size * 0.04)
            }
        }
    }

    private var jelly: some View {
        ZStack {
            ForEach(0..<4) { index in
                shape { path, cx, cy in
                    let x = cx + CGFloat(index - 2) * size * 0.13 + size * 0.065
                    path.move(to: CGPoint(x: x, y: cy + size * 0.08))
                    path.addQuadCurve(to: CGPoint(x: x + size * 0.05, y: cy + size * 0.36), control: CGPoint(x: x - size * 0.07, y: cy + size * 0.22))
                }.stroke(fin, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round)).frame(width: size, height: size * 0.72)
            }
            Ellipse().fill(skin).frame(width: size * 0.62, height: size * 0.50).offset(y: -size * 0.08)
            Ellipse().fill(Color.white.opacity(0.35)).frame(width: size * 0.30, height: size * 0.12).offset(x: -size * 0.08, y: -size * 0.2)
            Capsule().fill(fin).frame(width: size * 0.62, height: size * 0.07).offset(y: size * 0.13)
            Circle().fill(dark).frame(width: size * 0.07).offset(x: -size * 0.10, y: -size * 0.04)
            Circle().fill(dark).frame(width: size * 0.07).offset(x: size * 0.10, y: -size * 0.04)
        }
    }

    private var ray: some View {
        ZStack {
            shape { path, cx, cy in
                path.move(to: CGPoint(x: cx + size * -0.16, y: cy))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.50, y: cy + size * 0.08), control: CGPoint(x: cx + size * -0.36, y: cy + size * 0.02))
            }.stroke(fin, style: StrokeStyle(lineWidth: size * 0.03, lineCap: .round)).frame(width: size, height: size * 0.72)
            shape { path, cx, cy in
                path.move(to: CGPoint(x: cx + size * 0.46, y: cy))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.18, y: cy + size * -0.32), control: CGPoint(x: cx + size * 0.14, y: cy + size * -0.22))
                path.addQuadCurve(to: CGPoint(x: cx + size * -0.18, y: cy + size * 0.32), control: CGPoint(x: cx + size * -0.02, y: cy))
                path.addQuadCurve(to: CGPoint(x: cx + size * 0.46, y: cy), control: CGPoint(x: cx + size * 0.14, y: cy + size * 0.22))
                path.closeSubpath()
            }.fill(skin).frame(width: size, height: size * 0.72)
            ForEach(0..<3) { index in
                Circle().fill(fin.opacity(0.6)).frame(width: size * 0.07).offset(x: CGFloat(index) * size * 0.12 - size * 0.1, y: CGFloat(index % 2) * size * 0.06 - size * 0.03)
            }
            Circle().fill(dark).frame(width: size * 0.06).offset(x: size * 0.26, y: -size * 0.07)
            Circle().fill(dark).frame(width: size * 0.06).offset(x: size * 0.26, y: size * 0.07)
        }
    }
}

/// 鱼塘场景：水纹、随等级长大的主鱼、常用键小鱼、星光，以及随等级解锁的生态。
struct PondScene: View {
    let light: Bool
    let stage: Int
    var companions: [CGFloat] = []
    /// 不可见时暂停；`--check` 或系统减少动态时保持静帧。
    var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var still: Bool { paused || reduced || CommandLine.arguments.contains("--check") }
    private let companionColors: [(Int, Int)] = [(0x9EF6D7, 0x62BDD9), (0xFFBF8E, 0xF08A5B), (0x91B6FF, 0x62BDD9)]

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            let scale = min(width / 118, height / 72)
            TimelineView(.animation(minimumInterval: 1/12, paused: still)) { tick in
                let phase = still ? 0 : tick.date.timeIntervalSinceReferenceDate * .pi / 3
                ZStack {
                    if stage >= 7 { galaxy(width: width, height: height, scale: scale, phase: phase) }
                    if stage >= 6 { moon(scale: scale).offset(x: width * 0.36, y: -height * 0.28) }
                    if stage >= 2 {
                        seaweed(scale: scale, phase: phase).offset(x: -width * 0.44, y: height * 0.5 - 20 * scale)
                        seaweed(scale: scale, phase: phase + 1).offset(x: width * 0.44, y: height * 0.5 - 20 * scale)
                    }
                    ForEach(0..<6) { index in
                        Art.current.resizable().frame(width: 118 * scale, height: 34 * scale)
                            .offset(x: 3 * scale * CGFloat(sin(phase * 0.3)), y: CGFloat(index * 4 - 9) * scale)
                    }
                    ForEach(companions.indices, id: \.self) { index in
                        let colors = companionColors[index % companionColors.count]
                        FishGlyph(kind: .fish, skin: Color(hex: colors.0), fin: Color(hex: colors.1), size: companions[index] * scale)
                            .offset(x: -width * 0.30 + CGFloat(index) * 6 * scale + 4 * scale * CGFloat(sin(phase * 1.3 + Double(index))),
                                    y: (CGFloat(index % 2) * 2 - 1) * 15 * scale)
                    }
                    Art.fish.resizable().scaledToFit().frame(width: CGFloat(48 + stage * 6) * scale)
                        .offset(x: 2 * scale * CGFloat(sin(phase)))
                    if stage >= 4 { bubbles(width: width, height: height, scale: scale, phase: phase) }
                    if stage >= 3 { coral(scale: scale).offset(x: -width * 0.30, y: height * 0.36) }
                    if stage >= 5 { starfish(size: 6 * scale, color: Color(hex: light ? 0xED905E : 0xFFBF8E)).offset(x: width * 0.30, y: height * 0.34) }
                    ForEach(0..<3) { index in
                        Image(systemName: "sparkle").font(.system(size: [10, 8, 6][index] * scale))
                            .foregroundColor(Color(hex: light ? 0xED905E : 0xFFBF8E))
                            .opacity(0.76 - 0.24 * Double(cos(phase * 0.75 + [0, 3, 1.5][index] * .pi / 4)))
                            .offset(x: [-39, 38, -26][index] * scale, y: [-23, 16, 24][index] * scale)
                    }
                }
                .frame(width: width, height: height)
                .position(x: width / 2, y: height / 2)
            }
        }
        .accessibilityHidden(true)
    }

    private func seaweed(scale: CGFloat, phase: Double) -> some View {
        let canvas = CGSize(width: 20 * scale, height: 44 * scale)
        return Path { path in
            for strand in 0..<3 {
                let base = CGFloat(strand) * 5 * scale + 3 * scale
                let tall = (30 + CGFloat(strand) * 6) * scale
                let sway = CGFloat(3 * sin(phase * 0.5 + Double(strand))) * scale
                path.move(to: CGPoint(x: base, y: canvas.height))
                path.addQuadCurve(to: CGPoint(x: base + sway, y: canvas.height - tall), control: CGPoint(x: base - 6 * scale, y: canvas.height - tall * 0.5))
            }
        }
        .stroke(Color(hex: light ? 0x2E9C86 : 0x4BD2B8).opacity(0.7), style: StrokeStyle(lineWidth: 2.2 * scale, lineCap: .round))
        .frame(width: canvas.width, height: canvas.height)
    }

    private func coral(scale: CGFloat) -> some View {
        ZStack {
            ForEach(0..<4) { index in
                Circle().fill(Color(hex: light ? 0xED905E : 0xFFBF8E).opacity(0.75))
                    .frame(width: (7 - CGFloat(index % 2) * 2) * scale)
                    .offset(x: CGFloat(index - 2) * 5 * scale, y: CGFloat(index % 2) * -5 * scale)
            }
            Capsule().fill(Color(hex: light ? 0xE07A4F : 0xF0A070).opacity(0.8)).frame(width: 3 * scale, height: 13 * scale).offset(y: -3 * scale)
        }
    }

    private func bubbles(width: CGFloat, height: CGFloat, scale: CGFloat, phase: Double) -> some View {
        ForEach(0..<4) { index in
            let progress = CGFloat((phase * 0.12 + Double(index) * 0.25).truncatingRemainder(dividingBy: 1))
            Circle().stroke(Color.white.opacity(0.55), lineWidth: max(0.6, 1 * scale))
                .frame(width: (3 + CGFloat(index % 2) * 2) * scale)
                .offset(x: width * 0.24 + CGFloat(index) * 3 * scale + 2 * scale * CGFloat(sin(phase + Double(index))), y: height * 0.08 - progress * height * 0.6)
                .opacity(Double(1 - progress) * 0.9)
        }
    }

    private func moon(scale: CGFloat) -> some View {
        ZStack {
            Circle().fill(Color(hex: light ? 0xF7D77A : 0xF6F7FF).opacity(0.85)).frame(width: 18 * scale)
            Circle().fill(Color(hex: light ? 0xF7F9FC : 0x121A32)).frame(width: 15 * scale).offset(x: 6 * scale, y: -3 * scale)
        }
    }

    private let galaxyX: [CGFloat] = [-0.4, -0.2, 0.1, 0.25, 0.42, -0.05]
    private let galaxyY: [CGFloat] = [-0.3, 0.25, -0.35, -0.1, 0.3, 0.36]

    private func galaxy(width: CGFloat, height: CGFloat, scale: CGFloat, phase: Double) -> some View {
        ForEach(0..<6) { index in
            Image(systemName: "sparkle").font(.system(size: [7, 5, 6, 4, 5, 6][index] * scale))
                .foregroundColor(Color(hex: 0xB1BDDC))
                .opacity(0.5 + 0.4 * Double(sin(phase * 0.6 + Double(index) * 1.1)))
                .offset(x: galaxyX[index] * width, y: galaxyY[index] * height)
        }
    }

    private func starfish(size: CGFloat, color: Color) -> some View {
        var path = Path()
        let points: [CGPoint] = (0..<10).map { point in
            let radius: CGFloat = point % 2 == 0 ? size : size * 0.45
            let angle: Double = Double(point) * Double.pi / 5 - Double.pi / 2
            return CGPoint(x: size + CGFloat(cos(angle)) * radius, y: size + CGFloat(sin(angle)) * radius)
        }
        path.move(to: points[0])
        for point in points.dropFirst() { path.addLine(to: point) }
        path.closeSubpath()
        return path.fill(color).frame(width: size * 2, height: size * 2)
    }
}

/// 桌面上的独立小鱼缸，复用鱼塘场景。
struct AquariumView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var pond: Pond

    private var companions: [CGFloat] {
        let today = pond.log.data(for: .today)
        let peak = max(1, today.counts.values.max() ?? 1)
        return today.counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(3).map {
            12 + 14 * CGFloat($0.value) / CGFloat(peak)
        }
    }

    var body: some View {
        let today = pond.log.data(for: .today)
        VStack(spacing: 2) {
            HStack(spacing: 5) {
                Circle().fill(pond.enabled ? model.mint : model.muted).frame(width: 4, height: 4)
                Text("菜鱼鱼缸").font(.system(size: 10.5, weight: .medium)).foregroundColor(model.muted)
                Spacer()
                Text("Lv.\(pond.log.stage + 1) · \(PondLog.titles[pond.log.stage])").font(.system(size: 10.5, weight: .semibold)).foregroundColor(model.mint).lineLimit(1)
            }
            PondScene(light: model.light, stage: pond.log.stage, companions: companions, paused: model.aquariumOccluded)
            HStack {
                Text("今日 \(today.total) 次").monospacedDigit()
                Spacer()
                Text("\(pond.log.zone) · \(pond.enabled ? "统计中" : "已暂停")")
            }.font(.system(size: 10)).foregroundColor(model.muted)
        }
        .padding(14).frame(width: 356, height: 206)
        .background {
            ZStack {
                LinearGradient(colors: [model.surface.opacity(0.97), model.background.opacity(0.96)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [model.sky.opacity(model.light ? 0.15 : 0.18), .clear], center: .top, startRadius: 8, endRadius: 190)
                RadialGradient(colors: [model.mint.opacity(model.light ? 0.12 : 0.15), .clear], center: .bottomLeading, startRadius: 8, endRadius: 170)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(model.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(model.light ? 0.08 : 0.28), radius: 14, x: 0, y: 6)
        .foregroundColor(model.ink)
        .environment(\.colorScheme, model.light ? .light : .dark)
        .allowsHitTesting(false)
    }
}
