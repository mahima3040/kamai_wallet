import Foundation

/// Calendar helpers for due dates on the simulated calendar.
enum DateMath {
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_IN")
        cal.timeZone = .current
        return cal
    }()

    static func day(of date: Date) -> Int { calendar.component(.day, from: date) }

    static func monthIndex(of date: Date) -> Int {
        let c = calendar.dateComponents([.year, .month], from: date)
        return (c.year ?? 0) * 12 + (c.month ?? 0)
    }

    static func adding(days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    /// A date in the current real month, used to start the simulation.
    static func dateInCurrentMonth(day: Int, from reference: Date = Date()) -> Date {
        var comps = calendar.dateComponents([.year, .month], from: reference)
        comps.day = day
        comps.hour = 9
        return calendar.date(from: comps) ?? reference
    }

    /// Next occurrence of `dueDay` on or after `date` (clamped to short months).
    static func nextDueDate(dueDay: Int, from date: Date) -> Date {
        let start = calendar.startOfDay(for: date)
        let comps = calendar.dateComponents([.year, .month], from: start)
        let thisMonth = make(year: comps.year ?? 2026, month: comps.month ?? 1, day: dueDay)
        if start <= thisMonth { return thisMonth }
        let next = calendar.date(byAdding: .month, value: 1, to: thisMonth) ?? thisMonth
        let nc = calendar.dateComponents([.year, .month], from: next)
        return make(year: nc.year ?? 2026, month: nc.month ?? 1, day: dueDay)
    }

    static func daysUntil(dueDay: Int, from date: Date) -> Int {
        let due = nextDueDate(dueDay: dueDay, from: date)
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: due).day ?? 0
    }

    static func isDue(dueDay: Int, on date: Date) -> Bool {
        nextDueDate(dueDay: dueDay, from: date) == calendar.startOfDay(for: date)
    }

    /// Days left until the 1st of next month (salary day).
    static func daysUntilPayday(from date: Date) -> Int {
        max(1, daysUntil(dueDay: 1, from: adding(days: 1, to: date)) + 1)
    }

    private static func make(year: Int, month: Int, day: Int) -> Date {
        var c = DateComponents()
        c.year = year
        c.month = month
        c.day = 1
        let first = calendar.date(from: c) ?? Date()
        let length = calendar.range(of: .day, in: .month, for: first)?.count ?? 28
        c.day = min(day, length)
        return calendar.date(from: c) ?? first
    }
}
