import SwiftUI

/// 「星海」的小鱼角色。统一笔触与光源，不同生物用独立轮廓，不依赖图片或系统 emoji。
struct FishGlyph: View {
    enum Kind { case fish, swordfish, dolphin, angler, whale, jelly, octopus, ray, turtle, seahorse, puffer }

    let kind: Kind
    let skin: Color
    let fin: Color
    let size: CGFloat
    var spots = false
    var phase: Double = 0

    var body: some View {
        Canvas { context, extent in
            var ink = context
            ink.scaleBy(x: extent.width / 120, y: extent.height / 84)
            switch kind {
            case .jelly, .octopus: softBody(ink)
            case .ray: ray(ink)
            case .turtle: turtle(ink)
            case .seahorse: seahorse(ink)
            case .puffer: puffer(ink)
            default: swimmer(ink)
            }
        }
        .frame(width: size, height: size * 0.70)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private let deep = Color(hex: 0x14284A)
    private let warm = Color(hex: 0xFFCC98)
    private let pearl = Color(hex: 0xE7FDFC)

    /// First point, followed by cubic segments. Coordinates are shared at small and large sizes.
    private func curve(_ values: [CGFloat], closed: Bool = true) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: values[0], y: values[1]))
        for i in stride(from: 2, to: values.count, by: 6) {
            path.addCurve(to: CGPoint(x: values[i+4], y: values[i+5]),
                          control1: CGPoint(x: values[i], y: values[i+1]),
                          control2: CGPoint(x: values[i+2], y: values[i+3]))
        }
        if closed { path.closeSubpath() }
        return path
    }

    private func plate(_ ink: GraphicsContext, _ path: Path, finned: Bool = false) {
        let colors = finned ? [pearl.opacity(0.83), fin, deep.opacity(0.83)] : [pearl, skin, fin, deep]
        ink.fill(path, with: .linearGradient(.init(colors: colors), startPoint: .init(x: 70, y: 15), endPoint: .init(x: 69, y: 71)))
        ink.stroke(path, with: .color(pearl.opacity(finned ? 0.38 : 0.50)),
                   style: .init(lineWidth: 0.65, lineCap: .round, lineJoin: .round))
    }

    private func dot(_ ink: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
        ink.fill(Path(ellipseIn: CGRect(x: x-radius, y: y-radius, width: 2*radius, height: 2*radius)), with: .color(color))
    }

    private func line(_ ink: GraphicsContext, _ values: [CGFloat], color: Color = .white, width: CGFloat = 0.8) {
        ink.stroke(curve(values, closed: false), with: .color(color),
                   style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func eye(_ ink: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat = 6) {
        dot(ink, x, y, r + 0.8, deep.opacity(0.7))
        dot(ink, x, y, r, pearl)
        dot(ink, x+0.8, y+0.5, r*0.83, fin)
        dot(ink, x+1.1, y+0.1, r*0.64, deep)
        dot(ink, x+2.1, y-1.8, r*0.29, .white)
        dot(ink, x-1.1, y+2.4, r*0.12, .white.opacity(0.72))
    }

    private func star(_ ink: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        let points = [(x,y-r), (x+r*0.20,y-r*0.20), (x+r,y), (x+r*0.2,y+r*0.20),
                      (x,y+r), (x-r*0.20,y+r*0.20), (x-r,y), (x-r*0.20,y-r*0.20)]
        var path = Path()
        path.move(to: CGPoint(x: points[0].0, y: points[0].1))
        for (x,y) in points.dropFirst() { path.addLine(to: CGPoint(x: x, y: y)) }
        path.closeSubpath()
        ink.fill(path, with: .color(warm))
    }

    private func swimmer(_ context: GraphicsContext) {
        let whale = kind == .whale
        let dolphin = kind == .dolphin
        let dart = kind == .swordfish
        var ink = context
        ink.translateBy(x: 59, y: 44)
        ink.rotate(by: .degrees(-14))
        ink.translateBy(x: -59, y: -44)
        let flex = CGFloat(sin(phase)) * 2
        let tail = curve([41,44, 26,45,17,34,9,28+flex, 7,43,17,45,22,48,
                          17,51,12,57,10,66+flex, 22,61,33,60,43,51])
        plate(ink, tail, finned: true)
        line(ink, [13,34, 20,42,25,47,36,47, 27,50,23,54,15,61], color: pearl.opacity(0.63))
        let dorsal = curve(whale || dolphin
            ? [49,35, 54,29,54,18,62,14, 63,24,69,27,76,33, 68,39,60,38,49,35]
            : [38,42, 48,35,54,19,53,14, 63,15,64,21,66,23,
               76,19,80,24,83,27, 70,30,68,36,60,39, 51,47,46,45,38,42])
        plate(ink, dorsal, finned: true)
        line(ink, [49,38, 57,32,60,24,57,19, 62,27,65,29,72,27], color: pearl.opacity(0.40))

        let body: Path
        if whale {
            body = curve([27,48, 46,48,48,30,67,28, 83,23,108,28,110,39,
                          114,54,99,62,79,62, 57,61,42,57,27,48])
        } else if dolphin || dart {
            body = curve([29,48, 44,35,67,28,85,31, 94,31,100,34,103,38,
                          108,39,115,38,115,42, 111,45,106,46,100,46,
                          84,60,54,60,29,48])
        } else {
            body = curve([29,48, 43,35,60,28,80,29, 96,29,110,35,110,43,
                          110,53,99,60,87,61, 64,65,48,56,29,48])
        }
        plate(ink, body)
        var inside = ink
        inside.clip(to: body)
        let belly = curve([38,50, 55,57,74,57,86,52, 94,49,105,47,112,43,
                           112,55,102,64,85,66, 67,65,51,58,38,50])
        inside.fill(belly, with: .linearGradient(.init(colors: [pearl, skin.opacity(0.30)]),
                                                startPoint: .init(x: 90,y: 56), endPoint: .init(x: 41,y: 61)))
        if !whale && !dolphin {
            for row in 0..<3 {
                for col in 0..<5 {
                    let x = CGFloat(42+col*7+row*3), y = CGFloat(38+row*5)
                    line(inside, [x,y, x+2,y+3,x+4,y+3,x+6,y], color: pearl.opacity(0.32), width: 0.64)
                }
            }
        }
        line(inside, [41,44, 55,34,71,32,85,33], color: .white.opacity(0.52), width: 1.25)
        let nearFin = curve([81,48, 79,57,73,63,59,64, 63,58,63,51,71,49, 75,47,80,47,81,48])
        plate(ink, nearFin, finned: true)
        line(ink, [63,62, 69,57,74,54,77,51], color: pearl.opacity(0.78))
        eye(ink, 94, 39, whale || dart ? 4.5 : 6.4)
        line(ink, [102,48, 104,49,107,48,108,46], color: deep.opacity(0.8), width: 0.95)
        if kind == .angler {
            line(ink, [88,33, 84,15,105,11,105,26], color: fin, width: 2)
            dot(ink, 105, 26, 5.8, warm.opacity(0.27))
            dot(ink, 105, 26, 2.4, warm)
        } else {
            for (i, point) in [(85.0,47.0),(88,50),(91,47)].enumerated() {
                dot(ink, point.0, point.1, i == 0 ? 1.24 : 0.7, warm)
            }
        }
        if spots {
            star(ink, 59, 40, 4)
            star(ink, 51, 47, 2)
            dot(ink, 67, 43, 1.3, warm)
        }
        if whale {
            for i in 0..<3 {
                let x = CGFloat(91+i*4)
                line(inside, [x,54, x-2,57,x-5,59,x-8,61], color: deep.opacity(0.47))
            }
            star(ink, 75, 38, 4.5)
        }
    }

    private func ray(_ ink: GraphicsContext) {
        line(ink, [46,49, 33,49,28,65,10,59, 5,57,8,51,15,53], color: fin, width: 2.1)
        plate(ink, curve([103,37, 88,33,79,20,64,14, 64,29,57,28,36,38,
                          37,45,34,51,25,58, 53,68,70,53,85,51, 98,49,106,43,103,37]))
        line(ink, [41,42, 58,34,66,29,66,18], color: pearl.opacity(0.72), width: 1.2)
        line(ink, [42,53, 63,58,66,43,88,43], color: pearl.opacity(0.55), width: 1.2)
        for (x,y,r) in [(60.0,41.0,3.0),(65,48,2),(69,36,1.8),(50,47,1.8),(76,40,2.3)] { star(ink,x,y,r) }
        eye(ink, 90, 37, 4.1)
        eye(ink, 97, 41, 3.2)
    }

    private func softBody(_ ink: GraphicsContext) {
        let jelly = kind == .jelly
        for i in 0..<(jelly ? 5 : 7) {
            let x = CGFloat(32+i*(jelly ? 14 : 9))
            let dy = CGFloat(sin(phase + Double(i))) * 2
            let tail = x + (x-60) * (jelly ? 0.30 : 0.68)
            line(ink, [x,46, x-9,57,tail-6,60,tail,69+dy, tail+4,76,tail+12,73,tail+11,66+dy],
                 color: i.isMultiple(of: 2) ? skin : fin, width: jelly ? 2.8 : 6)
            if !jelly { dot(ink, tail+3, 70+dy, 1.5, pearl.opacity(0.8)) }
        }
        let head = curve([23,46, 23,24,38,12,62,12, 85,12,99,27,98,44, 90,52,38,54,23,46])
        plate(ink, head)
        line(ink, [32,34, 39,22,50,19,59,19], color: pearl.opacity(0.8), width: 2)
        line(ink, [26,46, 44,39,67,54,94,44], color: pearl.opacity(0.70), width: 1.5)
        eye(ink, 56, 37, 4.9)
        eye(ink, 77, 35, 4.9)
        line(ink, [64,43, 65,47,71,46,72,42], color: deep, width: 1.1)
        star(ink, 41, 30, 2.8)
        star(ink, 82, 23, 3.0)
    }

    private func turtle(_ ink: GraphicsContext) {
        for path in [
            curve([42,44, 19,33,13,26,17,22, 31,17,47,31,52,39]),
            curve([56,46, 71,53,79,69,71,73, 60,72,54,62,49,51]),
            curve([39,42, 21,47,11,56,14,62, 29,63,40,54,47,48]),
            curve([59,35, 55,22,60,16,74,16, 80,18,81,24,73,34])
        ] { plate(ink, path, finned: true) }
        plate(ink, curve([69,34, 78,21,93,22,101,27, 110,35,101,44,88,43, 78,44,73,40,69,34]))
        let shell = curve([27,40, 31,24,52,21,70,26, 88,31,84,46,69,55, 48,64,28,55,27,40])
        plate(ink, shell)
        for (x, y) in [(41.0,35.0),(54,32),(66,40),(50,44),(40,49),(61,50)] {
            let shape = Path(roundedRect: CGRect(x: x-5,y: y-3.4,width: 10,height: 6.8), cornerRadius: 2)
            ink.stroke(shape, with: .color(pearl.opacity(0.64)), lineWidth: 0.8)
        }
        eye(ink, 94, 30, 4.6)
        line(ink, [98,37, 100,38,102,36,103,35], color: deep)
    }

    private func seahorse(_ ink: GraphicsContext) {
        let form = curve([65,18, 71,8,81,11,83,20, 97,24,102,29,103,34,
                          97,39,86,31,81,32, 73,36,84,43,77,53,
                          73,64,59,66,58,73, 57,79,71,76,68,70,
                          78,72,74,83,60,82, 47,81,47,70,52,64,
                          58,56,66,56,60,46, 51,35,58,24,65,18])
        plate(ink, curve([63,39, 55,30,48,31,42,34, 43,43,47,52,61,48]), finned: true)
        plate(ink, form)
        for i in 0..<5 {
            let dy = CGFloat(i*4)
            line(ink, [64,38+dy, 68,41+dy,72,42+dy,77,41+dy], color: pearl.opacity(0.55))
        }
        eye(ink, 79, 24, 5.1)
        star(ink, 67, 30, 3)
        dot(ink, 96, 32, 1.4, warm)
    }

    private func puffer(_ ink: GraphicsContext) {
        plate(ink, curve([37,43, 24,38,16,31,14,32, 18,43,18,47,13,56, 22,57,29,50,37,48]), finned: true)
        var spines = Path()
        for i in 0..<32 {
            let angle = Double(i) * .pi / 16
            let factor = i.isMultiple(of: 2) ? 1.11 : 0.91
            let p = CGPoint(x: 67 + cos(angle)*34*factor, y: 43 + sin(angle)*25*factor)
            if i == 0 { spines.move(to: p) } else { spines.addLine(to: p) }
        }
        spines.closeSubpath()
        plate(ink, spines, finned: true)
        plate(ink, Path(ellipseIn: CGRect(x: 34,y: 18,width: 65,height: 51)))
        for (x,y) in [(49.0,36.0),(56,30),(60,40),(70,30),(45,49),(56,52),(69,51),(76,44)] {
            dot(ink,x,y,1.55,pearl.opacity(0.71))
        }
        eye(ink, 84, 35, 6.3)
        dot(ink, 95, 46, 2.2, deep)
        dot(ink, 88, 47, 1.65, warm)
        star(ink, 58, 47, 4)
    }
}
