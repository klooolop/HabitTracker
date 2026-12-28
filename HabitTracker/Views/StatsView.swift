import SwiftUI
import SwiftData
import Charts

private enum StatsRange: Int, CaseIterable, Identifiable {
    case week = 7
    case month = 30
    case quarter = 90
    var id: Int { rawValue }
    var label: String { "\(rawValue)D" }
}

private struct DayStat: Identifiable {
    let date: Date
    let count: Int
    var id: Date { date }
}

private struct WeekdayOverview: Identifiable {
    let weekday: Int
    let label: String
    let rate: Double
    var id: Int { weekday }
}

struct StatsView: View {
    @Query(sort: \Habit.sortOrder) private var allHabits: [Habit]

    @AppStorage(AppSettings.themeKey, store: AppSettings.sharedDefaults)
    private var themeRaw = AppTheme.standard.rawValue

    @State private var range: StatsRange = .month

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .standard }
    private var habits: [Habit] { allHabits.filter { !$0.isArchived } }

    private var dayStats: [DayStat] {
        guard !habits.isEmpty else { return [] }
        return (0..<range.rawValue).map { offset in
            let day = Date.now.addingDays(-(range.rawValue - 1 - offset)).startOfDay
            let count = habits.filter { $0.isCompleted(on: day) }.count
            return DayStat(date: day, count: count)
        }
    }

    private var totalCompletionsInRange: Int {
        dayStats.reduce(0) { $0 + $1.count }
    }

    private var averageScore: Int {
        guard !habits.isEmpty else { return 0 }
        return habits.map { $0.consistencyScore(asOf: .now) }.reduce(0, +) / habits.count
    }

    private var bestCurrentStreak: Int {
        habits.map { $0.streak(asOf: .now) }.max() ?? 0
    }

    private var allTimeBestStreak: Int {
        habits.map { $0.longestStreak() }.max() ?? 0
    }

    private var overallWeekdayData: [WeekdayOverview] {
        let shortLabels = ["", "S", "M", "T", "W", "T", "F", "S"]
        let ordered = [2, 3, 4, 5, 6, 7, 1]
        guard !habits.isEmpty else { return [] }
        return ordered.map { wd in
            let avg = habits.map { $0.weekdayRates(days: 90)[wd] ?? 0 }.reduce(0, +) / Double(habits.count)
            return WeekdayOverview(weekday: wd, label: shortLabels[wd], rate: avg * 100)
        }
    }

    private var smartInsights: [String] {
        guard !habits.isEmpty else { return [] }
        var insights: [String] = []
        let names = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

        if let best = overallWeekdayData.max(by: { $0.rate < $1.rate }), best.rate > 0 {
            insights.append("Strongest day: \(names[best.weekday]) at \(Int(best.rate.rounded()))% completion.")
        }
        if let weakest = overallWeekdayData.min(by: { $0.rate < $1.rate }),
           let best = overallWeekdayData.max(by: { $0.rate < $1.rate }),
           best.rate - weakest.rate >= 15 {
            insights.append("\(names[weakest.weekday]) dips to \(Int(weakest.rate.rounded()))% — try scheduling habits earlier that day.")
        }
        if let closest = habits
            .filter({ $0.schedule != .weeklyTarget && $0.streak(asOf: .now) > 0 })
            .map({ h -> (Habit, Int) in
                let s = h.streak(asOf: .now)
                return (h, HabitMilestone.next(after: s) - s)
            })
            .min(by: { $0.1 < $1.1 }), closest.1 <= 5 {
            let target = closest.0.streak(asOf: .now) + closest.1
            insights.append("\(closest.0.name) is \(closest.1) day\(closest.1 == 1 ? "" : "s") from a \(target)-day milestone!")
        }
        let thisWeek = habits.reduce(0) { $0 + $1.completionCount(in: .lastNDays(7)) }
        let lastWeekEnd = Date.now.addingDays(-7).startOfDay
        let lastWeekStart = lastWeekEnd.addingDays(-6)
        let prevWeek = habits.reduce(0) { $0 + $1.completionCount(in: lastWeekStart...lastWeekEnd) }
        if prevWeek > 0 {
            let delta = Int(((Double(thisWeek - prevWeek) / Double(prevWeek)) * 100).rounded())
            if delta > 0 {
                insights.append("Up \(delta)% vs last week — great momentum!")
            } else if delta < -10 {
                insights.append("Down \(abs(delta))% vs last week — aim for one quick win today.")
            }
        }
        return insights
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()
                LinearGradient(
                    colors: [theme.backgroundTint.opacity(0.08), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if habits.isEmpty {
                    EmptyStateView(
                        symbol: "chart.bar.xaxis",
                        title: "No data yet",
                        message: "Create habits and start checking them off to see trends, heatmaps, and insights."
                    )
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            Picker("Range", selection: $range) {
                                ForEach(StatsRange.allCases) { r in
                                    Text(r.label).tag(r)
                                }
                            }
                            .pickerStyle(.segmented)

                            summaryCard
                            if !smartInsights.isEmpty {
                                insightsCard
                            }
                            trendChartCard
                            combinedHeatmapCard
                            weekdayDistributionCard
                            milestonesCard
                            habitBreakdownCard
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 110)
                    }
                }
            }
            .navigationTitle("Stats")
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habit: habit)
            }
        }
    }

    private var summaryCard: some View {
        HStack(spacing: 8) {
            summaryItem(value: "\(averageScore)%", label: "consistency", symbol: "gauge.with.dots.needle.67percent", tint: theme.accent)
            Divider().frame(height: 40)
            summaryItem(value: "\(totalCompletionsInRange)", label: "\(range.rawValue)d check-ins", symbol: "checkmark.circle.fill", tint: .green)
            Divider().frame(height: 40)
            summaryItem(value: "\(bestCurrentStreak)", label: "best streak", symbol: "flame.fill", tint: .orange)
            Divider().frame(height: 40)
            summaryItem(value: "\(allTimeBestStreak)", label: "record", symbol: "trophy.fill", tint: .yellow)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func summaryItem(value: String, label: String, symbol: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(.headline, design: .rounded, weight: .bold))
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var insightsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Insights", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(theme.accent)
            ForEach(smartInsights, id: \.self) { text in
                HStack(alignment: .top, spacing: 8) {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 6, height: 6)
                        .padding(.top, 6)
                    Text(text)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var trendChartCard: some View {
        let avg = dayStats.isEmpty ? 0.0 : Double(totalCompletionsInRange) / Double(dayStats.count)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Last \(range.rawValue) days")
                    .font(.headline)
                Spacer()
                Text(String(format: "%.1f / day avg", avg))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Chart {
                ForEach(dayStats) { day in
                    BarMark(
                        x: .value("Day", day.date, unit: .day),
                        y: .value("Completed", day.count)
                    )
                    .foregroundStyle(
                        day.date.startOfDay == Date.now.startOfDay
                            ? AnyShapeStyle(theme.accent)
                            : AnyShapeStyle(theme.accent.opacity(0.45))
                    )
                    .cornerRadius(range == .week ? 6 : 2)
                }
                if avg > 0 {
                    RuleMark(y: .value("Avg", avg))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(.secondary.opacity(0.6))
                }
            }
            .chartXAxis {
                if range == .week {
                    AxisMarks(values: .stride(by: .day)) {
                        AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                    }
                } else {
                    AxisMarks(values: .stride(by: range == .month ? .weekOfYear : .month)) {
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated), centered: true)
                    }
                }
            }
            .frame(height: 150)
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var combinedHeatmapCard: some View {
        let weeks = 16
        let today = Date.now.startOfDay
        let start = today.startOfWeek(firstWeekday: AppSettings.effectiveFirstWeekday).addingDays(-(weeks - 1) * 7)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Activity heatmap")
                    .font(.headline)
                Spacer()
                Text("Last 16 weeks")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(0..<weeks, id: \.self) { w in
                        VStack(spacing: 4) {
                            ForEach(0..<7, id: \.self) { d in
                                let day = start.addingDays(w * 7 + d)
                                let isFuture = day > today
                                let done = habits.filter { $0.isCompleted(on: day) }.count
                                let frac = habits.isEmpty ? 0 : Double(done) / Double(habits.count)
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .fill(heatmapColor(fraction: frac, isFuture: isFuture))
                                    .frame(width: 15, height: 15)
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func heatmapColor(fraction: Double, isFuture: Bool) -> Color {
        if isFuture { return theme.accent.opacity(0.05) }
        if fraction <= 0 { return Color.secondary.opacity(0.14) }
        return theme.accent.opacity(0.25 + 0.75 * fraction)
    }

    private var weekdayDistributionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Consistency by weekday")
                .font(.headline)
            Chart(overallWeekdayData) { item in
                BarMark(
                    x: .value("Weekday", "\(item.weekday)"),
                    y: .value("Rate", item.rate)
                )
                .foregroundStyle(theme.accent.gradient)
                .cornerRadius(6)
            }
            .chartYScale(domain: 0...100)
            .chartXAxis {
                AxisMarks { value in
                    if let raw = value.as(String.self), let wd = Int(raw),
                       let stat = overallWeekdayData.first(where: { $0.weekday == wd }) {
                        AxisValueLabel { Text(stat.label) }
                    }
                }
            }
            .frame(height: 120)
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var milestonesCard: some View {
        let best = allTimeBestStreak
        return VStack(alignment: .leading, spacing: 12) {
            Text("Milestones")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach([7, 14, 21, 30, 50, 66, 100, 365], id: \.self) { m in
                        let unlocked = best >= m
                        VStack(spacing: 6) {
                            Image(systemName: HabitMilestone.symbol(for: m))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(unlocked ? .white : .secondary)
                                .frame(width: 46, height: 46)
                                .background(
                                    unlocked
                                        ? AnyShapeStyle(theme.accent.gradient)
                                        : AnyShapeStyle(Color(.tertiarySystemFill)),
                                    in: Circle()
                                )
                            Text("\(m)d")
                                .font(.system(.caption, design: .rounded, weight: .bold))
                                .foregroundStyle(unlocked ? .primary : .secondary)
                            Text(HabitMilestone.title(for: m))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(width: 68)
                        .opacity(unlocked ? 1 : 0.6)
                    }
                }
            }
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var habitBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Per habit · last \(range.rawValue) days")
                .font(.headline)

            ForEach(habits) { habit in
                let rate = habit.completionRate(days: range.rawValue)
                let color = Color(hex: habit.colorHex)
                let current = habit.streak(asOf: .now)
                let best = habit.longestStreak()
                let score = habit.consistencyScore(asOf: .now)

                NavigationLink(value: habit) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            SymbolSquare(symbol: habit.symbol, color: color, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(habit.name)
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.primary)
                                HStack(spacing: 6) {
                                    if current > 0 {
                                        Label("\(current)\(habit.schedule == .weeklyTarget ? "wk" : "d")", systemImage: "flame.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                    if best > 0 {
                                        Text("best \(best)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text("· score \(score)%")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text("\(Int((rate * 100).rounded()))%")
                                .font(.system(.subheadline, design: .rounded, weight: .bold))
                                .foregroundStyle(color)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(color.opacity(0.15))
                                Capsule().fill(color.gradient)
                                    .frame(width: geo.size.width * min(1, rate))
                            }
                        }
                        .frame(height: 7)
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: rate)
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
