import Foundation
import SwiftData
import SwiftUI

enum HabitKind: String, CaseIterable, Identifiable, Codable {
    case check
    case count
    case duration

    var id: String { rawValue }

    var label: String {
        switch self {
        case .check: return "Check-off"
        case .count: return "Count"
        case .duration: return "Duration"
        }
    }

    var icon: String {
        switch self {
        case .check: return "checkmark.circle.fill"
        case .count: return "number.circle.fill"
        case .duration: return "timer"
        }
    }

    var defaultUnit: String {
        switch self {
        case .check: return ""
        case .count: return "times"
        case .duration: return "min"
        }
    }

    var defaultTarget: Double {
        switch self {
        case .check: return 1
        case .count: return 8
        case .duration: return 15
        }
    }

    var defaultStep: Double {
        switch self {
        case .check: return 1
        case .count: return 1
        case .duration: return 5
        }
    }
}

enum HabitSchedule: String, CaseIterable, Identifiable, Codable {
    case daily
    case weekdays
    case weekends
    case customDays
    case weeklyTarget

    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily: return "Every day"
        case .weekdays: return "Weekdays"
        case .weekends: return "Weekends"
        case .customDays: return "Specific days"
        case .weeklyTarget: return "Times / week"
        }
    }

    var shortLabel: String {
        switch self {
        case .daily: return "Daily"
        case .weekdays: return "Mon–Fri"
        case .weekends: return "Sat–Sun"
        case .customDays: return "Custom"
        case .weeklyTarget: return "Weekly"
        }
    }
}

enum TimeOfDay: String, CaseIterable, Identifiable, Codable {
    case morning
    case afternoon
    case evening
    case anytime

    var id: String { rawValue }

    var label: String {
        switch self {
        case .morning: return "Morning"
        case .afternoon: return "Afternoon"
        case .evening: return "Evening"
        case .anytime: return "Anytime"
        }
    }

    var icon: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .afternoon: return "sun.max.fill"
        case .evening: return "moon.stars.fill"
        case .anytime: return "clock.fill"
        }
    }

    var tint: Color {
        switch self {
        case .morning: return Color(hex: "FF9F0A")
        case .afternoon: return Color(hex: "0A84FF")
        case .evening: return Color(hex: "8E5CF6")
        case .anytime: return Color(hex: "8E8E93")
        }
    }

    var sortIndex: Int {
        switch self {
        case .morning: return 0
        case .afternoon: return 1
        case .evening: return 2
        case .anytime: return 3
        }
    }
}

enum DayStatus: Sendable {
    case completed
    case partial(Double) // 0 < progress < 1
    case skipped
    case frozen
    case missed
    case notScheduled
    case future
}

enum HabitMilestone {
    static let values = [3, 7, 14, 21, 30, 50, 66, 100, 180, 365]

    static func next(after streak: Int) -> Int {
        values.first { $0 > streak } ?? ((streak / 100) + 1) * 100
    }

    static func isMilestone(_ streak: Int) -> Bool {
        values.contains(streak)
    }

    static func title(for days: Int) -> String {
        switch days {
        case 3: return "First Spark"
        case 7: return "One Week"
        case 14: return "Two Weeks"
        case 21: return "Habit Former"
        case 30: return "Monthly Pro"
        case 50: return "Half Century"
        case 66: return "Wired In"
        case 100: return "Centurion"
        case 180: return "Half Year"
        case 365: return "Year Legend"
        default: return "\(days) Days"
        }
    }

    static func symbol(for days: Int) -> String {
        switch days {
        case 3: return "sparkle"
        case 7: return "flame.fill"
        case 14: return "bolt.fill"
        case 21: return "leaf.fill"
        case 30: return "calendar.badge.checkmark"
        case 50: return "star.fill"
        case 66: return "brain.head.profile"
        case 100: return "trophy.fill"
        case 180: return "crown.fill"
        case 365: return "medal.fill"
        default: return "rosette"
        }
    }
}

@Model
final class Habit {
    // v1.1 core properties (unchanged for lightweight SwiftData migration)
    @Attribute(.unique) var id: UUID
    var name: String
    var symbol: String
    var colorHex: String
    var createdAt: Date
    var sortOrder: Int
    var completedDates: [String]

