import WidgetKit
import SwiftUI
import AppIntents

struct TodayHabitSnapshot: Identifiable, Sendable {
    let id: UUID
    let name: String
    let symbol: String
    let colorHex: String
    let isQuantitative: Bool
    let done: Bool
    let progressText: String
    let streak: Int
}

struct TodayOverviewEntry: TimelineEntry, Sendable {
    let date: Date
    let scheme: ColorScheme?
    let accentHex: String
    let completed: Int
    let total: Int
    let habits: [TodayHabitSnapshot]

    static var placeholder: TodayOverviewEntry {
        TodayOverviewEntry(
            date: .now,
            scheme: nil,
            accentHex: "FF6B1A",
            completed: 2,
            total: 4,
            habits: [
                .init(id: UUID(), name: "Hydration", symbol: "drop.fill", colorHex: "32ADE6", isQuantitative: true, done: true, progressText: "8/8", streak: 5),
                .init(id: UUID(), name: "Meditation", symbol: "sparkles", colorHex: "AF52DE", isQuantitative: false, done: true, progressText: "", streak: 12),
                .init(id: UUID(), name: "Read", symbol: "book.fill", colorHex: "34C759", isQuantitative: true, done: false, progressText: "10/20", streak: 3),
                .init(id: UUID(), name: "Workout", symbol: "dumbbell.fill", colorHex: "FF6B1A", isQuantitative: false, done: false, progressText: "", streak: 7)
            ]
        )
    }
}

struct TodayOverviewProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayOverviewEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayOverviewEntry) -> Void) {
        Task { @MainActor in
            completion(Self.buildEntry())
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayOverviewEntry>) -> Void) {
        Task { @MainActor in
            let entry = Self.buildEntry()
            let nextUpdate = Habit.calendar.startOfDay(for: Date.now.addingDays(1))
            completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
        }
    }

    @MainActor
    private static func buildEntry() -> TodayOverviewEntry {
        let now = Date.now
        let appearanceRaw = AppSettings.sharedDefaults?.string(forKey: AppSettings.appearanceKey)
        let themeRaw = AppSettings.sharedDefaults?.string(forKey: AppSettings.themeKey)
        let scheme = AppearanceMode.effectiveAppearance(appearanceRaw: appearanceRaw, themeRaw: themeRaw)
        let theme = AppTheme(rawValue: themeRaw ?? AppTheme.standard.rawValue) ?? .standard

        let all = HabitData.shared.fetchHabits()
        let scheduled = all.filter { $0.isScheduled(on: now) }
        let pool = scheduled.isEmpty ? all : scheduled
        let doneCount = pool.filter { $0.isCompleted(on: now) || $0.isSkipped(on: now) }.count

        let sorted = pool.sorted { a, b in
            let aDone = a.isCompleted(on: now) || a.isSkipped(on: now)
            let bDone = b.isCompleted(on: now) || b.isSkipped(on: now)
            if aDone != bDone { return !aDone }
            return a.sortOrder < b.sortOrder
        }

        let snapshots = sorted.prefix(6).map { h in
            TodayHabitSnapshot(
                id: h.id,
                name: h.name,
                symbol: h.symbol,
                colorHex: h.colorHex,
                isQuantitative: h.isQuantitative,
                done: h.isCompleted(on: now),
                progressText: h.isQuantitative ? h.formattedProgress(on: now) : "",
                streak: h.streak(asOf: now)
            )
        }

        return TodayOverviewEntry(
            date: now,
            scheme: scheme,
            accentHex: theme.accent.hexString,
            completed: doneCount,
            total: pool.count,
            habits: snapshots
        )
    }
}

struct TodayOverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetConstants.todayOverviewKind, provider: TodayOverviewProvider()) { entry in
            TodayOverviewContainer(entry: entry)
        }
        .configurationDisplayName("Today Overview")
        .description("See today's progress ring and check off your habits directly from the Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct TodayOverviewContainer: View {
    let entry: TodayOverviewEntry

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
                TodayOverviewView(entry: entry)
                    .environment(\.colorScheme, scheme)
            } else {
                TodayOverviewView(entry: entry)
            }
        }
        .containerBackground(for: .widget) { background }
    }
}

private struct TodayOverviewView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayOverviewEntry

    private var accent: Color { Color(hex: entry.accentHex) }
    private var fraction: Double {
        entry.total == 0 ? 0 : Double(entry.completed) / Double(entry.total)
    }

    var body: some View {
        if entry.total == 0 {
            VStack(spacing: 6) {
                Image(systemName: "checkmark.seal")
                    .font(.title2)
                    .foregroundStyle(.tertiary)
                Text("No habits yet")
                    .font(.headline)
                Text("Open Habits to add one.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                listView(maxItems: 3)
            default:
                listView(maxItems: 6)
            }
        }
    }

    private var smallView: some View {
        VStack(spacing: 8) {
            ZStack {
                ProgressRing(progress: fraction, color: fraction >= 1 ? .green : accent, lineWidth: 8)
                    .frame(width: 68, height: 68)
                VStack(spacing: 0) {
                    Text("\(entry.completed)")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                    Text("of \(entry.total)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
            Text(fraction >= 1 ? "All done!" : "\(entry.total - entry.completed) left today")
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(fraction >= 1 ? .green : .primary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func listView(maxItems: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    ProgressRing(progress: fraction, color: fraction >= 1 ? .green : accent, lineWidth: 4.5)
                        .frame(width: 28, height: 28)
                    Text("\(Int((fraction * 100).rounded()))")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Today")
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                    Text("\(entry.completed)/\(entry.total) done")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if fraction >= 1 {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.green)
                        .font(.caption.weight(.bold))
                }
            }

            VStack(spacing: 7) {
                ForEach(entry.habits.prefix(maxItems)) { habit in
                    habitRow(habit)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func habitRow(_ habit: TodayHabitSnapshot) -> some View {
        let color = Color(hex: habit.colorHex)
        return HStack(spacing: 8) {
            Image(systemName: habit.symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 20, height: 20)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

            Text(habit.name)
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(habit.done ? .secondary : .primary)
                .strikethrough(habit.done)

            Spacer(minLength: 0)

            if habit.isQuantitative && !habit.progressText.isEmpty {
                Text(habit.progressText)
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            } else if habit.streak > 0 {
                Text("\(habit.streak)🔥")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            if habit.isQuantitative {
                Button(intent: IncrementHabitIntent(habitID: habit.id)) {
                    Image(systemName: habit.done ? "checkmark.circle.fill" : "plus.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(color)
                }
                .buttonStyle(.plain)
            } else {
                Button(intent: ToggleHabitIntent(habitID: habit.id)) {
                    Image(systemName: habit.done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18))
                        .foregroundStyle(habit.done ? color : .secondary.opacity(0.55))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
