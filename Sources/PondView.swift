import SwiftUI

struct PondView: View {
    @ObservedObject var model: Monitor
    @ObservedObject var pond: Pond
    @Binding var tab: Int
    @State private var range = 0
    @State private var details = false
    @State private var confirm = false
    @State private var selectedSpecies: String?
    @State private var reportURL: URL?
    @State private var savedPath = ""
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var log: PondLog { pond.log }
    private var scope: PondLog.Range { [.today, .week, .lifetime][range] }
    private var apricot: Color { Color(hex: model.light ? 0xED905E : 0xFFBF8E) }

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 7) {
                CaiyuSegmented(
                    model: model,
                    options: [("鱼塘", 0), ("热力图", 1), ("成就", 2), ("图鉴", 3), ("报告", 4)],
                    selection: $tab
                )
                Button {
                    if pond.enabled { pond.pause() } else { pond.start() }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: pond.enabled ? "pause.fill" : "play.fill").font(.system(size: 8.5, weight: .semibold))
                        Text(pond.enabled ? "暂停" : "开启统计").font(.system(size: 10.5, weight: .medium))
                    }
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .foregroundColor(model.mint)
                    .background(model.surface.opacity(0.82), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(model.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .keyboardShortcut("k", modifiers: [.command, .shift])
                .help(pond.enabled ? "暂停键盘统计" : "重新开启键盘统计")
                Button { confirm = true } label: {
                    Image(systemName: "trash").font(.system(size: 11, weight: .medium))
                        .foregroundColor(model.coral)
                        .frame(width: 28, height: 28)
                        .background(model.surface.opacity(0.82), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(model.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空鱼塘").help("清空统计并重置等级")
            }
            if tab <= 1 {
                CaiyuSegmented(
                    model: model,
                    options: [("今日", 0), ("近 7 天", 1), ("累计", 2)],
                    selection: $range,
                    compact: true
                )
                .frame(width: 178)
            }
            if pond.needsPermission {
                Button("请允许「输入监控」，再重新开启统计 ↗") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
                }.buttonStyle(.link)
            }
            switch tab {
            case 1: PondHeatmap(model: model, log: log, scope: scope)
            case 2: AchievementList(model: model, log: log)
            case 3: SpeciesGrid(model: model, log: log, selected: $selectedSpecies)
            case 4: report
            default: pondSection
            }
        }
        .onAppear { pond.save(); if tab == 4 { prepareReport() } }
        .onChange(of: tab) { value in if value == 4 { prepareReport() } }
        .alert("清空鱼塘？", isPresented: $confirm) {
            Button("取消", role: .cancel) {}
            Button("清空并暂停", role: .destructive) { pond.reset(); details = false }
        } message: { Text("键位统计、累计经验和解锁记录都会清零，小鱼回到第 1 级。") }
    }

    // MARK: 鱼塘

    private var pondSection: some View {
        let data = log.data(for: scope)
        let ranking = data.counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map(\.key)
        let habits = log.habits(for: scope)
        let peak = data.counts.values.max() ?? 1
        return VStack(spacing: 8) {
            growth(companions: ranking.prefix(3).map { 14 + 16 * CGFloat(data.counts[$0] ?? 0) / CGFloat(peak) })
            HStack(spacing: 8) {
                tile(scope == .today ? "今日敲击" : scope == .week ? "近 7 天" : "累计敲击", "\(data.total)", "次")
                tile("用过的键位", "\(data.counts.count)", "/ \(Pond.names.count)")
                tile("高峰时段", habits.peakHour.map { "\($0) 时" } ?? "—", habits.peakHour.map { "\(data.hours[$0]) 次" } ?? "还没有记录")
            }
            chart(data.hours)
            if ranking.isEmpty {
                Text(pond.enabled ? "敲下第一个键，把鱼苗唤醒吧！" : "每敲一次喂一粒鱼粮，休息不会掉级。")
                    .foregroundColor(model.mint).lineLimit(1)
            } else {
                HStack(spacing: 5) {
                    ForEach(Array(ranking.prefix(3).enumerated()), id: \.offset) { _, code in
                        let count = data.counts[code] ?? 0
                        let size = 14 + 16 * CGFloat(count) / CGFloat(peak)
                        HStack(spacing: 3) {
                            Art.fish.resizable().scaledToFit().frame(width: size).accessibilityHidden(true)
                            Text("\(Pond.name(code)) \(count)").monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
                        }.frame(maxWidth: .infinity)
                    }
                }.frame(height: 24)
            }
            if let news = pond.news.last {
                Label(news, systemImage: "sparkles").font(.caption).foregroundColor(apricot).lineLimit(1)
            } else if let leader = ranking.first {
                Text(leaderReport(leader)).font(.caption).foregroundColor(model.mint).lineLimit(1).minimumScaleFactor(0.8)
            }
            HStack(spacing: 8) {
                Image(systemName: "fish").font(.system(size: 11, weight: .semibold)).foregroundColor(model.mint)
                VStack(alignment: .leading, spacing: 0) {
                    Text("桌面鱼缸").font(.system(size: 11.5, weight: .medium))
                    Text("让小鱼游到桌面上，和水草气泡作伴").font(.system(size: 9.5)).foregroundColor(model.muted)
                }
                Spacer(minLength: 4)
                CaiyuSwitch(model: model, label: "桌面鱼缸", isOn: $model.aquarium)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(model.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(model.hairline, lineWidth: 1))
            Text("只在本机保存键位次数、时段总量与解锁记录，不保存输入内容或顺序。")
                .font(.caption2).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func tile(_ title: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundColor(model.muted)
            Text(value).font(.system(size: 18, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(note).font(.caption2).foregroundColor(model.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .caiyuCard(model, radius: 14, padding: 10, shadow: false)
        .accessibilityElement(children: .combine)
    }

    private func growth(companions: [CGFloat]) -> some View {
        let today = log.data(for: .today).total
        let progress = model.dailyProgress(for: today)
        let reached = today >= model.dailyGoal
        return HStack(spacing: 8) {
            PondScene(light: model.light, stage: log.stage, companions: companions, paused: !model.popoverVisible).frame(width: 126, height: 82)
            VStack(alignment: .leading, spacing: 5) {
                Text("Lv.\(log.stage + 1)  \(PondLog.titles[log.stage])").font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Text("海域 · \(log.zone)\(ecologyNote())").font(.caption).foregroundColor(apricot).lineLimit(1).minimumScaleFactor(0.8)
                CaiyuProgress(model: model, value: log.progress, total: 1, height: 5)
                Text(log.next.map { "再敲 \($0 - log.lifetime) 次进化" } ?? "已满级 · 累计 \(log.lifetime) 次")
                    .font(.caption).foregroundColor(model.muted).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                HStack(spacing: 6) {
                    Text("今日目标").font(.system(size: 10, weight: .medium)).foregroundColor(model.muted)
                    CaiyuProgress(model: model, value: Double(today), total: Double(model.dailyGoal), color: reached ? apricot : model.mint, height: 4)
                    Menu {
                        ForEach(Dashboard.dailyGoalOptions, id: \.self) { goal in
                            Button {
                                model.dailyGoal = goal
                            } label: {
                                if goal == model.dailyGoal { Label("\(goal) 次/天", systemImage: "checkmark") } else { Text("\(goal) 次/天") }
                            }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text(reached ? "已达标" : "\(Int((progress * 100).rounded()))%")
                                .font(.system(size: 10, weight: .semibold, design: .rounded)).monospacedDigit()
                            Image(systemName: "chevron.down").font(.system(size: 7, weight: .semibold))
                        }
                        .foregroundColor(reached ? apricot : model.mint)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("每日目标 \(model.dailyGoal) 次 · 点击调整")
                    .accessibilityLabel("每日目标 \(model.dailyGoal) 次，已完成 \(Int((progress * 100).rounded()))%")
                }
                .frame(height: 14)
                Text("今日 \(today) 次 · 连击 \(log.career.streak) 天 · 活跃 \(log.career.activeDays) 天")
                    .font(.caption2).foregroundColor(model.muted).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .caiyuCard(model, radius: 16, padding: 10)
    }

    private func ecologyNote() -> String {
        let unlocked = log.stage >= 7 ? "星海" : log.stage >= 6 ? "月光" : log.stage >= 5 ? "海星" : log.stage >= 4 ? "气泡" : log.stage >= 3 ? "珊瑚" : log.stage >= 2 ? "水草" : ""
        return unlocked.isEmpty ? "" : " · 已解锁\(unlocked)"
    }

    private func leaderReport(_ leader: Int) -> String {
        switch leader {
        case 49: return "空格鱼领游，给每句话留一口氧气。"
        case 36, 76: return "回车鱼领游，翻过一行又一行海浪。"
        case 51, 117: return "橡皮鱼领游，把礁石慢慢磨成珍珠。"
        case 54...62: return "组合键鱼领游，今天走的是快捷航线。"
        case 123...126: return "方向鱼领游，鱼群正在探索新海域。"
        default: return "\(Pond.name(leader)) 鱼领游，整片鱼塘都跟着它的节拍。"
        }
    }

    private func chart(_ hours: [Int]) -> some View {
        let peak = hours.max() ?? 0
        let busiest = hours.firstIndex(of: peak) ?? 0
        return VStack(spacing: 4) {
            HStack {
                Label("敲击频率", systemImage: "waveform.path").font(.subheadline)
                Spacer()
                Text(peak == 0 ? "按小时统计" : "高峰 \(busiest) 时 · \(peak) 次").foregroundColor(model.muted).font(.caption).monospacedDigit()
            }
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(hours.indices, id: \.self) { hour in
                    let count = hours[hour]
                    RoundedRectangle(cornerRadius: 3).fill(count == 0 ? model.muted.opacity(0.3) : count == peak ? apricot : model.mint)
                        .frame(height: count == 0 ? 3 : 5 + 27 * CGFloat(count) / CGFloat(max(1, peak)))
                        .help("\(hour) 时 · \(count) 次").accessibilityLabel("\(hour) 时 \(count) 次")
                }
            }.frame(height: 32, alignment: .bottom)
            HStack { Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("23") }
                .font(.caption2).monospacedDigit().foregroundColor(model.muted)
        }
    }

    // MARK: 报告

    private var report: some View {
        let week = log.data(for: .week)
        let today = log.data(for: .today)
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: Date())).flatMap { log.days[$0] } ?? .init()
        let habits = log.habits(for: .week)
        let style = habits.style
        let unlockedA = log.career.achievements.count
        let unlockedS = log.career.species.count
        let active = log.days.values.filter { $0.total > 0 }.count
        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    tile("今日结算", "\(today.total)", today.total - yesterday.total == 0 ? "与昨天持平" : today.total > yesterday.total ? "较昨天 +\(today.total - yesterday.total)" : "较昨天 \(today.total - yesterday.total)")
                    tile("近 7 天", "\(week.total)", active == 0 ? "还没有记录" : "日均 \(week.total / active) 次")
                    tile("连续打卡", "\(log.career.streak)", "天 · 最长 \(log.career.bestStreak) 天")
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(style.title).font(.system(size: 14, weight: .semibold, design: .rounded))
                    Text(style.detail).font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        tag(habits.chronotype)
                        tag(habits.hand)
                        tag("偏爱\(habits.row)")
                        tag("键位覆盖 \(Int(habits.coverage * 100))%")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .caiyuCard(model, radius: 14, padding: 10, shadow: false)
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(habits.parts) { part in
                        HStack(spacing: 8) {
                            Text(part.name).font(.system(size: 11.5, weight: .medium)).frame(width: 44, alignment: .leading)
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(model.muted.opacity(0.15))
                                    Capsule().fill(Color(hex: model.light ? part.light : part.dark)).frame(width: proxy.size.width * part.share)
                                }
                            }.frame(height: 8)
                            Text("\(part.count) · \(Int(part.share * 100))%").font(.system(size: 10.5)).monospacedDigit().foregroundColor(model.muted).frame(width: 84, alignment: .trailing)
                        }.accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .caiyuCard(model, radius: 14, padding: 10, shadow: false)
                Text("修正率 \(Int(habits.correction))% · 组合键 \(Int(habits.shortcutRate))% · ⇧ 比例 \(Int(habits.shiftRate))%\n成就 \(unlockedA) / \(Achievement.all.count) · 鱼种 \(unlockedS) / \(Species.all.count) · 等级 Lv.\(log.stage + 1) \(PondLog.titles[log.stage])")
                    .font(.system(size: 10.5)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2)
                HStack(spacing: 8) {
                    Button("保存周报图片") { saveReport(week: week, today: today) }
                    if let reportURL {
                        ShareLink(item: reportURL) { Label("分享", systemImage: "square.and.arrow.up") }
                    }
                    Spacer()
                }
                .controlSize(.small)
                if !savedPath.isEmpty {
                    Text("已保存：\(savedPath)").font(.caption).foregroundColor(model.mint).lineLimit(2)
                }
                Text("周报只有汇总数字，不含输入内容；图片生成后保存在桌面。")
                    .font(.system(size: 10)).foregroundColor(model.muted).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2)
            }
        }
        .scrollIndicators(.visible)
    }

    private func tag(_ text: String) -> some View {
        Text(text).font(.caption).padding(.horizontal, 7).padding(.vertical, 3)
            .background(model.mint.opacity(0.14), in: Capsule()).foregroundColor(model.mint)
            .lineLimit(1)
    }

    private func poster(week: PondLog.Day, today: PondLog.Day) -> some View {
        ReportPoster(light: model.light, log: log, week: week, today: today)
    }

    private func prepareReport() {
        guard reportURL == nil else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("caiyu-weekly-report.png")
        do {
            try ReportExport.write(poster(week: log.data(for: .week), today: log.data(for: .today)), to: url)
            reportURL = url
        } catch {
            reportURL = nil
        }
    }

    private func saveReport(week: PondLog.Day, today: PondLog.Day) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/菜鱼周报-\(formatter.string(from: Date())).png")
        do {
            try ReportExport.write(poster(week: week, today: today), to: url)
            savedPath = url.path
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            savedPath = "保存失败：\(error.localizedDescription)"
        }
    }
}

/// 可分享的周报卡片，离线渲染成 PNG。
struct ReportPoster: View {
    let light: Bool
    let log: PondLog
    let week: PondLog.Day
    let today: PondLog.Day

    private var ink: Color { Color(hex: light ? 0x192849 : 0xF6F7FF) }
    private var muted: Color { Color(hex: light ? 0x536887 : 0xB1BDDC) }
    private var mint: Color { Color(hex: light ? 0x096F80 : 0x83EDDA) }
    private var apricot: Color { Color(hex: light ? 0xED905E : 0xFFBF8E) }
    private var surface: Color { Color(hex: light ? 0xFFFEFA : 0x1A2340) }

    var body: some View {
        let habits = log.habits(for: .week)
        let style = habits.style
        let ranking = week.counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(3)
        let active = log.days.values.filter { $0.total > 0 }.count
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Art.fish.resizable().scaledToFit().frame(width: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("菜鱼周报").font(.system(size: 26, weight: .bold))
                    Text(ReportPoster.range).font(.system(size: 13)).foregroundColor(muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text("Lv.\(log.stage + 1)").font(.system(size: 20, weight: .semibold)).foregroundColor(mint)
                    Text(PondLog.titles[log.stage]).font(.system(size: 12)).foregroundColor(muted)
                }
            }
            HStack(spacing: 12) {
                metric("近 7 天敲击", "\(week.total)", "次")
                metric("今日", "\(today.total)", "次")
                metric("日均", active == 0 ? "0" : "\(week.total / active)", "次")
                metric("连续打卡", "\(log.career.streak)", "天")
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("我的键盘习惯").font(.system(size: 15, weight: .semibold))
                Text(style.title).font(.system(size: 22, weight: .bold)).foregroundColor(mint)
                Text(style.detail).font(.system(size: 13)).foregroundColor(muted)
                HStack(spacing: 8) {
                    ForEach([habits.chronotype, habits.hand, "偏爱\(habits.row)", "键位覆盖 \(Int(habits.coverage * 100))%", "修正率 \(Int(habits.correction))%"], id: \.self) { text in
                        Text(text).font(.system(size: 11)).padding(.horizontal, 9).padding(.vertical, 4)
                            .background(surface, in: Capsule()).foregroundColor(ink.opacity(0.8))
                    }
                }
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 18))
            VStack(alignment: .leading, spacing: 10) {
                Text("敲击构成").font(.system(size: 15, weight: .semibold))
                ForEach(habits.parts) { part in
                    HStack(spacing: 10) {
                        Text(part.name).font(.system(size: 12)).frame(width: 44, alignment: .leading)
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(muted.opacity(0.15))
                                Capsule().fill(Color(hex: light ? part.light : part.dark)).frame(width: proxy.size.width * part.share)
                            }
                        }.frame(height: 10)
                        Text("\(part.count) · \(Int(part.share * 100))%").font(.system(size: 12)).monospacedDigit().foregroundColor(muted).frame(width: 96, alignment: .trailing)
                    }
                }
            }
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("最常用").font(.system(size: 15, weight: .semibold))
                    ForEach(Array(ranking.enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 6) {
                            Image(systemName: "circle.fill").font(.system(size: 6)).foregroundColor(apricot)
                            Text("\(Pond.name(item.key)) \(item.value) 次").font(.system(size: 12)).monospacedDigit()
                        }
                    }
                    if ranking.isEmpty { Text("还没有记录").font(.system(size: 12)).foregroundColor(muted) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 6) {
                    Text("鱼塘").font(.system(size: 15, weight: .semibold))
                    Text("成就 \(log.career.achievements.count) / \(Achievement.all.count)").font(.system(size: 12)).monospacedDigit()
                    Text("鱼种 \(log.career.species.count) / \(Species.all.count)").font(.system(size: 12)).monospacedDigit()
                    Text("海域 \(log.zone)").font(.system(size: 12))
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Text("菜鱼小助手 · 本机生成，只含统计数字").font(.system(size: 11)).foregroundColor(muted)
                Spacer()
                Text(ReportPoster.stamp).font(.system(size: 11)).foregroundColor(muted)
            }
        }
        .padding(28)
        .foregroundColor(ink)
        .background(Color(hex: light ? 0xF7F9FC : 0x121A32))
        .environment(\.colorScheme, light ? .light : .dark)
    }

    private func metric(_ title: String, _ value: String, _ unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundColor(muted)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 24, weight: .bold)).monospacedDigit()
                Text(unit).font(.system(size: 11)).foregroundColor(muted)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    private static var range: String {
        let today = Calendar.current.startOfDay(for: Date())
        let start = Calendar.current.date(byAdding: .day, value: -6, to: today)!
        return "\(formatter.string(from: start)) – \(formatter.string(from: today))"
    }

    private static var stamp: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd 生成"
        return formatter.string(from: Date())
    }
}

enum ReportExport {
    static let size = CGSize(width: 560, height: 720)

    static func write(_ view: some View, to url: URL, scale: CGFloat = 2) throws {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        host.layoutSubtreeIfNeeded()
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { throw CocoaError(.fileWriteUnknown) }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url, options: .atomic)
    }
}