    // v2 properties (all primitive types / optional Data with defaults for zero-loss migration)
    var kindRaw: String = "check"
    var targetValue: Double = 1
    var stepValue: Double = 1
    var unit: String = ""
    var scheduleRaw: String = "daily"
    var scheduledWeekdaysMask: Int = 127 // bits 0..6 => Calendar weekday 1(Sun)..7(Sat)
    var weeklyTargetCount: Int = 7
    var timeOfDayRaw: String = "anytime"
    var category: String = ""
    var motivation: String = ""
    var isArchived: Bool = false
    var isPaused: Bool = false
    var reminderEnabled: Bool = false
    var reminderHour: Int = 9
    var reminderMinute: Int = 0
    var dailyValuesData: Data? = nil
    var skippedDatesData: Data? = nil
    var frozenDatesData: Data? = nil
    var notesData: Data? = nil

    init(
        name: String,
        symbol: String = "star.fill",
        colorHex: String = "FF9F0A",
        sortOrder: Int = 0,
        kind: HabitKind = .check,
        targetValue: Double = 1,
        stepValue: Double = 1,
        unit: String = "",
        schedule: HabitSchedule = .daily,
        scheduledWeekdaysMask: Int = 127,
        weeklyTargetCount: Int = 7,
        timeOfDay: TimeOfDay = .anytime,
        category: String = "",
        motivation: String = "",
        reminderEnabled: Bool = false,
        reminderHour: Int = 9,
        reminderMinute: Int = 0
    ) {
        self.id = UUID()
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.createdAt = .now
        self.sortOrder = sortOrder
        self.completedDates = []
        self.kindRaw = kind.rawValue
        self.targetValue = max(1, targetValue)
        self.stepValue = max(0.25, stepValue)
        self.unit = unit
        self.scheduleRaw = schedule.rawValue
        self.scheduledWeekdaysMask = scheduledWeekdaysMask
        self.weeklyTargetCount = min(7, max(1, weeklyTargetCount))
        self.timeOfDayRaw = timeOfDay.rawValue
        self.category = category
        self.motivation = motivation
        self.isArchived = false
        self.isPaused = false
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.dailyValuesData = nil
        self.skippedDatesData = nil
        self.frozenDatesData = nil
        self.notesData = nil
    }

