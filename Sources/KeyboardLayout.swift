import Carbon
import Foundation

/// ANSI US 紧凑参考布局。使用 SDK 的物理键码，Windows 只改变布局与图例，不转换记录。
enum KeyboardLayout {
    struct Key {
        let code: Int
        let units: CGFloat
        let label: String
        let lower: Companion?

        struct Companion {
            let code: Int
            let label: String
        }

        init(code: Int, units: CGFloat, label: String, lower: Companion? = nil) {
            self.code = code
            self.units = units
            self.label = label
            self.lower = lower
        }
    }

    struct Position: Identifiable {
        enum Band { case full, upper, lower }

        let code: Int
        let label: String
        let row: Int
        let start: CGFloat
        let units: CGFloat
        let band: Band

        var id: Int { code }
        var centerX: CGFloat { start + units / 2 }

        func distance(toX x: CGFloat) -> CGFloat { max(0, start - x, x - start - units) }
    }

    enum Direction { case left, right, up, down }

    static let widthInUnits: CGFloat = 15
    static let defaultCode = kVK_ANSI_A
    private static let rowHeight: CGFloat = 28
    private static let rowGap: CGFloat = 3
    private static let columnGap: CGFloat = 2
    private static let edge: CGFloat = 4
    private static let minimumPitch: CGFloat = 22
    static let minimumWidth = widthInUnits * minimumPitch + 2 * edge - columnGap

    private static let mac = Diagram(rows: makeRows(windows: false))
    private static let win = Diagram(rows: makeRows(windows: true))

    /// 每个元素仍占一个横向槽；方向双槽的下半键由 `Key.lower` 表示。
    static func rows(windows: Bool) -> [[Key]] { diagram(windows: windows).rows }
    static func diagram(windows: Bool) -> Diagram { windows ? win : mac }

    private static func key(_ code: Int, _ label: String, _ units: CGFloat = 1) -> Key {
        Key(code: code, units: units, label: label)
    }

    private static func makeRows(windows: Bool) -> [[Key]] {
        let arrows = [
            key(kVK_LeftArrow, "←"),
            Key(code: kVK_UpArrow, units: 1, label: "↑", lower: .init(code: kVK_DownArrow, label: "↓")),
            key(kVK_RightArrow, "→"),
        ]
        let bottom = windows ? [
            key(kVK_Control, "Ctrl", 1.25), key(kVK_Command, "左Win", 1.25), key(kVK_Option, "Alt", 1.25),
            key(kVK_Space, "空格", 4.75), key(kVK_RightOption, "Alt", 1.25), key(kVK_RightCommand, "右Win", 1.25),
            key(kVK_RightControl, "Ctrl", 1),
        ] : [
            key(kVK_Function, "Fn"), key(kVK_Control, "⌃"), key(kVK_Option, "⌥", 1.25), key(kVK_Command, "左⌘", 1.25),
            key(kVK_Space, "空格", 5), key(kVK_RightCommand, "右⌘", 1.25), key(kVK_RightOption, "⌥", 1.25),
        ]
        let shift = windows ? "Shift" : "⇧"
        return [
            [key(kVK_Escape, "Esc"), key(kVK_F1, "F1"), key(kVK_F2, "F2"), key(kVK_F3, "F3"), key(kVK_F4, "F4"),
             key(kVK_F5, "F5"), key(kVK_F6, "F6"), key(kVK_F7, "F7"), key(kVK_F8, "F8"), key(kVK_F9, "F9"),
             key(kVK_F10, "F10"), key(kVK_F11, "F11"), key(kVK_F12, "F12")],
            [key(kVK_ANSI_Grave, "`"), key(kVK_ANSI_1, "1"), key(kVK_ANSI_2, "2"), key(kVK_ANSI_3, "3"),
             key(kVK_ANSI_4, "4"), key(kVK_ANSI_5, "5"), key(kVK_ANSI_6, "6"), key(kVK_ANSI_7, "7"),
             key(kVK_ANSI_8, "8"), key(kVK_ANSI_9, "9"), key(kVK_ANSI_0, "0"), key(kVK_ANSI_Minus, "-"),
             key(kVK_ANSI_Equal, "="), key(kVK_Delete, windows ? "退格" : "删除", 2)],
            [key(kVK_Tab, "Tab", 1.5), key(kVK_ANSI_Q, "Q"), key(kVK_ANSI_W, "W"), key(kVK_ANSI_E, "E"),
             key(kVK_ANSI_R, "R"), key(kVK_ANSI_T, "T"), key(kVK_ANSI_Y, "Y"), key(kVK_ANSI_U, "U"),
             key(kVK_ANSI_I, "I"), key(kVK_ANSI_O, "O"), key(kVK_ANSI_P, "P"), key(kVK_ANSI_LeftBracket, "["),
             key(kVK_ANSI_RightBracket, "]"), key(kVK_ANSI_Backslash, "\\", 1.5)],
            [key(kVK_CapsLock, "Caps", 1.75), key(kVK_ANSI_A, "A"), key(kVK_ANSI_S, "S"), key(kVK_ANSI_D, "D"),
             key(kVK_ANSI_F, "F"), key(kVK_ANSI_G, "G"), key(kVK_ANSI_H, "H"), key(kVK_ANSI_J, "J"),
             key(kVK_ANSI_K, "K"), key(kVK_ANSI_L, "L"), key(kVK_ANSI_Semicolon, ";"), key(kVK_ANSI_Quote, "'"),
             key(kVK_Return, "回车", 2.25)],
            [key(kVK_Shift, shift, 2.25), key(kVK_ANSI_Z, "Z"), key(kVK_ANSI_X, "X"), key(kVK_ANSI_C, "C"),
             key(kVK_ANSI_V, "V"), key(kVK_ANSI_B, "B"), key(kVK_ANSI_N, "N"), key(kVK_ANSI_M, "M"),
             key(kVK_ANSI_Comma, ","), key(kVK_ANSI_Period, "."), key(kVK_ANSI_Slash, "/"), key(kVK_RightShift, shift, 2.75)],
            bottom + arrows,
        ]
    }

