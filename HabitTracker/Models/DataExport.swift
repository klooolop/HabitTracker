import Foundation
import SwiftData
import UniformTypeIdentifiers

// MARK: - Transferable Backup Models

struct HabitBackupPayload: Codable {
    let version: Int
    let exportedAt: Date
    let habits: [HabitBackupItem]
}

struct HabitBackupItem: Codable {
    let id: UUID
    let name: String
    let symbol: String
    let colorHex: String
    let createdAt: Date
    let sortOrder: Int
    let completedDates: [String]
    let kindRaw: String
    let targetValue: Double
    let stepValue: Double
    let unit: String
    let scheduleRaw: String
    let scheduledWeekdaysMask: Int
    let weeklyTargetCount: Int
    let timeOfDayRaw: String
    let category: String
    let motivation: String
    let isArchived: Bool
    let isPaused: Bool
    let reminderEnabled: Bool
    let reminderHour: Int
    let reminderMinute: Int
    let dailyValues: [String: Double]
    let skippedDates: [String]
    let frozenDates: [String]
    let notes: [String: String]
}

enum HabitDataTransfer {
    static func exportJSON(habits: [Habit]) throws -> Data {
        let items = habits.map { h in
            HabitBackupItem(
                id: h.id,
                name: h.name,
                symbol: h.symbol,
                colorHex: h.colorHex,
                createdAt: h.createdAt,
                sortOrder: h.sortOrder,
                completedDates: h.completedDates,
                kindRaw: h.kindRaw,
                targetValue: h.targetValue,
                stepValue: h.stepValue,
                unit: h.unit,
                scheduleRaw: h.scheduleRaw,
                scheduledWeekdaysMask: h.scheduledWeekdaysMask,
                weeklyTargetCount: h.weeklyTargetCount,
                timeOfDayRaw: h.timeOfDayRaw,
                category: h.category,
                motivation: h.motivation,
                isArchived: h.isArchived,
                isPaused: h.isPaused,
                reminderEnabled: h.reminderEnabled,
                reminderHour: h.reminderHour,
                reminderMinute: h.reminderMinute,
                dailyValues: h.dailyValues,
                skippedDates: Array(h.skippedDates).sorted(),
                frozenDates: Array(h.frozenDates).sorted(),
                notes: h.notes
            )
        }
        let payload = HabitBackupPayload(version: 2, exportedAt: .now, habits: items)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    static func exportCSV(habits: [Habit]) -> String {
        var rows: [String] = ["habit_id,habit_name,category,kind,date,status,value,target,unit,note"]
        for habit in habits {
            var allKeys = Set(habit.completedDates)
            allKeys.formUnion(habit.dailyValues.keys)
            allKeys.formUnion(habit.skippedDates)
            allKeys.formUnion(habit.frozenDates)
            allKeys.formUnion(habit.notes.keys)

            for key in allKeys.sorted() {
                let status: String
                if habit.completedDates.contains(key) {
                    status = "completed"
                } else if habit.frozenDates.contains(key) {
                    status = "frozen"
                } else if habit.skippedDates.contains(key) {
                    status = "skipped"
                } else if (habit.dailyValues[key] ?? 0) > 0 {
                    status = "partial"
                } else {
                    status = "note"
                }
                let val = habit.dailyValues[key] ?? (status == "completed" ? habit.effectiveTarget : 0)
                let note = habit.notes[key] ?? ""
                rows.append([
                    csvEscape(habit.id.uuidString),
                    csvEscape(habit.name),
                    csvEscape(habit.category),
                    csvEscape(habit.kindRaw),
                    key,
                    status,
                    String(format: "%.2f", val),
                    String(format: "%.2f", habit.effectiveTarget),
                    csvEscape(habit.unit),
                    csvEscape(note)
                ].joined(separator: ","))
            }
        }
        return rows.joined(separator: "\n")
    }

    private static func csvEscape(_ raw: String) -> String {
        let escaped = raw.replacingOccurrences(of: "\"", with: "\"\"")
        if escaped.contains(",") || escaped.contains("\"") || escaped.contains("\n") {
            return "\"\(escaped)\""
        }
        return escaped
    }

    static func importJSON(_ data: Data, into context: ModelContext, existing: [Habit]) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let payload = try decoder.decode(HabitBackupPayload.self, from: data)
        let existingByID = Dictionary(uniqueKeysWithValues: existing.map { ($0.id, $0) })
        var imported = 0

        for item in payload.habits {
            if let existingHabit = existingByID[item.id] {
                existingHabit.name = item.name
                existingHabit.symbol = item.symbol
                existingHabit.colorHex = item.colorHex
                existingHabit.sortOrder = item.sortOrder
                existingHabit.completedDates = Array(Set(existingHabit.completedDates).union(item.completedDates))
                existingHabit.kindRaw = item.kindRaw
                existingHabit.targetValue = item.targetValue
                existingHabit.stepValue = item.stepValue
                existingHabit.unit = item.unit
                existingHabit.scheduleRaw = item.scheduleRaw
                existingHabit.scheduledWeekdaysMask = item.scheduledWeekdaysMask
                existingHabit.weeklyTargetCount = item.weeklyTargetCount
                existingHabit.timeOfDayRaw = item.timeOfDayRaw
                existingHabit.category = item.category
                existingHabit.motivation = item.motivation
                existingHabit.isArchived = item.isArchived
                existingHabit.isPaused = item.isPaused
                existingHabit.reminderEnabled = item.reminderEnabled
                existingHabit.reminderHour = item.reminderHour
                existingHabit.reminderMinute = item.reminderMinute
                var mergedValues = existingHabit.dailyValues
                for (k, v) in item.dailyValues { mergedValues[k] = max(mergedValues[k] ?? 0, v) }
                existingHabit.dailyValues = mergedValues
                existingHabit.skippedDates = existingHabit.skippedDates.union(item.skippedDates)
                existingHabit.frozenDates = existingHabit.frozenDates.union(item.frozenDates)
                var mergedNotes = existingHabit.notes
                for (k, v) in item.notes where mergedNotes[k] == nil { mergedNotes[k] = v }
                existingHabit.notes = mergedNotes
            } else {
                let habit = Habit(
                    name: item.name,
                    symbol: item.symbol,
                    colorHex: item.colorHex,
                    sortOrder: item.sortOrder,
                    kind: HabitKind(rawValue: item.kindRaw) ?? .check,
                    targetValue: item.targetValue,
                    stepValue: item.stepValue,
                    unit: item.unit,
                    schedule: HabitSchedule(rawValue: item.scheduleRaw) ?? .daily,
                    scheduledWeekdaysMask: item.scheduledWeekdaysMask,
                    weeklyTargetCount: item.weeklyTargetCount,
                    timeOfDay: TimeOfDay(rawValue: item.timeOfDayRaw) ?? .anytime,
                    category: item.category,
                    motivation: item.motivation,
                    reminderEnabled: item.reminderEnabled,
                    reminderHour: item.reminderHour,
                    reminderMinute: item.reminderMinute
                )
                habit.id = item.id
                habit.createdAt = item.createdAt
                habit.completedDates = item.completedDates
                habit.isArchived = item.isArchived
                habit.isPaused = item.isPaused
                habit.dailyValues = item.dailyValues
                habit.skippedDates = Set(item.skippedDates)
                habit.frozenDates = Set(item.frozenDates)
                habit.notes = item.notes
                context.insert(habit)
            }
            imported += 1
        }
        try context.save()
        return imported
    }

