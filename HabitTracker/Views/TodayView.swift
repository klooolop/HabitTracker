import SwiftUI
import SwiftData

private enum TodayFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case remaining = "To do"
    case done = "Done"
    var id: String { rawValue }
}

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.sortOrder) private var allHabits: [Habit]

    @AppStorage(AppSettings.themeKey, store: AppSettings.sharedDefaults)
    private var themeRaw = AppTheme.standard.rawValue

    @AppStorage(AppSettings.vacationModeKey, store: AppSettings.sharedDefaults)
    private var vacationMode = false

    @AppStorage(AppSettings.freezeTokensKey, store: AppSettings.sharedDefaults)
    private var freezeTokens = 2

    @AppStorage(AppSettings.groupByTimeOfDayKey, store: AppSettings.sharedDefaults)
    private var groupByTimeOfDay = true

    @State private var showAdd = false
    @State private var selectedDate = Date.now.startOfDay
    @State private var filter: TodayFilter = .all
    @State private var showUnscheduled = false
    @State private var celebrationID = 0
    @State private var showConfetti = false
    @State private var milestoneToast: (title: String, subtitle: String, symbol: String, color: Color)? = nil

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .standard }
    private var isToday: Bool { selectedDate == Date.now.startOfDay }

    private var activeHabits: [Habit] {
        allHabits.filter { !$0.isArchived }
    }

    private var scheduledHabits: [Habit] {
        activeHabits.filter { $0.isScheduled(on: selectedDate) }
    }

    private var unscheduledHabits: [Habit] {
        activeHabits.filter { !$0.isScheduled(on: selectedDate) }
    }

    private var filteredScheduled: [Habit] {
        switch filter {
        case .all: return scheduledHabits
        case .remaining: return scheduledHabits.filter { !$0.isCompleted(on: selectedDate) && !$0.isSkipped(on: selectedDate) }
        case .done: return scheduledHabits.filter { $0.isCompleted(on: selectedDate) || $0.isSkipped(on: selectedDate) }
        }
    }

    var body: some View {
        let allDoneToday = !scheduledHabits.isEmpty && scheduledHabits.allSatisfy {
            $0.isCompleted(on: selectedDate) || $0.isSkipped(on: selectedDate)
        }

        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()
                LinearGradient(
                    colors: [theme.backgroundTint.opacity(0.08), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if activeHabits.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        VStack(spacing: 14) {
                            if vacationMode {
                                vacationBanner
                            }

                            progressHeader(date: selectedDate)

                            if scheduledHabits.count > 2 {
                                filterBar
                            }

                            if groupByTimeOfDay {
                                groupedHabitSections
                            } else {
                                ForEach(filteredScheduled) { habit in
                                    row(for: habit)
                                }
                            }

                            if filteredScheduled.isEmpty && !scheduledHabits.isEmpty {
                                Text(filter == .remaining ? "Everything is done for this day!" : "Nothing completed yet today.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 24)
                            }

                            if !unscheduledHabits.isEmpty {
                                unscheduledSection
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 110)
                    }
                }
            }
            .navigationTitle(isToday ? "Today" : selectedDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !activeHabits.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "snowflake")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.cyan)
                            Text("\(freezeTokens)")
                                .font(.system(.caption, design: .rounded, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.quaternary.opacity(0.5), in: Capsule())
                        .accessibilityLabel("\(freezeTokens) streak freeze tokens")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        if !activeHabits.isEmpty {
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    groupByTimeOfDay.toggle()
                                }
                            } label: {
                                Image(systemName: groupByTimeOfDay ? "rectangle.grid.1x2" : "list.bullet")
                            }
                            .accessibilityLabel("Toggle routine grouping")
                        }
                        Button {
                            showAdd = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                AddHabitView()
            }
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habit: habit)
            }
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if showConfetti {
                        ConfettiView(burstID: celebrationID)
                            .frame(height: 180)
                            .transition(.opacity)
                    }
                    if let toast = milestoneToast {
                        MilestoneToastView(
                            title: toast.title,
                            subtitle: toast.subtitle,
                            symbol: toast.symbol,
                            color: toast.color
                        )
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .allowsHitTesting(false)
            }
            .onChange(of: allDoneToday) { oldValue, done in
                guard done, !oldValue, isToday else { return }
                triggerConfetti()
            }
        }
    }

    private func row(for habit: Habit) -> some View {
        HabitRowView(habit: habit, date: selectedDate) { title, subtitle, symbol, color in
            showMilestone(title: title, subtitle: subtitle, symbol: symbol, color: color)
            triggerConfetti()
        }
    }

    @ViewBuilder
    private var groupedHabitSections: some View {
        ForEach(TimeOfDay.allCases) { slot in
            let items = filteredScheduled.filter { $0.timeOfDay == slot }
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: slot.icon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(slot.tint)
                        Text(slot.label)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        let doneInSlot = items.filter { $0.isCompleted(on: selectedDate) || $0.isSkipped(on: selectedDate) }.count
                        Text("\(doneInSlot)/\(items.count)")
                            .font(.system(.caption, design: .rounded, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 4)

                    ForEach(items) { habit in
                        row(for: habit)
                    }
                }
            }
        }
    }

    private var unscheduledSection: some View {
        DisclosureGroup(isExpanded: $showUnscheduled) {
            VStack(spacing: 10) {
                ForEach(unscheduledHabits) { habit in
                    row(for: habit)
                        .opacity(0.82)
                }
            }
            .padding(.top, 8)
        } label: {
            Text(vacationMode ? "Paused habits (\(unscheduledHabits.count))" : "Not scheduled today (\(unscheduledHabits.count))")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.background.opacity(0.7), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var vacationBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "airplane.circle.fill")
                .font(.title3)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text("Vacation mode is active")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                Text("All streaks are paused safely. Turn off in Settings when you're back.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(TodayFilter.allCases) { item in
                FilterChip(
                    title: item.rawValue,
                    isSelected: filter == item,
                    tint: theme.accent
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        filter = item
                    }
                }
            }
            Spacer()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 20) {
            EmptyStateView(
                symbol: "star.circle",
                title: "No habits yet",
                message: "Tap + to create your first habit from a template or from scratch."
            )
            Button {
                showAdd = true
            } label: {
                Label("Create your first habit", systemImage: "plus")
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accent)
        }
    }

    private func progressHeader(date: Date) -> some View {
        let targets = scheduledHabits.isEmpty ? activeHabits : scheduledHabits
        let completed = targets.filter { $0.isCompleted(on: date) || $0.isSkipped(on: date) }.count
        let progress = targets.isEmpty ? 0 : Double(completed) / Double(targets.count)
        let allDone = progress == 1 && !targets.isEmpty
        let dateText = date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        let avgScore = activeHabits.isEmpty ? 0 : activeHabits.map { $0.consistencyScore(asOf: date) }.reduce(0, +) / activeHabits.count

        return VStack(spacing: 14) {
            HStack(spacing: 16) {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        selectedDate = date.addingDays(-1)
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .background(.quaternary.opacity(0.5), in: Circle())
                }
                .buttonStyle(.plain)

                ZStack {
                    ProgressRing(progress: progress, color: allDone ? .green : theme.accent, lineWidth: 8)
                        .frame(width: 62, height: 62)
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(dateText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(allDone ? "All done — great job!" : "\(targets.count - completed) remaining")
                        .font(.system(.title3, design: .rounded, weight: .bold))
                    HStack(spacing: 6) {
                        Text("\(completed)/\(targets.count) done")
                        Text("·")
                        Text("Score \(avgScore)%")
                            .foregroundStyle(avgScore >= 75 ? .green : (avgScore >= 45 ? .orange : .secondary))
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)

                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        selectedDate = date.addingDays(1)
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isToday ? .tertiary : .secondary)
                        .frame(width: 30, height: 30)
                        .background(.quaternary.opacity(0.5), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(isToday)
            }

            weekStrip(anchor: Date.now.startOfDay)

            if !isToday {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        selectedDate = Date.now.startOfDay
                    }
                } label: {
                    Label("Jump to today", systemImage: "arrow.uturn.backward.circle.fill")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .tint(theme.accent)
            }
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func weekStrip(anchor: Date) -> some View {
        let baseDay = selectedDate < anchor.addingDays(-6) ? selectedDate : anchor
        return HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { offset in
                let day = baseDay.addingDays(offset - 6)
                let dayScheduled = activeHabits.filter { $0.isScheduled(on: day) }
                let pool = dayScheduled.isEmpty ? activeHabits : dayScheduled
                let done = pool.filter { $0.isCompleted(on: day) || $0.isSkipped(on: day) }.count
                let fraction = pool.isEmpty ? 0 : Double(done) / Double(pool.count)
                let isSelected = day == selectedDate

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedDate = day
                    }
                } label: {
                    VStack(spacing: 5) {
                        Text(day.weekdayInitial)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(isSelected ? theme.accent : .secondary)
                        ZStack {
                            ProgressRing(
                                progress: fraction,
                                color: fraction >= 1 && !pool.isEmpty ? .green : theme.accent,
                                lineWidth: 3.5
                            )
                            .frame(width: 30, height: 30)
                            Text("\(day.dayNumber)")
                                .font(.system(.caption2, design: .rounded, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? .primary : .secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isSelected ? theme.accent.opacity(0.14) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func triggerConfetti() {
        celebrationID += 1
        withAnimation(.easeOut(duration: 0.2)) {
            showConfetti = true
        }
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            withAnimation(.easeOut(duration: 0.4)) {
                showConfetti = false
            }
        }
    }

    private func showMilestone(title: String, subtitle: String, symbol: String, color: Color) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            milestoneToast = (title, subtitle, symbol, color)
        }
        Task {
            try? await Task.sleep(for: .seconds(3.2))
            withAnimation(.easeOut(duration: 0.35)) {
                milestoneToast = nil
            }
        }
    }
}