    struct Diagram {
        let rows: [[Key]]
        let positions: [Position]
        private let index: [Int: Position]

        fileprivate init(rows: [[Key]]) {
            self.rows = rows
            var positions: [Position] = []
            for (row, keys) in rows.enumerated() {
                var x: CGFloat = 0
                for key in keys {
                    positions.append(Position(code: key.code, label: key.label, row: row, start: x,
                                              units: key.units, band: key.lower == nil ? .full : .upper))
                    if let lower = key.lower {
                        positions.append(Position(code: lower.code, label: lower.label, row: row,
                                                  start: x, units: key.units, band: .lower))
                    }
                    x += key.units
                }
            }
            self.positions = positions
            index = Dictionary(uniqueKeysWithValues: positions.map { ($0.code, $0) })
        }

        var codes: Set<Int> { Set(index.keys) }
        var height: CGFloat { CGFloat(rows.count) * (rowHeight + rowGap) - rowGap + 2 * edge }
        func position(for code: Int) -> Position? { index[code] }

        func contentWidth(for viewport: CGFloat) -> CGFloat { max(minimumWidth, viewport) }

        func frame(for position: Position, width: CGFloat) -> CGRect {
            let pitch = (contentWidth(for: width) - 2 * edge + columnGap) / widthInUnits
            let half = (rowHeight - columnGap) / 2
            let top = edge + CGFloat(position.row) * (rowHeight + rowGap)
            return CGRect(x: edge + position.start * pitch,
                          y: top + (position.band == .lower ? half + columnGap : 0),
                          width: position.units * pitch - columnGap, height: position.band == .full ? rowHeight : half)
        }

        /// 同行取相邻列；跨行优先取覆盖当前横坐标的键。双槽优先互访，不绕行。
        func neighbor(from code: Int, toward direction: Direction) -> Int? {
            guard let source = position(for: code) else { return nil }
            switch direction {
            case .left, .right:
                return positions.filter {
                    $0.row == source.row && (direction == .left ? $0.start < source.start : $0.start > source.start)
                }.min { a, b in
                    let da = abs(a.centerX - source.centerX), db = abs(b.centerX - source.centerX)
                    if da != db { return da < db }
                    return a.band == .upper && b.band == .lower
                }?.code
            case .up, .down:
                if source.band == (direction == .up ? .lower : .upper), let companion = positions.first(where: {
                    $0.row == source.row && $0.start == source.start && $0.code != code
                }) { return companion.code }

                let targetRow = source.row + (direction == .up ? -1 : 1)
                return positions.filter { $0.row == targetRow }.min { a, b in
                    let da = a.distance(toX: source.centerX), db = b.distance(toX: source.centerX)
                    if da != db { return da < db }
                    let ca = abs(a.centerX - source.centerX), cb = abs(b.centerX - source.centerX)
                    if ca != cb { return ca < cb }
                    return a.band == (direction == .up ? .lower : .upper) && a.band != b.band
                }?.code
            }
        }
    }

