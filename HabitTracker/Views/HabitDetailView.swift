import SwiftUI
import SwiftData
import Charts
import WidgetKit

private enum CalendarMode: String, CaseIterable, Identifiable {
    case month = "Month"
    case year = "Year"
    var id: String { rawValue }
}

private struct DayEditTarget: Identifiable {
    let date: Date
    var id: String { date.dayKey }
}

private struct WeekdayStat: Identifiable {
    let weekday: Int
    let label: String
    let rate: Double
    var id: Int { weekday }
}

struct HabitDetailView: View {
    @Environment(\.modelContext) private var context
    let habit: Habit

    @AppStorage(AppSettings.themeKey, store: AppSettings.sharedDefaults)
    private var themeRaw = AppTheme.standard.rawValue

    @State private var showEdit = false
    @State private var showTimer = false
    @State private var calendarMode: CalendarMode = .year
    @State private var displayedMonth: Date = Date.now.monthStart
    @State private var editDay: DayEditTarget? = nil
    @State private var showNoteSheet = false
    @State private var noteDraft = ""

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .standard }
    private var color: Color { Color(hex: habit.colorHex) }
    private var currentStreak: Int { habit.streak(asOf: .now) }
    private var bestStreak: Int { habit.longestStreak() }
    private var consistency: Int { habit.consistencyScore(asOf: .now) }

    private var nextMilestone: Int { HabitMilestone.next(after: currentStreak) }
    private var previousMilestone: Int { HabitMilestone.values.last { $0 <= currentStreak } ?? 0 }
    private var milestoneProgress: Double {
        let span = max(1, nextMilestone - previousMilestone)
        return min(1, max(0, Double(currentStreak - previousMilestone) / Double(span)))
    }

    private var yearDates: [Date] {
        let calendar = Habit.calendar
        let year = calendar.component(.year, from: .now)
        guard let yearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) else {
            return []
        }
        let count = calendar.range(of: .day, in: .year, for: yearStart)?.count ?? 365
        return (0..<count).map { yearStart.addingDays($0) }
    }

    private var weekdayData: [WeekdayStat] {
        let rates = habit.weekdayRates(days: 90)
        let labels = ["", "S", "M", "T", "W", "T", "F", "S"]
        let ordered = [2, 3, 4, 5, 6, 7, 1]
        return ordered.map { wd in
            WeekdayStat(weekday: wd, label: labels[wd], rate: (rates[wd] ?? 0) * 100)
        }
    }

    private var totalDisplayValue: String {
        if habit.isQuantitative {
            return habit.formattedValue(habit.totalLoggedValue())
        }
        return "\(Set(habit.completedDates).count)"
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            LinearGradient(
                colors: [color.opacity(0.10), theme.backgroundTint.opacity(0.05), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    headerCard
                    quickActionsBar
                    statsCard
                    if habit.schedule != .weeklyTarget {
                        milestoneCard
                    }
                    calendarCard
                    weekdayChartCard
                    notesCard
                }
                .padding(.horizontal)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showEdit = true
                } label: {
                    Image(systemName: "pencil")
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            AddHabitView(habitToEdit: habit)
        }
        .sheet(isPresented: $showTimer) {
            FocusTimerView(habit: habit, date: .now)
        }
        .sheet(item: $editDay) { target in
            DayEditSheet(habit: habit, date: target.date) {
                persist()
            }
        }
        .sheet(isPresented: $showNoteSheet) {
            QuickNoteSheet(habitName: habit.name, date: .now, text: $noteDraft) {
                habit.setNote(noteDraft, on: .now)
                persist()
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                SymbolSquare(symbol: habit.symbol, color: color, size: 64, filled: true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(habit.name)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                    if currentStreak > 0 {
                        let unit = habit.schedule == .weeklyTarget ? "week" : "day"
                        Label("\(currentStreak)-\(unit) current streak", systemImage: "flame.fill")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.orange)
                    } else {
                        Text("No active streak yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 6) {
                        CompactBadge(text: habit.scheduleSummary, icon: "calendar", tint: color)
                        CompactBadge(text: habit.timeOfDay.label, icon: habit.timeOfDay.icon, tint: habit.timeOfDay.tint)
                        if !habit.category.isEmpty {
                            CompactBadge(text: habit.category, tint: .secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            if !habit.motivation.isEmpty {
                Text("“\(habit.motivation)”")
                    .font(.subheadline.italic())
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var quickActionsBar: some View {
        HStack(spacing: 10) {
            actionButton(
                title: habit.isCompleted(on: .now) ? "Done" : "Log Today",
                icon: habit.isCompleted(on: .now) ? "checkmark.circle.fill" : "plus.circle.fill",
                tint: habit.isCompleted(on: .now) ? .green : color
            ) {
                withAnimation {
                    if habit.isQuantitative {
                        habit.increment(on: .now)
                    } else {
                        habit.toggle(on: .now)
                    }
                }
                persist()
            }

            actionButton(title: "Timer", icon: "timer", tint: .purple) {
                showTimer = true
            }

            actionButton(title: "Note", icon: "note.text", tint: .blue) {
                noteDraft = habit.note(on: .now)
                showNoteSheet = true
            }

            actionButton(
                title: habit.isSkipped(on: .now) ? "Unskip" : "Skip",
                icon: "forward.fill",
                tint: .secondary
            ) {
                withAnimation { habit.toggleSkip(on: .now) }
                persist()
            }
        }
    }

    private func actionButton(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var statsCard: some View {
        HStack(spacing: 8) {
            statItem(value: "\(currentStreak)", label: "streak", symbol: "flame.fill", tint: .orange)
            Divider().frame(height: 40)
            statItem(value: "\(bestStreak)", label: "best", symbol: "trophy.fill", tint: .yellow)
            Divider().frame(height: 40)
            statItem(value: totalDisplayValue, label: habit.isQuantitative ? "total" : "days", symbol: "checkmark.circle.fill", tint: .green)
            Divider().frame(height: 40)
            statItem(value: "\(consistency)%", label: "score", symbol: "gauge.with.dots.needle.67percent", tint: color)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func statItem(value: String, label: String, symbol: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var milestoneCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Next milestone: \(HabitMilestone.title(for: nextMilestone))", systemImage: HabitMilestone.symbol(for: nextMilestone))
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                Spacer()
                Text("\(currentStreak)/\(nextMilestone)d")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .foregroundStyle(color)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.14))
                    Capsule().fill(color.gradient)
                        .frame(width: geo.size.width * milestoneProgress)
                }
            }
            .frame(height: 8)
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var calendarCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Picker("View", selection: $calendarMode) {
                    ForEach(CalendarMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 150)

                Spacer()

                Text("Tap any day to edit")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            if calendarMode == .month {
                monthCalendarGrid
            } else {
                yearGrid
            }

            HStack(spacing: 12) {
                legendDot(color: color, label: "Done")
                legendDot(color: color.opacity(0.45), label: "Partial")
                legendDot(color: .cyan.opacity(0.75), label: "Frozen")
                legendDot(color: .secondary.opacity(0.45), label: "Rest")
                Spacer()
            }
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var monthCalendarGrid: some View {
        let cal = Habit.calendar
        let range = cal.range(of: .day, in: .month, for: displayedMonth) ?? 1..<31
        let firstWD = cal.component(.weekday, from: displayedMonth)
        let leadingBlanks = (firstWD - AppSettings.effectiveFirstWeekday + 7) % 7
        let orderedLabels = (0..<7).map { offset -> String in
            let wd = ((AppSettings.effectiveFirstWeekday - 1 + offset) % 7) + 1
            return ["", "S", "M", "T", "W", "T", "F", "S"][wd]
        }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        return VStack(spacing: 10) {
            HStack {
                Button {
                    displayedMonth = displayedMonth.addingMonths(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(.quaternary.opacity(0.5), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()
                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                Spacer()

                Button {
                    displayedMonth = displayedMonth.addingMonths(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .frame(width: 28, height: 28)
                        .background(.quaternary.opacity(0.5), in: Circle())
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<7, id: \.self) { idx in
                    Text(orderedLabels[idx])
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                ForEach(0..<leadingBlanks, id: \.self) { _ in
                    Color.clear.frame(height: 36)
                }
                ForEach(Array(range), id: \.self) { dayNum in
                    let dayDate = cal.date(bySetting: .day, value: dayNum, of: displayedMonth) ?? displayedMonth
                    let status = habit.dayStatus(on: dayDate)
                    let hasNote = !habit.note(on: dayDate).isEmpty

                    Button {
                        editDay = DayEditTarget(date: dayDate)
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(cellColor(for: status))
                                .frame(height: 36)
                                .overlay {
                                    Text("\(dayNum)")
                                        .font(.system(.caption, design: .rounded, weight: dayDate.isToday ? .bold : .medium))
                                        .foregroundStyle(textColor(for: status))
                                }
                                .overlay {
                                    if dayDate.isToday {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(color, lineWidth: 2)
                                    }
                                }
                            if hasNote {
                                Circle()
                                    .fill(Color.primary.opacity(0.7))
                                    .frame(width: 5, height: 5)
                                    .padding(4)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(dayDate.startOfDay > Date.now.startOfDay)
                }
            }
        }
    }

    private var yearGrid: some View {
        let dates = yearDates
        return GeometryReader { geo in
            let layout = YearGridLayout.square(
                count: dates.count,
                width: geo.size.width,
                height: geo.size.height,
                spacing: 2
            )
            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(layout.size), spacing: 2), count: layout.columns),
                spacing: 2
            ) {
                ForEach(0..<layout.totalSlots, id: \.self) { index in
                    if index >= layout.padFront, index - layout.padFront < dates.count {
                        let date = dates[index - layout.padFront]
                        let status = habit.dayStatus(on: date)
                        Button {
                            if date.startOfDay <= Date.now.startOfDay {
                                editDay = DayEditTarget(date: date)
                            }
                        } label: {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(cellColor(for: status))
                                .frame(width: layout.size, height: layout.size)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(width: layout.size, height: layout.size)
                    }
                }
            }
            .frame(width: layout.gridWidth, height: layout.gridHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 230)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var weekdayChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Best days (last 90d)")
                    .font(.headline)
                Spacer()
                if let best = weekdayData.max(by: { $0.rate < $1.rate }), best.rate > 0 {
                    Text("\(best.label): \(Int(best.rate.rounded()))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(color)
                }
            }
            Chart(weekdayData) { item in
                BarMark(
                    x: .value("Day", "\(item.weekday)"),
                    y: .value("Rate", item.rate)
                )
                .foregroundStyle(color.gradient)
                .cornerRadius(6)
            }
            .chartYScale(domain: 0...100)
            .chartXAxis {
                AxisMarks { value in
                    if let raw = value.as(String.self), let wd = Int(raw),
                       let stat = weekdayData.first(where: { $0.weekday == wd }) {
                        AxisValueLabel { Text(stat.label) }
                    }
                }
            }
            .frame(height: 120)
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var notesCard: some View {
        let entries = habit.recentNotes(limit: 8)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Notes journal")
                    .font(.headline)
                Spacer()
                Button {
                    noteDraft = habit.note(on: .now)
                    showNoteSheet = true
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                }
            }

            if entries.isEmpty {
                Text("Capture quick reflections on how this habit went.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entries, id: \.date) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(color)
                        Text(item.text)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding(18)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func cellColor(for status: DayStatus) -> Color {
        switch status {
        case .completed: return color
        case .partial(let p): return color.opacity(0.25 + 0.5 * p)
        case .frozen: return Color.cyan.opacity(0.75)
        case .skipped: return Color.secondary.opacity(0.32)
        case .notScheduled: return Color.secondary.opacity(0.08)
        case .future: return color.opacity(0.05)
        case .missed: return color.opacity(0.14)
        }
    }

    private func textColor(for status: DayStatus) -> Color {
        switch status {
        case .completed, .frozen: return .white
        case .future: return .secondary.opacity(0.45)
        default: return .primary
        }
    }

    private func persist() {
        try? context.save()
        HabitMirror.refreshFromStore(context)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

private struct DayEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    let habit: Habit
    let date: Date
    let onChanged: () -> Void

    @State private var noteText: String = ""
    @State private var valueDraft: Double = 0

    private var color: Color { Color(hex: habit.colorHex) }

    var body: some View {
        NavigationStack {
            Form {
                Section(date.formatted(.dateTime.weekday(.wide).month(.wide).day().year())) {
                    if habit.isQuantitative {
                        Stepper(value: $valueDraft, in: 0...(habit.effectiveTarget * 5), step: habit.effectiveStep) {
                            HStack {
                                Text("Logged value")
                                Spacer()
                                Text(habit.formattedValue(valueDraft))
                                    .fontWeight(.bold)
                                    .foregroundStyle(color)
                            }
                        }
                        Button("Set to target (\(habit.formattedValue(habit.effectiveTarget)))") {
                            valueDraft = habit.effectiveTarget
                        }
                    } else {
                        Toggle("Completed", isOn: Binding(
                            get: { valueDraft >= 1 },
                            set: { valueDraft = $0 ? 1 : 0 }
                        ))
                        .tint(color)
                    }

                    Button {
                        habit.toggleSkip(on: date)
                        onChanged()
                        dismiss()
                    } label: {
                        Label(habit.isSkipped(on: date) ? "Remove rest day" : "Mark as rest / skip day", systemImage: "forward.fill")
                    }
                }

                Section("Note") {
                    TextField("Add a note for this day...", text: $noteText, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        habit.setValue(valueDraft, on: date)
                        habit.setNote(noteText, on: date)
                        onChanged()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                valueDraft = habit.value(on: date)
                noteText = habit.note(on: date)
            }
        }
        .presentationDetents([.medium])
    }
}
