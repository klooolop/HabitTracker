import SwiftUI
import SwiftData
import WidgetKit

struct HabitRowView: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    let date: Date
    var onMilestone: ((String, String, String, Color) -> Void)? = nil

    @State private var showNoteSheet = false
    @State private var noteDraft = ""
    @State private var showTimer = false

    private var done: Bool { habit.isCompleted(on: date) }
    private var skipped: Bool { habit.isSkipped(on: date) }
    private var frozen: Bool { habit.isFrozen(on: date) }
    private var color: Color { Color(hex: habit.colorHex) }
    private var streak: Int { habit.streak(asOf: date) }
    private var progress: Double { habit.progress(on: date) }
    private var hasNote: Bool { !habit.note(on: date).isEmpty }

    private var yesterday: Date { date.addingDays(-1) }
    private var yesterdayDone: Bool { habit.isCompleted(on: yesterday) }
    private var yesterdayFrozen: Bool { habit.isFrozen(on: yesterday) }
    private var today: Date { Date.now.startOfDay }
    private var todayDone: Bool { habit.isCompleted(on: today) }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 13) {
                Button {
                    if habit.isQuantitative {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                            habit.increment(on: date)
                        }
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                            habit.toggle(on: date)
                        }
                    }
                    afterChange(checkMilestone: true)
                } label: {
                    SymbolSquare(
                        symbol: skipped ? "forward.fill" : (frozen ? "snowflake" : habit.symbol),
                        color: skipped ? .secondary : (frozen ? .cyan : color),
                        size: 46,
                        filled: done
                    )
                }
                .buttonStyle(.plain)

                NavigationLink(value: habit) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(habit.name)
                                .font(.system(.body, design: .rounded, weight: .semibold))
                                .foregroundStyle(skipped ? .secondary : .primary)
                                .strikethrough(done, color: .secondary)
                                .lineLimit(1)

                            if skipped {
                                CompactBadge(text: "Rest", tint: .secondary)
                            } else if frozen {
                                CompactBadge(text: "Frozen", icon: "snowflake", tint: .cyan)
                            }
                            if hasNote {
                                Image(systemName: "note.text")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack(spacing: 8) {
                            if streak > 0 {
                                HStack(spacing: 3) {
                                    Image(systemName: "flame.fill")
                                        .foregroundStyle(.orange)
                                    let unit = habit.schedule == .weeklyTarget ? "wk" : "d"
                                    Text("\(streak)\(unit)")
                                        .fontWeight(.semibold)
                                }
                            } else {
                                Text(skipped ? "Rest day" : (frozen ? "Protected" : "Start today"))
                            }

                            if habit.isQuantitative {
                                Text("·")
                                Text(habit.formattedProgress(on: date))
                                    .foregroundStyle(done ? color : .secondary)
                                    .fontWeight(done ? .semibold : .regular)
                            } else if habit.schedule == .weeklyTarget {
                                let wp = habit.weeklyProgress(asOf: date, firstWeekday: AppSettings.effectiveFirstWeekday)
                                Text("·")
                                Text("\(wp.done)/\(wp.target) wk")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)

                // Right action area
                if habit.isQuantitative {
                    HStack(spacing: 6) {
                        if habit.value(on: date) > 0 {
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                                    habit.decrement(on: date)
                                }
                                afterChange(checkMilestone: false)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 28, height: 28)
                                    .background(Color(.tertiarySystemFill), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                habit.increment(on: date)
                            }
                            afterChange(checkMilestone: true)
                        } label: {
                            Image(systemName: done ? "checkmark.circle.fill" : "plus.circle.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(done ? color : color.opacity(0.85))
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                            habit.toggle(on: date)
                        }
                        afterChange(checkMilestone: true)
                    } label: {
                        Image(systemName: done ? "checkmark.circle.fill" : (skipped ? "forward.circle.fill" : (frozen ? "snowflake.circle.fill" : "circle")))
                            .font(.system(size: 30))
                            .foregroundStyle(
                                done ? color : (skipped ? Color.secondary.opacity(0.6) : (frozen ? Color.cyan : Color(.systemGray4)))
                            )
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                }
            }

            if habit.isQuantitative {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(color.opacity(0.14))
                        Capsule()
                            .fill(done ? AnyShapeStyle(color.gradient) : AnyShapeStyle(color))
                            .frame(width: geo.size.width * progress)
                    }
                }
                .frame(height: 5)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: progress)
            }
        }
        .padding(14)
        .background(
            .background,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(done ? color.opacity(0.25) : Color.clear, lineWidth: 1)
        )
        .sensoryFeedback(.success, trigger: done)
        .contextMenu {
            if habit.isQuantitative && !done {
                Button {
                    withAnimation { habit.setCompleted(true, on: date) }
                    afterChange(checkMilestone: true)
                } label: {
                    Label("Mark complete (\(habit.formattedValue(habit.effectiveTarget)))", systemImage: "checkmark.circle")
                }
            }

            Button {
                showTimer = true
            } label: {
                Label("Start Focus Timer", systemImage: "timer")
            }

            Button {
                noteDraft = habit.note(on: date)
                showNoteSheet = true
            } label: {
                Label(hasNote ? "Edit note" : "Add note", systemImage: "note.text")
            }

            Button {
                withAnimation { habit.toggleSkip(on: date) }
                afterChange(checkMilestone: false)
            } label: {
                Label(skipped ? "Remove rest day" : "Skip (rest day)", systemImage: "forward.fill")
            }

            if !yesterdayDone && !yesterdayFrozen && AppSettings.freezeTokens > 0 {
                Button {
                    withAnimation {
                        habit.applyFreeze(on: yesterday)
                        AppSettings.freezeTokens -= 1
                    }
                    afterChange(checkMilestone: false)
                } label: {
                    Label("Freeze yesterday (\(AppSettings.freezeTokens) left)", systemImage: "snowflake")
                }
            }

            if date != today {
                Button {
                    withAnimation { habit.toggle(on: today) }
                    afterChange(checkMilestone: true)
                } label: {
                    Label(
                        todayDone ? "Undo today" : "Log today",
                        systemImage: todayDone ? "xmark.circle" : "checkmark.circle"
                    )
                }
            }

            Divider()

            Button {
                withAnimation { habit.isArchived = true }
                ReminderManager.removeReminder(for: habit.id)
                afterChange(checkMilestone: false)
            } label: {
                Label("Archive", systemImage: "archivebox")
            }

            Button(role: .destructive) {
                ReminderManager.removeReminder(for: habit.id)
                withAnimation { context.delete(habit) }
                afterChange(checkMilestone: false)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .sheet(isPresented: $showNoteSheet) {
            QuickNoteSheet(habitName: habit.name, date: date, text: $noteDraft) {
                habit.setNote(noteDraft, on: date)
                afterChange(checkMilestone: false)
            }
        }
        .sheet(isPresented: $showTimer) {
            FocusTimerView(habit: habit, date: date)
        }
    }

    private func afterChange(checkMilestone: Bool) {
        try? context.save()
        HabitMirror.refreshFromStore(context)
        WidgetCenter.shared.reloadAllTimelines()

        if checkMilestone && habit.isCompleted(on: date) {
            let current = habit.streak(asOf: date)
            let descriptor = FetchDescriptor<Habit>()
            if let all = try? context.fetch(descriptor) {
                let totalCheckins = all.reduce(0) { $0 + Set($1.completedDates).count }
                AppSettings.checkAndAwardFreezeTokens(totalCompletions: totalCheckins)
            }
            if HabitMilestone.isMilestone(current) && habit.schedule != .weeklyTarget {
                onMilestone?(
                    "\(HabitMilestone.title(for: current))!",
                    "\(habit.name) hit a \(current)-day streak",
                    HabitMilestone.symbol(for: current),
                    color
                )
            }
        }
    }
}

struct QuickNoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let habitName: String
    let date: Date
    @Binding var text: String
    let onSave: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("How did it go? Any quick win or blocker...", text: $text, axis: .vertical)
                        .lineLimit(4...10)
                } header: {
                    Text("\(habitName) · \(date.formatted(.dateTime.month(.abbreviated).day()))")
                }
            }
            .navigationTitle("Daily Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
