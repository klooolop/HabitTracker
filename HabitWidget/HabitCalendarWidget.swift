import WidgetKit
import SwiftUI
import AppIntents

struct HabitSelectionIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Habit widget"
    static var description = IntentDescription("Type the exact name of the habit this widget should show.")

    @Parameter(title: "Habit name")
    var habitName: String?

    init() {}

    init(habitName: String?) {
        self.habitName = habitName
    }
}

// MARK: - Entry

enum WidgetState: Sendable {
    case empty
    case loaded
}

struct MonthData: Sendable {
    let label: String
    let count: Int
    let total: Int
    let cells: [DayCell]
}

struct HabitWidgetEntry: TimelineEntry, Sendable {
    let date: Date
    let state: WidgetState
    let scheme: ColorScheme?
    let habitID: UUID
    let habitName: String
    let habitSymbol: String
    let habitColorHex: String
    let isQuantitative: Bool
    let doneToday: Bool
    let progressText: String
    let streak: Int
    let month: MonthData
    let yearCells: [DayCell]
    let yearLabel: String
    let todayCompleted: Int
    let todayTotal: Int

    static func prompt(_ state: WidgetState) -> HabitWidgetEntry {
        HabitWidgetEntry(
            date: .now,
            state: state,
            scheme: nil,
            habitID: UUID(),
            habitName: "",
            habitSymbol: "",
            habitColorHex: "FF9F0A",
            isQuantitative: false,
            doneToday: false,
            progressText: "",
            streak: 0,
            month: MonthData(label: "", count: 0, total: 0, cells: []),
            yearCells: [],
            yearLabel: "",
            todayCompleted: 0,
            todayTotal: 0
        )
    }

    static var placeholder: HabitWidgetEntry {
        let now = Date.now
        let calendar = Habit.calendar
        let total = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
        let monthLabel = now.formatted(.dateTime.month(.abbreviated))
        let cells = (1...total).map { DayCell(completed: $0 % 3 != 0, isFuture: false) }
        let monthData = MonthData(
            label: monthLabel,
            count: cells.filter { $0.completed }.count,
            total: total,
            cells: cells
        )
        return HabitWidgetEntry(
            date: now,
            state: .loaded,
            scheme: nil,
            habitID: UUID(),
            habitName: "Meditation",
            habitSymbol: "sparkles",
            habitColorHex: "34C759",
            isQuantitative: false,
            doneToday: true,
            progressText: "",
            streak: 6,
            month: monthData,
            yearCells: (0..<365).map { DayCell(completed: $0 % 3 != 0, isFuture: false) },
            yearLabel: String(calendar.component(.year, from: now)),
            todayCompleted: 3,
            todayTotal: 5
        )
    }
}