    /// Diagnostics 只需调用此入口；不接触 Pond、偏好设置或磁盘记录。
    static func check() {
        for windows in [false, true] {
            let layout = diagram(windows: windows)
            let rows = layout.rows
            precondition(rows[0].reduce(0) { $0 + $1.units } == 13)
            precondition(rows.dropFirst().allSatisfy { $0.reduce(0) { $0 + $1.units } == widthInUnits })
            precondition(rows[1].map(\.code) == [50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24, 51])
            precondition(rows[1].dropFirst().dropLast().map(\.label).joined() == "1234567890-=")
            precondition(rows[2].map(\.code) == [48, 12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33, 30, 42])
            precondition(rows[2].dropFirst().prefix(10).map(\.label).joined() == "QWERTYUIOP")
            precondition(rows[3].map(\.code) == [57, 0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39, 36])
            precondition(rows[3].dropFirst().prefix(11).map(\.label).joined() == "ASDFGHJKL;'")
            precondition(rows[4].map(\.code) == [56, 6, 7, 8, 9, 11, 45, 46, 43, 47, 44, 60])
            precondition(rows[4].dropFirst().dropLast().map(\.label).joined() == "ZXCVBNM,./")
            precondition(rows[5].map(\.code) == (windows
                ? [59, 55, 58, 49, 61, 54, 62, 123, 126, 124]
                : [63, 59, 58, 55, 49, 54, 61, 123, 126, 124]))
            precondition(layout.codes.count == layout.positions.count && layout.codes.count == 77)
            precondition(layout.position(for: 55)!.centerX < layout.position(for: 49)!.centerX)
            precondition(layout.position(for: 54)!.centerX > layout.position(for: 49)!.centerX)
            precondition(layout.position(for: 55)?.label == (windows ? "左Win" : "左⌘"))
            precondition(layout.position(for: 54)?.label == (windows ? "右Win" : "右⌘"))

            let up = layout.position(for: 126)!, down = layout.position(for: 125)!
            precondition(up.band == .upper && down.band == .lower && up.start == down.start)
            precondition(layout.position(for: 123)!.start + 1 == up.start && layout.position(for: 124)!.start - 1 == up.start)
            precondition(layout.neighbor(from: 126, toward: .down) == 125)
            precondition(layout.neighbor(from: 125, toward: .up) == 126)
            precondition(layout.neighbor(from: 125, toward: .right) == 124)
            precondition(layout.neighbor(from: 126, toward: .left) == 123)
            precondition(layout.neighbor(from: 123, toward: .right) == 126)
            precondition(layout.neighbor(from: 60, toward: .down) == 126)
            precondition(layout.neighbor(from: 125, toward: .down) == nil)
            precondition(layout.neighbor(from: 124, toward: .right) == nil)
            precondition(layout.neighbor(from: defaultCode, toward: .up) == 12)
            precondition(layout.neighbor(from: defaultCode, toward: .right) == 1)
            precondition(layout.neighbor(from: 53, toward: .up) == nil)
            precondition(layout.neighbor(from: 999, toward: .left) == nil)

            for width: CGFloat in [170, minimumWidth, 352, 600] {
                let content = layout.contentWidth(for: width)
                let frames = layout.positions.map { layout.frame(for: $0, width: content) }
                precondition(content >= width && (content > width) == (width < minimumWidth))
                for (i, rect) in frames.enumerated() {
                    precondition(rect.minX >= 0 && rect.maxX <= content && rect.width >= 20 && rect.maxY <= layout.height)
                    precondition(frames.dropFirst(i + 1).allSatisfy { !$0.intersects(rect) })
                }
                precondition(layout.frame(for: up, width: content).maxY < layout.frame(for: down, width: content).minY)
            }
        }
        PondHeatmapSnapshot.check()
    }
}

/// 输入为同一时间范围的逐键计数。布局外的正数参与总量、占比、全局排行，
/// 但不改变实际键帽的色阶上限；这两个峰值的含义在 UI 里分别标明。
struct PondHeatmapSnapshot {
    struct RankedKey: Identifiable {
        let code: Int
        let count: Int
        let rank: Int
        let isOnLayout: Bool
        var id: Int { code }
    }

    enum Activity: Equatable { case zero, active, peak(tied: Bool) }

    let layout: KeyboardLayout.Diagram
    let total: Int
    let covered: Int
    let outsideKeyCount: Int
    let outsidePresses: Int
    let layoutPeak: Int
    let layoutPeakCodes: [Int]
    let ranking: [RankedKey]
    let peakCodes: [Int]
    private let counts: [Int: Int]

    init(counts: [Int: Int], windows: Bool) {
        let layout = KeyboardLayout.diagram(windows: windows)
        let positive = counts.filter { $0.value > 0 }
        let ordered = positive.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        var rank = 0
        var previous = 0
        let ranking = ordered.enumerated().map { index, item in
            if item.value != previous { rank = index + 1; previous = item.value }
            return RankedKey(code: item.key, count: item.value, rank: rank, isOnLayout: layout.position(for: item.key) != nil)
        }
        let onLayout = ranking.filter(\.isOnLayout)
        let outside = ranking.filter { !$0.isOnLayout }
        let layoutPeak = onLayout.first?.count ?? 0

        self.layout = layout
        self.counts = positive
        self.ranking = ranking
        self.layoutPeak = layoutPeak
        total = positive.values.reduce(0, +)
        covered = onLayout.count
        outsideKeyCount = outside.count
        outsidePresses = outside.reduce(0) { $0 + $1.count }
        layoutPeakCodes = onLayout.prefix { $0.count == layoutPeak }.map(\.code)
        peakCodes = ranking.prefix { $0.rank == 1 }.map(\.code)
    }