    // MARK: - Date Formatting

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_US_POSIX")
        return cal
    }()

    private static let keyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static func dateKey(for date: Date) -> String {
        keyFormatter.string(from: date)
    }

    static func date(fromKey key: String) -> Date? {
        keyFormatter.date(from: key)
    }

    // MARK: - Typed Accessors

    var kind: HabitKind {
        get { HabitKind(rawValue: kindRaw) ?? .check }
        set { kindRaw = newValue.rawValue }
    }

    var schedule: HabitSchedule {
        get { HabitSchedule(rawValue: scheduleRaw) ?? .daily }
        set { scheduleRaw = newValue.rawValue }
    }

    var timeOfDay: TimeOfDay {
        get { TimeOfDay(rawValue: timeOfDayRaw) ?? .anytime }
        set { timeOfDayRaw = newValue.rawValue }
    }

    var isQuantitative: Bool {
        kind != .check
    }

    var effectiveTarget: Double {
        kind == .check ? 1 : max(0.5, targetValue)
    }

    var effectiveStep: Double {
        kind == .check ? 1 : max(0.25, stepValue)
    }

    var dailyValues: [String: Double] {
        get {
            guard let data = dailyValuesData else { return [:] }
            return (try? JSONDecoder().decode([String: Double].self, from: data)) ?? [:]
        }
        set {
            dailyValuesData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue)
        }
    }

    var skippedDates: Set<String> {
        get {
            guard let data = skippedDatesData else { return [] }
            return Set((try? JSONDecoder().decode([String].self, from: data)) ?? [])
        }
        set {
            skippedDatesData = newValue.isEmpty ? nil : try? JSONEncoder().encode(Array(newValue).sorted())
        }
    }

    var frozenDates: Set<String> {
        get {
            guard let data = frozenDatesData else { return [] }
            return Set((try? JSONDecoder().decode([String].self, from: data)) ?? [])
        }
        set {
            frozenDatesData = newValue.isEmpty ? nil : try? JSONEncoder().encode(Array(newValue).sorted())
        }
    }

    var notes: [String: String] {
        get {
            guard let data = notesData else { return [:] }
            return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
        }
        set {
            let cleaned = newValue.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            notesData = cleaned.isEmpty ? nil : try? JSONEncoder().encode(cleaned)
        }
    }

    // MARK: - Scheduling Helpers

    static func weekdayMask(for weekdays: Set<Int>) -> Int {
        weekdays.reduce(0) { mask, day in
            guard (1...7).contains(day) else { return mask }
            return mask | (1 << (day - 1))
        }
    }

    static func weekdays(fromMask mask: Int) -> Set<Int> {
        var result: Set<Int> = []
        for day in 1...7 where (mask & (1 << (day - 1))) != 0 {
            result.insert(day)
        }
        return result.isEmpty ? Set(1...7) : result
    }

    var scheduledWeekdaySet: Set<Int> {
        get {
            switch schedule {
            case .daily, .weeklyTarget: return Set(1...7)
            case .weekdays: return [2, 3, 4, 5, 6]
            case .weekends: return [1, 7]
            case .customDays: return Self.weekdays(fromMask: scheduledWeekdaysMask)
            }
        }
        set {
            scheduledWeekdaysMask = Self.weekdayMask(for: newValue)
        }
    }

    func isScheduled(on date: Date) -> Bool {
        if isPaused || isArchived { return false }
        if let vacStart = AppSettings.vacationStartDate,
           Self.calendar.startOfDay(for: date) >= Self.calendar.startOfDay(for: vacStart) {
            return false
        }
        switch schedule {
        case .daily, .weeklyTarget:
            return true
        case .weekdays:
            let wd = Self.calendar.component(.weekday, from: date)
            return (2...6).contains(wd)
        case .weekends:
            let wd = Self.calendar.component(.weekday, from: date)
            return wd == 1 || wd == 7
        case .customDays:
            let wd = Self.calendar.component(.weekday, from: date)
            return scheduledWeekdaySet.contains(wd)
        }
    }

    var scheduleSummary: String {
        if isPaused { return "Paused" }
        switch schedule {
        case .daily: return "Daily"
        case .weekdays: return "Weekdays"
        case .weekends: return "Weekends"
        case .weeklyTarget: return "\(weeklyTargetCount)× / week"
        case .customDays:
            let days = scheduledWeekdaySet
            if days.count == 7 { return "Daily" }
            if days == [2, 3, 4, 5, 6] { return "Weekdays" }
            if days == [1, 7] { return "Weekends" }
            let labels = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
            let ordered = [2, 3, 4, 5, 6, 7, 1].filter { days.contains($0) }
            return ordered.map { labels[$0] }.joined(separator: ", ")
        }
    }

    // MARK: - Daily Progress & Completion

    func value(on date: Date) -> Double {
        let key = Self.dateKey(for: date)
        if kind == .check {
            return completedDates.contains(key) ? 1 : 0
        }
        if let val = dailyValues[key] {
            return val
        }
        return completedDates.contains(key) ? effectiveTarget : 0
    }

    func progress(on date: Date) -> Double {
        let target = effectiveTarget
        guard target > 0 else { return 0 }
        return min(1, max(0, value(on: date) / target))
    }

    func isCompleted(on date: Date) -> Bool {
        let key = Self.dateKey(for: date)
        if kind == .check {
            return completedDates.contains(key)
        }
        if let val = dailyValues[key] {
            return val >= effectiveTarget
        }
        return completedDates.contains(key)
    }

    func isSkipped(on date: Date) -> Bool {
        skippedDates.contains(Self.dateKey(for: date))
    }

    func isFrozen(on date: Date) -> Bool {
        frozenDates.contains(Self.dateKey(for: date))
    }

    func note(on date: Date) -> String {
        notes[Self.dateKey(for: date)] ?? ""
    }

    func setNote(_ text: String, on date: Date) {
        let key = Self.dateKey(for: date)
        var map = notes
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            map.removeValue(forKey: key)
        } else {
            map[key] = trimmed
        }
        notes = map
    }

    func dayStatus(on date: Date, referenceDate: Date = .now) -> DayStatus {
        let day = Self.calendar.startOfDay(for: date)
        let today = Self.calendar.startOfDay(for: referenceDate)
        if day > today { return .future }
        if isCompleted(on: day) { return .completed }
        if isFrozen(on: day) { return .frozen }
        if isSkipped(on: day) { return .skipped }
        let prog = progress(on: day)
        if prog > 0 { return .partial(prog) }
        if !isScheduled(on: day) && day >= Self.calendar.startOfDay(for: createdAt) {
            return .notScheduled
        }
        return .missed
    }

    func setValue(_ newValue: Double, on date: Date) {
        let key = Self.dateKey(for: date)
        let clamped = max(0, newValue)
        if kind == .check {
            setCompleted(clamped >= 1, on: date)
            return
        }
        var map = dailyValues
        if clamped == 0 {
            map.removeValue(forKey: key)
        } else {
            map[key] = clamped
        }
        dailyValues = map

        if clamped > 0 {
            removeSkipAndFreeze(for: key)
        }
        setCompletedKey(key, completed: clamped >= effectiveTarget)
    }

    func increment(by delta: Double? = nil, on date: Date) {
        let step = delta ?? effectiveStep
        setValue(value(on: date) + step, on: date)
    }

    func decrement(by delta: Double? = nil, on date: Date) {
        let step = delta ?? effectiveStep
        setValue(max(0, value(on: date) - step), on: date)
    }

    func setCompleted(_ completed: Bool, on date: Date) {
        let key = Self.dateKey(for: date)
        if kind != .check {
            setValue(completed ? effectiveTarget : 0, on: date)
            return
        }
        if completed {
            removeSkipAndFreeze(for: key)
        }
        setCompletedKey(key, completed: completed)
    }

    func toggle(on date: Date) {
        let currentlyDone = isCompleted(on: date)
        setCompleted(!currentlyDone, on: date)
    }

    func toggleSkip(on date: Date) {
        let key = Self.dateKey(for: date)
        var set = skippedDates
        if set.contains(key) {
            set.remove(key)
        } else {
            set.insert(key)
            setCompletedKey(key, completed: false)
            var frozen = frozenDates
            frozen.remove(key)
            frozenDates = frozen
        }
        skippedDates = set
    }

    func applyFreeze(on date: Date) {
        let key = Self.dateKey(for: date)
        var frozen = frozenDates
        frozen.insert(key)
        frozenDates = frozen
        var skipped = skippedDates
        skipped.remove(key)
        skippedDates = skipped
    }

    func removeFreeze(on date: Date) {
        let key = Self.dateKey(for: date)
        var frozen = frozenDates
        frozen.remove(key)
        frozenDates = frozen
    }

    private func setCompletedKey(_ key: String, completed: Bool) {
        if completed {
            if !completedDates.contains(key) {
                completedDates.append(key)
            }
        } else {
            completedDates.removeAll { $0 == key }
        }
    }

    private func removeSkipAndFreeze(for key: String) {
        var skipped = skippedDates
        if skipped.remove(key) != nil { skippedDates = skipped }
        var frozen = frozenDates
        if frozen.remove(key) != nil { frozenDates = frozen }
    }

    func formattedValue(_ val: Double) -> String {
        let rounded = val.rounded()
        let numberText: String
        if abs(val - rounded) < 0.01 {
            numberText = String(Int(rounded))
        } else {
            numberText = String(format: "%.1f", val)
        }
        if unit.isEmpty { return numberText }
        return "\(numberText) \(unit)"
    }

    func formattedProgress(on date: Date) -> String {
        let current = value(on: date)
        let curRounded = current.rounded()
        let tgtRounded = effectiveTarget.rounded()
        let c = abs(current - curRounded) < 0.01 ? "\(Int(curRounded))" : String(format: "%.1f", current)
        let t = abs(effectiveTarget - tgtRounded) < 0.01 ? "\(Int(tgtRounded))" : String(format: "%.1f", effectiveTarget)
        if unit.isEmpty { return "\(c)/\(t)" }
        return "\(c)/\(t) \(unit)"
    }

    // MARK: - Weekly Progress

    func weeklyProgress(asOf date: Date = .now, firstWeekday: Int = 2) -> (done: Int, target: Int) {
        let start = date.startOfWeek(firstWeekday: firstWeekday)
        var done = 0
        for offset in 0..<7 {
            if isCompleted(on: start.addingDays(offset)) {
                done += 1
            }
        }
        let target = schedule == .weeklyTarget ? weeklyTargetCount : scheduledWeekdaySet.count
        return (done, max(1, target))
    }

    // MARK: - Smart Streak & Analytics Engine

    func streak(asOf date: Date = .now) -> Int {
        let calendar = Self.calendar
        let start = calendar.startOfDay(for: date)
        let completedSet = Set(completedDates)
        let skippedSet = skippedDates
        let frozenSet = frozenDates

        if schedule == .weeklyTarget {
            return weeklyTargetStreak(asOf: start)
        }

        // Start cursor at today if completed/skipped/frozen, otherwise allow checking yesterday
        var cursor = start
        let startKey = Self.dateKey(for: cursor)
        if !completedSet.contains(startKey) && !skippedSet.contains(startKey) && !frozenSet.contains(startKey) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
        }

        var count = 0
        var emptyWalkback = 0
        let maxEmptySteps = 365 * 5
        while emptyWalkback < maxEmptySteps {
            emptyWalkback += 1
            let key = Self.dateKey(for: cursor)
            if completedSet.contains(key) {
                count += 1
            } else if skippedSet.contains(key) || frozenSet.contains(key) {
                // Rest/freeze preserves streak without incrementing count
            } else if let vacStart = AppSettings.vacationStartDate,
                      cursor >= calendar.startOfDay(for: vacStart) {
                // Vacation mode preserves streak without incrementing count
            } else if !isScheduledIgnoringPause(on: cursor) {
                // Non-scheduled weekday preserves streak without incrementing count
            } else {
                break
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    private func weeklyTargetStreak(asOf date: Date) -> Int {
        let firstWD = AppSettings.effectiveFirstWeekday
        var weekStart = date.startOfWeek(firstWeekday: firstWD)
        let currentProgress = weeklyProgress(asOf: date, firstWeekday: firstWD)
        if currentProgress.done < currentProgress.target {
            weekStart = weekStart.addingDays(-7)
        }
        var streakWeeks = 0
        for _ in 0..<260 {
            var done = 0
            for offset in 0..<7 {
                if isCompleted(on: weekStart.addingDays(offset)) {
                    done += 1
                }
            }
            if done >= weeklyTargetCount {
                streakWeeks += 1
                weekStart = weekStart.addingDays(-7)
            } else {
                break
            }
        }
        return streakWeeks
    }

    private func isScheduledIgnoringPause(on date: Date) -> Bool {
        switch schedule {
        case .daily, .weeklyTarget:
            return true
        case .weekdays:
            let wd = Self.calendar.component(.weekday, from: date)
            return (2...6).contains(wd)
        case .weekends:
            let wd = Self.calendar.component(.weekday, from: date)
            return wd == 1 || wd == 7
        case .customDays:
            let wd = Self.calendar.component(.weekday, from: date)
            return scheduledWeekdaySet.contains(wd)
        }
    }

    func longestStreak() -> Int {
        if schedule == .weeklyTarget {
            return longestWeeklyTargetStreak()
        }
        let calendar = Self.calendar
        let completedSet = Set(completedDates)
        let protectedSet = skippedDates.union(frozenDates)
        let allKeys = completedSet.sorted()
        guard let firstKey = allKeys.first, let firstDate = Self.date(fromKey: firstKey),
              let lastKey = allKeys.last, let lastDate = Self.date(fromKey: lastKey) else {
            return 0
        }

        var cursor = calendar.startOfDay(for: firstDate)
        let end = calendar.startOfDay(for: lastDate)
        var best = 0
        var current = 0

        while cursor <= end {
            let key = Self.dateKey(for: cursor)
            if completedSet.contains(key) {
                current += 1
                best = max(best, current)
            } else if protectedSet.contains(key) || !isScheduledIgnoringPause(on: cursor) {
                // Bridge without incrementing
            } else {
                current = 0
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return best
    }

    private func longestWeeklyTargetStreak() -> Int {
        let firstWD = AppSettings.effectiveFirstWeekday
        let allKeys = Set(completedDates).sorted()
        guard let firstKey = allKeys.first, let firstDate = Self.date(fromKey: firstKey),
              let lastKey = allKeys.last, let lastDate = Self.date(fromKey: lastKey) else {
            return 0
        }
        var weekStart = firstDate.startOfWeek(firstWeekday: firstWD)
        let end = lastDate.startOfWeek(firstWeekday: firstWD)
        var best = 0
        var current = 0
        while weekStart <= end {
            var done = 0
            for offset in 0..<7 {
                if isCompleted(on: weekStart.addingDays(offset)) { done += 1 }
            }
            if done >= weeklyTargetCount {
                current += 1
                best = max(best, current)
            } else {
                current = 0
            }
            weekStart = weekStart.addingDays(7)
        }
        return best
    }

    func completionCount(in range: ClosedRange<Date>) -> Int {
        let calendar = Self.calendar
        var day = calendar.startOfDay(for: range.lowerBound)
        let end = calendar.startOfDay(for: range.upperBound)
        var count = 0
        while day <= end {
            if isCompleted(on: day) { count += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return count
    }

    /// Completion rate from 0.0 to 1.0 over scheduled, non-skipped/non-frozen days.
    func completionRate(days: Int = 30, endingAt end: Date = .now) -> Double {
        let endDay = Self.calendar.startOfDay(for: end)
        let createdDay = Self.calendar.startOfDay(for: createdAt)
        var completed = 0
        var eligible = 0
        for offset in 0..<days {
            let day = endDay.addingDays(-offset)
            if day < createdDay && !isCompleted(on: day) { continue }
            if isSkipped(on: day) || isFrozen(on: day) { continue }
            if schedule != .weeklyTarget && !isScheduledIgnoringPause(on: day) { continue }
            eligible += 1
            if isCompleted(on: day) { completed += 1 }
        }
        if schedule == .weeklyTarget {
            let weeks = max(1.0, Double(eligible) / 7.0)
            return min(1, Double(completed) / (weeks * Double(weeklyTargetCount)))
        }
        guard eligible > 0 else { return 0 }
        return Double(completed) / Double(eligible)
    }

    /// Weighted momentum score (0-100): recent days count more so one miss doesn't wipe progress.
    func consistencyScore(asOf end: Date = .now) -> Int {
        let endDay = Self.calendar.startOfDay(for: end)
        let createdDay = Self.calendar.startOfDay(for: createdAt)
        let window = 28
        var weightedDone = 0.0
        var weightedTotal = 0.0
        for offset in 0..<window {
            let day = endDay.addingDays(-offset)
            if day < createdDay && !isCompleted(on: day) { continue }
            if isSkipped(on: day) || isFrozen(on: day) { continue }
            if schedule != .weeklyTarget && !isScheduledIgnoringPause(on: day) { continue }
            let weight = Double(window - offset) // newer days carry higher weight
            weightedTotal += weight
            if isCompleted(on: day) {
                weightedDone += weight
            } else {
                weightedDone += progress(on: day) * weight * 0.5
            }
        }
        guard weightedTotal > 0 else { return 0 }
        return min(100, Int(((weightedDone / weightedTotal) * 100).rounded()))
    }

    func totalLoggedValue() -> Double {
        if kind == .check { return Double(Set(completedDates).count) }
        return dailyValues.values.reduce(0, +)
    }

    func recentNotes(limit: Int = 10) -> [(date: Date, text: String)] {
        notes.compactMap { key, text -> (Date, String)? in
            guard let date = Self.date(fromKey: key) else { return nil }
            return (date, text)
        }
        .sorted { $0.0 > $1.0 }
        .prefix(limit)
        .map { $0 }
    }

    /// Completion rate (0...1) grouped by Calendar weekday (1=Sun ... 7=Sat) over the last 90 days.
    func weekdayRates(days: Int = 90, endingAt end: Date = .now) -> [Int: Double] {
        var counts: [Int: (done: Int, total: Int)] = [:]
        let endDay = Self.calendar.startOfDay(for: end)
        let createdDay = Self.calendar.startOfDay(for: createdAt)
        for offset in 0..<days {
            let day = endDay.addingDays(-offset)
            if day < createdDay && !isCompleted(on: day) { continue }
            if isSkipped(on: day) || isFrozen(on: day) { continue }
            let wd = Self.calendar.component(.weekday, from: day)
            var entry = counts[wd] ?? (0, 0)
            entry.total += 1
            if isCompleted(on: day) { entry.done += 1 }
            counts[wd] = entry
        }
        var result: [Int: Double] = [:]
        for wd in 1...7 {
            if let entry = counts[wd], entry.total > 0 {
                result[wd] = Double(entry.done) / Double(entry.total)
            } else {
                result[wd] = 0
            }
        }
        return result
    }
}