// MARK: - Provider

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HabitWidgetEntry {
        .placeholder
    }

    func snapshot(for configuration: HabitSelectionIntent, in context: Context) async -> HabitWidgetEntry {
        await makeEntry(for: configuration, family: context.family)
    }

    func timeline(for configuration: HabitSelectionIntent, in context: Context) async -> Timeline<HabitWidgetEntry> {
        let entry = await makeEntry(for: configuration, family: context.family)
        let nextUpdate = Habit.calendar.startOfDay(for: Date.now.addingDays(1))
        return Timeline(entries: [entry], policy: .after(nextUpdate))
    }

    private func makeEntry(for configuration: HabitSelectionIntent, family: WidgetFamily) async -> HabitWidgetEntry {
        await MainActor.run {
            let habits = HabitData.shared.fetchHabits()
            let configuredName = (configuration.habitName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard habits.count > 0 else { return .prompt(.empty) }

            let appearanceRaw = AppSettings.sharedDefaults?.string(forKey: AppSettings.appearanceKey)
            let themeRaw = AppSettings.sharedDefaults?.string(forKey: AppSettings.themeKey)
            let scheme = AppearanceMode.effectiveAppearance(appearanceRaw: appearanceRaw, themeRaw: themeRaw)

            let habit: Habit
            if configuredName.isEmpty {
                habit = habits[0]
            } else if let exact = habits.first(where: { $0.name.caseInsensitiveCompare(configuredName) == .orderedSame }) {
                habit = exact
            } else if let fuzzy = habits.first(where: { $0.name.range(of: configuredName, options: [.caseInsensitive, .diacriticInsensitive]) != nil }) {
                habit = fuzzy
            } else {
                habit = habits[0]
            }

            let today = Date.now.startOfDay
            let scheduledToday = habits.filter { $0.isScheduled(on: today) }
            let pool = scheduledToday.isEmpty ? habits : scheduledToday
            let todayCompleted = pool.filter { $0.isCompleted(on: today) || $0.isSkipped(on: today) }.count

            let calendar = Habit.calendar
            let now = Date.now
            let year = calendar.component(.year, from: now)
            let month = calendar.component(.month, from: now)

            var monthData = MonthData(label: "", count: 0, total: 0, cells: [])
            var yearCells: [DayCell] = []
            var yearLabel = ""

            switch family {
            case .systemSmall:
                monthData = Self.monthData(year: year, month: month, habit: habit, calendar: calendar, now: now)
            default:
                guard let yearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) else {
                    return .prompt(.empty)
                }
                let yearDayCount = calendar.range(of: .day, in: .year, for: yearStart)?.count ?? 365
                yearCells = (0..<yearDayCount).map { offset in
                    let day = yearStart.addingDays(offset)
                    let isFuture = day.startOfDay > now.startOfDay
                    return DayCell(
                        completed: habit.isCompleted(on: day),
                        isFuture: isFuture,
                        partialFraction: habit.isQuantitative ? habit.progress(on: day) : 0,
                        isSkipped: habit.isSkipped(on: day),
                        isFrozen: habit.isFrozen(on: day)
                    )
                }
                yearLabel = String(year)
            }

            return HabitWidgetEntry(
                date: now,
                state: .loaded,
                scheme: scheme,
                habitID: habit.id,
                habitName: habit.name,
                habitSymbol: habit.symbol,
                habitColorHex: habit.colorHex,
                isQuantitative: habit.isQuantitative,
                doneToday: habit.isCompleted(on: now),
                progressText: habit.isQuantitative ? habit.formattedProgress(on: now) : "",
                streak: habit.streak(asOf: now),
                month: monthData,
                yearCells: yearCells,
                yearLabel: yearLabel,
                todayCompleted: todayCompleted,
                todayTotal: pool.count
            )
        }
    }

    private static func monthData(
        year: Int,
        month: Int,
        habit: Habit,
        calendar: Calendar,
        now: Date
    ) -> MonthData {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1

        guard
            let firstDay = calendar.date(from: components),
            let range = calendar.range(of: .day, in: .month, for: firstDay)
        else {
            return MonthData(label: "?", count: 0, total: 0, cells: [])
        }

        let total = range.count
        let isCurrentMonth = calendar.isDate(firstDay, equalTo: now, toGranularity: .month)
        let todayDay = isCurrentMonth ? calendar.component(.day, from: now) : 0

        let cells = (1...total).map { day -> DayCell in
            guard let date = calendar.date(bySetting: .day, value: day, of: firstDay) else {
                return DayCell(completed: false, isFuture: false)
            }
            let isFuture: Bool
            if isCurrentMonth {
                isFuture = day > todayDay
            } else if firstDay > now {
                isFuture = true
            } else {
                isFuture = false
            }
            return DayCell(
                completed: habit.isCompleted(on: date),
                isFuture: isFuture,
                partialFraction: habit.isQuantitative ? habit.progress(on: date) : 0,
                isSkipped: habit.isSkipped(on: date),
                isFrozen: habit.isFrozen(on: date)
            )
        }

        return MonthData(
            label: firstDay.formatted(.dateTime.month(.abbreviated)),
            count: cells.filter { $0.completed }.count,
            total: total,
            cells: cells
        )
    }
}