    var layoutKeyCount: Int { layout.positions.count }
    var peak: Int { ranking.first?.count ?? 0 }
    func count(for code: Int) -> Int { counts[code, default: 0] }
    func share(for code: Int) -> Decimal? { total > 0 ? Decimal(count(for: code)) / Decimal(total) : nil }

    /// 不在并列组中间截断首屏排行。
    func leadingRanks(_ limit: Int) -> ArraySlice<RankedKey> {
        guard let cutoff = ranking.prefix(max(0, limit)).last?.rank else { return ranking.prefix(0) }
        return ranking.prefix { $0.rank <= cutoff }
    }

    func activity(for code: Int) -> Activity {
        let count = count(for: code)
        if count == 0 { return .zero }
        return count == peak ? .peak(tied: peakCodes.count > 1) : .active
    }

    /// 色阶 0 是零次，1...4 表示布局内相对次数，5 是布局内峰值（可并列）。
    func heatLevel(for code: Int) -> Int? {
        guard layout.position(for: code) != nil else { return nil }
        let count = count(for: code)
        if count == 0 { return 0 }
        if count == layoutPeak { return 5 }
        let fraction = (Double(count) / Double(layoutPeak)).squareRoot()
        return min(4, max(1, Int(ceil(4 * fraction))))
    }

    fileprivate static func check() {
        let empty = Self(counts: [:], windows: false)
        precondition(empty.total == 0 && empty.peak == 0 && empty.layoutPeak == 0)
        precondition(empty.ranking.isEmpty && empty.peakCodes.isEmpty && empty.layoutPeakCodes.isEmpty)
        precondition(empty.covered == 0 && empty.outsideKeyCount == 0 && empty.share(for: 0) == nil)
        precondition(empty.activity(for: 0) == .zero && empty.heatLevel(for: 0) == 0)

        let zero = Self(counts: [0: 0, 999: 0], windows: true)
        precondition(zero.ranking.isEmpty && zero.covered == 0 && zero.outsideKeyCount == 0)
        let counts = [54: 3, 55: 1, 62: 1, 63: 1, 125: 1, 126: 0, 82: 3, 999: 6]
        for windows in [false, true] {
            let sample = Self(counts: counts, windows: windows)
            let omitted = windows ? 63 : 62
            precondition(sample.total == 16 && sample.covered == 4 && sample.layoutKeyCount == 77)
            precondition(sample.outsideKeyCount == 3 && sample.outsidePresses == 10)
            precondition(sample.ranking.map(\.code) == [999, 54, 82, 55, 62, 63, 125])
            precondition(sample.ranking.map(\.rank) == [1, 2, 2, 4, 4, 4, 4])
            precondition(sample.leadingRanks(2).map(\.code) == [999, 54, 82])
            precondition(sample.ranking.filter { !$0.isOnLayout }.map(\.code) == [999, 82, omitted])
            precondition(sample.share(for: 54) == Decimal(3) / Decimal(16) && sample.share(for: 126) == 0)
            precondition(sample.heatLevel(for: omitted) == nil && sample.heatLevel(for: 999) == nil)
            precondition(sample.peakCodes == [999] && sample.layoutPeakCodes == [54])
            precondition(sample.heatLevel(for: 54) == 5 && sample.activity(for: 54) == .active)
            precondition(sample.activity(for: 999) == .peak(tied: false) && sample.heatLevel(for: 126) == 0)
        }
        let tied = Self(counts: [125: 3, 126: 3, 999: 3, 55: 1], windows: false)
        precondition(tied.peakCodes == [125, 126, 999] && tied.layoutPeakCodes == [125, 126])
        precondition(tied.activity(for: 125) == .peak(tied: true) && tied.activity(for: 999) == .peak(tied: true))
        precondition(tied.leadingRanks(1).map(\.code) == [125, 126, 999] && tied.leadingRanks(0).isEmpty)
        precondition(tied.heatLevel(for: 125) == 5 && tied.heatLevel(for: 126) == 5)
        let outsideOnly = Self(counts: [999: 1], windows: true)
        precondition(outsideOnly.covered == 0 && outsideOnly.layoutPeak == 0 && outsideOnly.peak == 1)
        precondition(outsideOnly.share(for: 999) == 1 && outsideOnly.share(for: 55) == 0)
    }
}
