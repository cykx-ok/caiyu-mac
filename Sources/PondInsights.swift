import Foundation

/// 一次报告只使用一份时间和日汇总，跨午夜也不会混合两个自然日的口径。
struct PondWeekSnapshot {
    struct Entry: Identifiable {
        let date: Date
        let count: Int?
        var id: Date { date }
    }

    struct Comparison: Equatable {
        let completedHours: Int
        let pairedHours: Int
        let today: Int
        let yesterday: Int
        var difference: Int { today - yesterday }
        var timeLabel: String { String(format: "00:00–%02d:00", completedHours) }
        var differenceLabel: String {
            if difference == 0 { return "持平" }
            return (difference > 0 ? "+" : "−") + abs(difference).formatted() + " 次"
        }
    }

    let revisionDate: Date
    let calendar: Calendar
    let entries: [Entry]
    let today: PondLog.Day
    let week: PondLog.Day
    let habits: Habits
    let comparison: Comparison?

    init(log: PondLog, now: Date = Date(), calendar: Calendar = .current) {
        revisionDate = now
        self.calendar = calendar
        let dayStart = calendar.startOfDay(for: now)
        entries = (-6...0).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: dayStart) else { return nil }
            let count = log.days[date]?.total ?? 0
            return Entry(date: date, count: count > 0 ? count : nil)
        }
        today = log.data(for: .today, now: now, calendar: calendar)
        week = log.data(for: .week, now: now, calendar: calendar)
        habits = Habits(day: week, career: nil)
        comparison = Self.compare(log: log, now: now, calendar: calendar)
    }

    var recordedDays: Int { entries.filter { $0.count != nil }.count }
    var meanOnRecordedDays: Int? { recordedDays > 0 ? week.total / recordedDays : nil }
    var busiest: Entry? { entries.filter { $0.count != nil }.max { ($0.count ?? 0) < ($1.count ?? 0) } }

    func dateLabel(_ date: Date) -> String {
        let fields = calendar.dateComponents([.month, .day], from: date)
        return "\(fields.month ?? 0)月\(fields.day ?? 0)日"
    }

    var dateRange: String {
        guard let first = entries.first, let last = entries.last else { return "近 7 天" }
        return "\(dateLabel(first.date)) – \(dateLabel(last.date))"
    }

    private static func compare(log: PondLog, now: Date, calendar: Calendar) -> Comparison? {
        let hour = calendar.component(.hour, from: now)
        let date = calendar.startOfDay(for: now)
        guard hour > 0,
              let yesterday = calendar.date(byAdding: .day, value: -1, to: date),
              calendar.dateInterval(of: .day, for: date)?.duration == 86400,
              calendar.dateInterval(of: .day, for: yesterday)?.duration == 86400,
              let todayData = log.days[date], let prior = log.days[yesterday] else { return nil }
        // 空桶可能是没敲击，也可能是没记录；只比较两边都留下统计的已结束小时。
        let paired = (0..<hour).filter { todayData.hours[$0] > 0 && prior.hours[$0] > 0 }
        guard !paired.isEmpty else { return nil }
        let today = paired.reduce(0) { $0 + todayData.hours[$1] }
        let before = paired.reduce(0) { $0 + prior.hours[$1] }
        return Comparison(completedHours: hour, pairedHours: paired.count, today: today, yesterday: before)
    }
}