// MARK: - Widget

struct HabitCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetConstants.kind,
            intent: HabitSelectionIntent.self,
            provider: Provider()
        ) { entry in
            HabitWidgetContainer(entry: entry)
        }
        .configurationDisplayName("Habit Calendar")
        .description("Interactive habit streak & heatmap — tap right from your Home Screen to check off.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryInline,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}

struct HabitWidgetContainer: View {
    let entry: HabitWidgetEntry

    private var background: Color {
        switch entry.scheme {
        case .dark:
            return Color(red: 0.09, green: 0.09, blue: 0.11)
        case .light:
            return Color(red: 0.96, green: 0.96, blue: 0.97)
        default:
            return Color(.systemGroupedBackground)
        }
    }

    var body: some View {
        Group {
            if let scheme = entry.scheme {
                HabitWidgetEntryView(entry: entry)
                    .environment(\.colorScheme, scheme)
            } else {
                HabitWidgetEntryView(entry: entry)
            }
        }
        .containerBackground(for: .widget) { background }
    }
}

// MARK: - Entry view

struct HabitWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitWidgetEntry

    var body: some View {
        switch entry.state {
        case .empty:
            promptState(
                icon: "checkmark.seal",
                title: "Add a habit",
                detail: "Open the Habits app to get started."
            )
        case .loaded:
            switch family {
            case .systemSmall:
                SmallMonthWidgetView(entry: entry)
            case .systemMedium, .systemLarge, .systemExtraLarge, .systemExtraLargePortrait:
                YearWidgetView(entry: entry)
            case .accessoryInline:
                Text("\(entry.todayCompleted)/\(entry.todayTotal) done today")
            case .accessoryCircular:
                AccessoryCircularView(entry: entry)
            case .accessoryRectangular:
                AccessoryRectangularView(entry: entry)
            @unknown default:
                YearWidgetView(entry: entry)
            }
        }
    }

    private func promptState(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Shared bits

private func cellFill(for cell: DayCell, color: Color, scheme: ColorScheme) -> Color {
    if cell.completed { return color }
    if cell.isFrozen { return Color.cyan.opacity(0.75) }
    if cell.isSkipped { return Color.secondary.opacity(0.32) }
    if cell.partialFraction > 0 { return color.opacity(0.28 + 0.45 * cell.partialFraction) }
    if cell.isFuture { return color.opacity(0.06) }
    switch scheme {
    case .dark:
        return Color.white.opacity(0.18)
    default:
        return Color.black.opacity(0.09)
    }
}

struct HabitHeaderView: View {
    let entry: HabitWidgetEntry
    var showStreak = true

    private var color: Color { Color(hex: entry.habitColorHex) }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: entry.habitSymbol)
                .font(.caption2)
                .foregroundStyle(color)
            Text(entry.habitName)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if showStreak && entry.streak > 0 {
                Label("\(entry.streak)", systemImage: "flame.fill")
                    .font(.system(.caption2, design: .rounded, weight: .semibold))
                    .foregroundStyle(.orange)
            }
        }
    }
}

// MARK: - Small: this month + interactive check-off

struct SmallMonthWidgetView: View {
    let entry: HabitWidgetEntry
    @Environment(\.colorScheme) private var systemScheme

    private var color: Color { Color(hex: entry.habitColorHex) }
    private var scheme: ColorScheme { entry.scheme ?? systemScheme }
    private let columns = Array(repeating: GridItem(.flexible(minimum: 10, maximum: 18), spacing: 3), count: 7)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(entry.month.label)
                    .font(.system(.caption, design: .rounded, weight: .bold))
                Text("\(entry.month.count)")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
                    .foregroundStyle(color)
                Spacer(minLength: 0)
                if entry.isQuantitative {
                    Button(intent: IncrementHabitIntent(habitID: entry.habitID)) {
                        Image(systemName: entry.doneToday ? "checkmark.circle.fill" : "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(color)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: ToggleHabitIntent(habitID: entry.habitID)) {
                        Image(systemName: entry.doneToday ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 18))
                            .foregroundStyle(entry.doneToday ? color : .secondary.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                }
            }

            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(Array(entry.month.cells.enumerated()), id: \.offset) { _, cell in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(cellFill(for: cell, color: color, scheme: scheme))
                        .aspectRatio(1, contentMode: .fit)
                }
            }