    static func writeTempFile(name: String, content: Data) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try content.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func loadSampleHabits(into context: ModelContext, startOrder: Int) {
        let today = Date.now.startOfDay
        let specs: [(String, String, String, HabitKind, Double, Double, String, HabitSchedule, TimeOfDay, String, String, Int)] = [
            ("Morning Hydration", "drop.fill", "32ADE6", .count, 8, 1, "glasses", .daily, .morning, "Health", "Start energized before coffee", 42),
            ("Meditation", "sparkles", "AF52DE", .duration, 10, 5, "min", .daily, .morning, "Mind", "Clear headspace for the day", 35),
            ("Strength Training", "dumbbell.fill", "FF6B1A", .check, 1, 1, "", .customDays, .afternoon, "Fitness", "Strong body, calm mind", 48),
            ("Deep Work", "bolt.fill", "0A84FF", .duration, 60, 15, "min", .weekdays, .afternoon, "Focus", "Ship one meaningful block daily", 30),
            ("Read Book", "book.fill", "34C759", .count, 20, 5, "pages", .daily, .evening, "Growth", "Swap scrolling for learning", 40),
            ("Evening Journal", "pencil.and.outline", "FF2D55", .check, 1, 1, "", .daily, .evening, "Mind", "Reflect on one win each night", 28)
        ]

        var seed: UInt64 = 0xCAFEBABE
        func rand() -> Double {
            seed &+= 0x9E3779B97F4A7C15
            var z = seed
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return Double((z ^ (z >> 31)) & 0xFFFF) / 65535.0
        }

        for (idx, s) in specs.enumerated() {
            let mask = s.7 == .customDays ? Habit.weekdayMask(for: [2, 4, 6]) : 127
            let habit = Habit(
                name: s.0,
                symbol: s.1,
                colorHex: s.2,
                sortOrder: startOrder + idx,
                kind: s.3,
                targetValue: s.4,
                stepValue: s.5,
                unit: s.6,
                schedule: s.7,
                scheduledWeekdaysMask: mask,
                weeklyTargetCount: 7,
                timeOfDay: s.8,
                category: s.9,
                motivation: s.10
            )
            habit.createdAt = today.addingDays(-s.11)

            for offset in 0...s.11 {
                let day = today.addingDays(-offset)
                guard habit.isScheduled(on: day) else { continue }
                let roll = rand()
                let bias = offset < 12 ? 0.84 : 0.70
                if offset == 0 {
                    // Leave a couple open for demo interaction
                    if idx < 2 {
                        habit.setCompleted(true, on: day)
                    } else if idx == 4 {
                        habit.setValue(10, on: day)
                    }
                } else if roll < bias {
                    habit.setCompleted(true, on: day)
                    if offset == 1 && idx == 4 {
                        habit.setNote("Finished chapter 4 — loved the section on atomic cues.", on: day)
                    } else if offset == 2 && idx == 1 {
                        habit.setNote("Felt noticeably calmer after breathing exercises.", on: day)
                    }
                } else if roll < bias + 0.08 && s.3 != .check {
                    habit.setValue(max(s.5, (s.4 * 0.5).rounded()), on: day)
                } else if roll < bias + 0.12 && offset > 3 {
                    habit.toggleSkip(on: day)
                } else if offset == 5 && idx == 0 {
                    habit.applyFreeze(on: day)
                }
            }
            context.insert(habit)
        }
        try? context.save()
    }
}
