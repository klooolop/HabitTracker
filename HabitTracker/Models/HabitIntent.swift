import Foundation
import SwiftData
import AppIntents
import WidgetKit
import os

// MARK: - Data fetch

struct HabitData {
    static let shared = HabitData()
    static let logger = Logger(subsystem: "com.louay.habittracker", category: "widget-query")

    private static var cachedContainer: ModelContainer?

    func makeContainer() -> ModelContainer? {
        if let cached = Self.cachedContainer {
            return cached
        }
        if let made = try? Persistence.modelContainer() {
            Self.cachedContainer = made
            return made
        }
        return nil
    }

    func fetchHabits(includeArchived: Bool = false) -> [Habit] {
        if let habits = fetchOnce(includeArchived: includeArchived) {
            if !includeArchived {
                HabitMirror.update(with: habits)
            }
            return habits
        }
        Self.cachedContainer = nil
        if let habits = fetchOnce(includeArchived: includeArchived) {
            if !includeArchived {
                HabitMirror.update(with: habits)
            }
            return habits
        }
        return []
    }

    private func fetchOnce(includeArchived: Bool) -> [Habit]? {
        guard let container = makeContainer() else { return nil }
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.sortOrder)])
        guard let all = try? context.fetch(descriptor) else { return nil }
        return includeArchived ? all : all.filter { !$0.isArchived }
    }
}

// MARK: - Interactive Widget AppIntents (dedicated AppIntent, NOT LiveActivityIntent)