            Spacer(minLength: 0)

            HabitHeaderView(entry: entry)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Medium: the year + interactive check-off

struct YearWidgetView: View {
    let entry: HabitWidgetEntry
    @Environment(\.colorScheme) private var systemScheme

    private var color: Color { Color(hex: entry.habitColorHex) }
    private var scheme: ColorScheme { entry.scheme ?? systemScheme }
    private let spacing: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: entry.habitSymbol)
                    .font(.caption)
                    .foregroundStyle(color)
                Text(entry.habitName)
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if entry.isQuantitative && !entry.progressText.isEmpty {
                    Text(entry.progressText)
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if !entry.yearLabel.isEmpty {
                    Text(entry.yearLabel)
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                if entry.streak > 0 {
                    Label("\(entry.streak)", systemImage: "flame.fill")
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(.orange)
                }
                if entry.isQuantitative {
                    Button(intent: IncrementHabitIntent(habitID: entry.habitID)) {
                        Image(systemName: entry.doneToday ? "checkmark.circle.fill" : "plus.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(color)
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(intent: ToggleHabitIntent(habitID: entry.habitID)) {
                        Image(systemName: entry.doneToday ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20))
                            .foregroundStyle(entry.doneToday ? color : .secondary.opacity(0.6))
                    }
                    .buttonStyle(.plain)
                }
            }

            GeometryReader { geo in
                let layout = YearGridLayout.square(
                    count: entry.yearCells.count,
                    width: geo.size.width,
                    height: geo.size.height,
                    spacing: spacing
                )
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(layout.size), spacing: spacing), count: layout.columns),
                    spacing: spacing
                ) {
                    ForEach(0..<layout.totalSlots, id: \.self) { index in
                        if index >= layout.padFront, index - layout.padFront < entry.yearCells.count {
                            let cell = entry.yearCells[index - layout.padFront]
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(cellFill(for: cell, color: color, scheme: scheme))
                                .frame(width: layout.size, height: layout.size)
                        } else {
                            Color.clear
                                .frame(width: layout.size, height: layout.size)
                        }
                    }
                }
                .frame(width: layout.gridWidth, height: layout.gridHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Accessory (lock screen)

struct AccessoryCircularView: View {
    let entry: HabitWidgetEntry

    private var color: Color { Color(hex: entry.habitColorHex) }
    private var fraction: Double {
        entry.todayTotal == 0 ? 0 : Double(entry.todayCompleted) / Double(entry.todayTotal)
    }

    var body: some View {
        ZStack {
            ProgressRing(progress: fraction, color: color, lineWidth: 6)
            Text("\(entry.todayCompleted)")
                .font(.system(.footnote, design: .rounded, weight: .bold))
        }
        .padding(4)
    }
}

struct AccessoryRectangularView: View {
    let entry: HabitWidgetEntry

    private var color: Color { Color(hex: entry.habitColorHex) }
    private var fraction: Double {
        entry.todayTotal == 0 ? 0 : Double(entry.todayCompleted) / Double(entry.todayTotal)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Today")
                .font(.headline)
            HStack(spacing: 10) {
                ProgressRing(progress: fraction, color: color, lineWidth: 4)
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.todayCompleted) of \(entry.todayTotal) habits done")
                        .font(.subheadline.weight(.semibold))
                    Text(fraction >= 1 ? "All done — great job!" : "\(entry.todayTotal - entry.todayCompleted) to go")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
