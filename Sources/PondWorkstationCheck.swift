import SwiftUI

enum PondWorkstationCheck {
    @MainActor static func run() {
        checkWeek()
        checkGrowthAndLog()
        checkIsolationAndRoute()
        KeyboardLayout.check()
        PondCollectionCheck.run()
        do { try ReportExport.checkSampleExport() }
        catch { preconditionFailure("Report export check failed: \(error)") }
        print("PASS: calendar, recorded-day reports, backup history, unlocks, route, layout, collections and report PNG")
    }

    private static func day(_ code: Int, hours: [Int: Int], shortcuts: Int = 0) -> PondLog.Day {
        var day = PondLog.Day()
        day.counts = [code: hours.values.reduce(0, +)]
        for (hour, value) in hours { day.hours[hour] = value }
        day.shortcuts = shortcuts
        return day
    }

    private static func checkWeek() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 1, day: 3, hour: 14, minute: 30))!
        let midnight = calendar.startOfDay(for: now)
        func offset(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: midnight)! }
        var log = PondLog()
        log.days = [offset(-7): day(10, hours: [5: 80]), offset(-6): day(54, hours: [0: 1]),
                    offset(-3): day(55, hours: [8: 4]), offset(-1): day(55, hours: [9: 12, 13: 3, 14: 100, 22: 80]),
                    offset(0): day(54, hours: [0: 1, 9: 11, 13: 10, 14: 900], shortcuts: 2),
                    offset(1): day(55, hours: [1: 600])]
        let report = PondWeekSnapshot(log: log, now: now, calendar: calendar)
        precondition(report.entries.count == 7 && report.entries.first?.date == offset(-6) && report.entries.last?.date == midnight)
        precondition(report.entries.map(\.count) == [1, nil, nil, 4, nil, 195, 922])
        precondition(report.week.total == 1122 && report.today.total == 922 && report.recordedDays == 4)
        precondition(report.meanOnRecordedDays == 280 && report.busiest?.date == midnight)
        precondition(report.comparison == .init(completedHours: 14, pairedHours: 2, today: 21, yesterday: 15))
        precondition(report.comparison?.timeLabel == "00:00–14:00" && report.comparison?.difference == 6)
        precondition(report.dateRange == "12月28日 – 1月3日")
        precondition(PondWeekSnapshot(log: log, now: midnight, calendar: calendar).comparison == nil)
        log.days[offset(-1)] = day(55, hours: [23: 99])
        precondition(PondWeekSnapshot(log: log, now: now, calendar: calendar).comparison == nil)
        log.days.removeValue(forKey: offset(-1))
        precondition(PondWeekSnapshot(log: log, now: now, calendar: calendar).comparison == nil)
        precondition(PondWeekSnapshot(log: log, now: offset(1), calendar: calendar).today.total == 600)
        precondition(PondWeekSnapshot(log: log, now: offset(7), calendar: calendar).week.total == 600)
        precondition(PondWeekSnapshot(log: log, now: offset(8), calendar: calendar).week.total == 0)
        precondition(report.week.total == 1122, "Previously captured snapshot changed")

        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let transition = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 14, minute: 30))!
        let start = calendar.startOfDay(for: transition)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: start)!
        log.days = [start: day(0, hours: [9: 20]), yesterday: day(0, hours: [9: 16])]
        let spring = PondWeekSnapshot(log: log, now: transition, calendar: calendar)
        precondition(spring.entries.count == 7 && spring.week.total == 36 && spring.comparison == nil)
        let fallDate = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 14, minute: 30))!
        let fall = calendar.startOfDay(for: fallDate)
        log.days = [fall: day(0, hours: [9: 20]), calendar.date(byAdding: .day, value: -1, to: fall)!: day(0, hours: [9: 16])]
        precondition(PondWeekSnapshot(log: log, now: fallDate, calendar: calendar).comparison == nil)
    }

    private static func checkGrowthAndLog() {
        let date = PondWorkstationPreview.referenceDate
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        var career = PondLog.Career()
        career.lastDay = today

        var log = PondLog()
        log.add(49, at: date)
        let first = Pond.unlockFeedback(log, excludingAchievements: [], excludingSpecies: [])
        precondition(first == ["成就 · 初次敲击", "里程碑 · 首次记录"])
        precondition(Pond.unlockFeedback(log, excludingAchievements: ["first"], excludingSpecies: ["fry"]).isEmpty)
        let decoded = try! JSONDecoder().decode(PondLog.self, from: JSONEncoder().encode(log))
        precondition(decoded.lifetime == log.lifetime && decoded.career.keys == [49: 1])
        precondition(decoded.career.species["fry"] == log.career.species["fry"])
        let legacy = try! JSONDecoder().decode(PondLog.self, from: Data(#"{"lifetime":100,"days":[]}"#.utf8))
        precondition(legacy.stage == 1 && legacy.data(for: .lifetime, now: date).total == 0)
        precondition(log.merged(with: legacy, now: date).data(for: .today, now: date).total == 1)
        for invalid in [#"{"lifetime":-1}"#, #"{"career":{"hours":[2,3]}}"#, #"{"career":{"keys":{"4":-2}}}"#] {
            precondition((try? JSONDecoder().decode(PondLog.self, from: Data(invalid.utf8))) == nil)
        }
        var backup = PondLog()
        career.activeDays = 7
        backup.career = career
        let merged = log.merged(with: backup, now: date)
        precondition(merged.career.lastDay == today && merged.career.activeDays == 7)

        var distribution = PondLog.Day()
        distribution.counts = [55: 21, 54: 2, 36: 2, 49: 3, 51: 1, 999: 4]
        let left = Habits(day: distribution, career: nil)
        precondition(left.left == 21 && left.right == 3 && left.total - left.left - left.right == 9)
        precondition(left.hand == "左区较多" && left.groups["其他"] == 4)
        precondition(abs(left.deleteRate - 100.0 / 33) < 0.001)
        distribution.counts = [0: 2, 54: 21]
        precondition(Habits(day: distribution, career: nil).hand == "右区较多")
        precondition(Pond.keyZone(36) == .both && Pond.keyZone(999) == .both)
        precondition(Pond.keyCategory(24) == "符号" && Pond.keyCategory(27) == "符号")
    }

    private static func checkIsolationAndRoute() {
        let model = Monitor(preview: true)
        let preview = model.pond
        precondition(preview.log.lifetime == 0 && preview.isPreview && !preview.enabled)
        precondition(model.history.isEmpty && !model.recording && model.fan.reading == nil)
        preview.start()
        preview.resume()
        precondition(!preview.enabled && !preview.needsPermission)
        let example = PondLog.workspaceSample(now: PondWorkstationPreview.referenceDate)
        precondition(example.lifetime > 0 && example.days.count == 5 && preview.log.lifetime == 0)
        preview.preview(example)
        precondition(preview.log.lifetime == example.lifetime)
        var routes = 0
        let listener = model.openPond.sink { routes += 1 }
        model.pondTab = 4
        model.pondRange = PondLog.Range.lifetime.rawValue
        model.navigateToPond(todayHeatmap: true)
        precondition(model.page == AppPage.keyboard && model.pondTab == 1 && model.pondRange == PondLog.Range.today.rawValue && routes == 1)
        model.navigateToPond(todayHeatmap: true)
        precondition(model.pondTab == 1 && routes == 2)
        listener.cancel()
        preview.reset()
        precondition(preview.log.lifetime == 0 && !preview.enabled)
    }
}