struct ToggleHabitIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Habit"
    static var description = IntentDescription("Marks a habit as completed or uncompleted for today.")

    @Parameter(title: "Habit ID")
    var habitID: String

    init() {
        self.habitID = ""
    }

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: habitID),
              let container = HabitData.shared.makeContainer() else {
            return .result()
        }
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Habit>(predicate: #Predicate { $0.id == uuid })
        if let habit = try? context.fetch(descriptor).first {
            habit.toggle(on: .now)
            try? context.save()
            HabitMirror.refreshFromStore(context)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct IncrementHabitIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Habit Progress"
    static var description = IntentDescription("Adds one step of progress to a quantitative habit for today.")

    @Parameter(title: "Habit ID")
    var habitID: String

    init() {
        self.habitID = ""
    }

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let uuid = UUID(uuidString: habitID),
              let container = HabitData.shared.makeContainer() else {
            return .result()
        }
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<Habit>(predicate: #Predicate { $0.id == uuid })
        if let habit = try? context.fetch(descriptor).first {
            habit.increment(on: .now)
            try? context.save()
            HabitMirror.refreshFromStore(context)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - Persistent entity mirror (App Group UserDefaults)

enum HabitMirror {
    static let key = "habitMirrorV1"

    private static var defaults: UserDefaults? { AppSettings.sharedDefaults }

    static func update(with habits: [Habit]) {
        let active = habits.filter { !$0.isArchived }
        let dict = Dictionary(uniqueKeysWithValues: active.map {
            (
                $0.id.uuidString,
                ["name": $0.name, "symbol": $0.symbol, "colorHex": $0.colorHex]
            )
        })
        defaults?.set(dict, forKey: key)
    }

    static func entity(id: UUID) -> HabitEntity? {
        guard
            let dict = defaults?.dictionary(forKey: key) as? [String: [String: String]],
            let entry = dict[id.uuidString]
        else { return nil }
        return HabitEntity(
            id: id,
            name: entry["name"] ?? "Habit",
            symbol: entry["symbol"] ?? "star.fill",
            colorHex: entry["colorHex"] ?? "FF9F0A"
        )
    }

    static func allEntities() -> [HabitEntity] {
        guard let dict = defaults?.dictionary(forKey: key) as? [String: [String: String]] else {
            return []
        }
        return dict.compactMap { idString, entry in
            guard let id = UUID(uuidString: idString) else { return nil }
            return HabitEntity(
                id: id,
                name: entry["name"] ?? "Habit",
                symbol: entry["symbol"] ?? "star.fill",
                colorHex: entry["colorHex"] ?? "FF9F0A"
            )
        }
    }

    static func remove(id: UUID) {
        guard
            var dict = defaults?.dictionary(forKey: key) as? [String: [String: String]]
        else { return }
        dict.removeValue(forKey: id.uuidString)
        defaults?.set(dict, forKey: key)
    }

    static func refreshFromStore(_ context: ModelContext) {
        let descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.sortOrder)])
        let habits = (try? context.fetch(descriptor)) ?? []
        update(with: habits)
    }
}

// MARK: - Day cell (shared by widget and app detail view)

struct DayCell: Sendable {
    let completed: Bool
    let isFuture: Bool
    var partialFraction: Double = 0
    var isSkipped: Bool = false
    var isFrozen: Bool = false
}

// MARK: - Year grid layout (shared by widget and app detail view)

struct YearGridLayout {
    let size: CGFloat
    let columns: Int
    let rows: Int
    let totalSlots: Int
    let padFront: Int
    let gridWidth: CGFloat
    let gridHeight: CGFloat

    /// Largest square cell size such that all `count` cells fit in `width` x `height`.
    static func square(count: Int, width: CGFloat, height: CGFloat, spacing: CGFloat) -> YearGridLayout {
        let countF = CGFloat(count)
        var size: CGFloat = 0
        var columns: CGFloat = 0
        for candidate in stride(from: CGFloat(20), through: CGFloat(2), by: CGFloat(-0.5)) {
            let cols = floor((width + spacing) / (candidate + spacing))
            let rows = floor((height + spacing) / (candidate + spacing))
            if cols * rows >= countF {
                size = candidate
                columns = cols
                break
            }
        }
        if size <= 0 {
            size = 2
            columns = max(1, floor((width + spacing) / (size + spacing)))
        }
        let rows = Int(ceil(countF / columns))
        let columnsInt = Int(columns)
        let totalSlots = columnsInt * rows
        return YearGridLayout(
            size: size,
            columns: columnsInt,
            rows: rows,
            totalSlots: totalSlots,
            padFront: (totalSlots - count) / 2,
            gridWidth: columns * size + (columns - 1) * spacing,
            gridHeight: CGFloat(rows) * size + CGFloat(rows - 1) * spacing
        )
    }
}

// MARK: - App Entity (for widget configuration)

struct HabitEntity: AppEntity {
    static var defaultQuery = HabitQuery()

    let id: UUID
    let name: String
    let symbol: String
    let colorHex: String

    init(id: UUID, name: String, symbol: String, colorHex: String) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
    }

    init(habit: Habit) {
        self.init(id: habit.id, name: habit.name, symbol: habit.symbol, colorHex: habit.colorHex)
    }

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Habit"

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct HabitQuery: EntityQuery {
    func defaultResult() async -> HabitEntity? {
        await MainActor.run {
            let live = HabitData.shared.fetchHabits()
            HabitData.logger.log("defaultResult() live = \(live.count)")
            if let first = live.first {
                HabitMirror.update(with: live)
                return HabitEntity(habit: first)
            }
            let first = HabitMirror.allEntities().first
            HabitData.logger.log("defaultResult() mirror = \(String(describing: first?.name))")
            return first
        }
    }

    func entities(for identifiers: [HabitEntity.ID]) async throws -> [HabitEntity] {
        await MainActor.run {
            HabitData.logger.log("entities(for:) called with \(identifiers.count) ids: \(identifiers)")
            let live = HabitData.shared.fetchHabits()
            HabitData.logger.log("entities(for:) live fetch = \(live.count)")
            if !live.isEmpty {
                HabitMirror.update(with: live)
            }
            let resolved = identifiers.compactMap { id in
                live.first { $0.id == id }.map(HabitEntity.init) ?? HabitMirror.entity(id: id)
            }
            HabitData.logger.log("entities(for:) resolved = \(resolved.count) entities: \(resolved.map { $0.id })")
            return resolved
        }
    }

    func suggestedEntities() async throws -> [HabitEntity] {
        await MainActor.run {
            let live = HabitData.shared.fetchHabits()
            HabitData.logger.log("suggestedEntities() live fetch = \(live.count)")
            if !live.isEmpty {
                HabitMirror.update(with: live)
                return live.map(HabitEntity.init)
            }
            let mirror = HabitMirror.allEntities()
            HabitData.logger.log("suggestedEntities() mirror = \(mirror.count)")
            return mirror
        }
    }
}
