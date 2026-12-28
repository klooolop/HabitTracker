import Foundation

extension Date {
    var startOfDay: Date {
        Habit.calendar.startOfDay(for: self)
    }

    func addingDays(_ days: Int) -> Date {
        Habit.calendar.date(byAdding: .day, value: days, to: self) ?? self
    }

    func addingMonths(_ months: Int) -> Date {
        Habit.calendar.date(byAdding: .month, value: months, to: self) ?? self
    }

    var dayKey: String {
        Habit.dateKey(for: self)
    }

    func startOfWeek(firstWeekday: Int = 2) -> Date {
        let cal = Habit.calendar
        let day = cal.startOfDay(for: self)
        let weekday = cal.component(.weekday, from: day)
        let diff = (weekday - firstWeekday + 7) % 7
        return day.addingDays(-diff)
    }

    var weekdayShort: String {
        let labels = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let wd = Habit.calendar.component(.weekday, from: self)
        return (1...7).contains(wd) ? labels[wd] : ""
    }

    var weekdayInitial: String {
        let labels = ["", "S", "M", "T", "W", "T", "F", "S"]
        let wd = Habit.calendar.component(.weekday, from: self)
        return (1...7).contains(wd) ? labels[wd] : ""
    }

    var dayNumber: Int {
        Habit.calendar.component(.day, from: self)
    }

    var isToday: Bool {
        Habit.calendar.isDateInToday(self)
    }

    var isYesterday: Bool {
        Habit.calendar.isDateInYesterday(self)
    }

    var monthStart: Date {
        let cal = Habit.calendar
        let comps = cal.dateComponents([.year, .month], from: self)
        return cal.date(from: comps) ?? startOfDay
    }
}

extension ClosedRange where Bound == Date {
    static func lastNDays(_ n: Int, endingAt end: Date = .now) -> ClosedRange<Date> {
        let endDay = end.startOfDay
        let startDay = endDay.addingDays(-(n - 1))
        return startDay...endDay
    }
}
