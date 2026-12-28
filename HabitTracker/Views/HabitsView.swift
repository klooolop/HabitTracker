import SwiftUI
import SwiftData
import WidgetKit

struct HabitsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.sortOrder) private var allHabits: [Habit]

    @State private var showAdd = false
    @State private var searchText = ""
    @State private var showArchived = false

    private var activeHabits: [Habit] {
        allHabits.filter { !$0.isArchived && matchesSearch($0) }
    }

    private var archivedHabits: [Habit] {
        allHabits.filter { $0.isArchived && matchesSearch($0) }
    }

    private func matchesSearch(_ habit: Habit) -> Bool {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return true }
        return habit.name.localizedCaseInsensitiveContains(q)
            || habit.category.localizedCaseInsensitiveContains(q)
            || habit.timeOfDay.label.localizedCaseInsensitiveContains(q)
    }

    var body: some View {
        NavigationStack {
            Group {
                if allHabits.isEmpty {
                    VStack(spacing: 20) {
                        EmptyStateView(
                            symbol: "checkmark.seal",
                            title: "No habits yet",
                            message: "Create habits like meditation, exercise, reading, or drinking water."
                        )
                        Button {
                            showAdd = true
                        } label: {
                            Label("Create a habit", systemImage: "plus")
                                .font(.system(.body, design: .rounded, weight: .semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.accentColor)
                    }
                } else {
                    List {
                        Section("Active (\(activeHabits.count))") {
                            ForEach(activeHabits) { habit in
                                NavigationLink(value: habit) {
                                    HabitManageRow(habit: habit)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        ReminderManager.removeReminder(for: habit.id)
                                        withAnimation {
                                            context.delete(habit)
                                        }
                                        try? context.save()
                                        HabitMirror.remove(id: habit.id)
                                        WidgetCenter.shared.reloadAllTimelines()
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }

                                    Button {
                                        withAnimation {
                                            habit.isArchived = true
                                        }
                                        ReminderManager.removeReminder(for: habit.id)
                                        try? context.save()
                                        HabitMirror.refreshFromStore(context)
                                        WidgetCenter.shared.reloadAllTimelines()
                                    } label: {
                                        Label("Archive", systemImage: "archivebox")
                                    }
                                    .tint(.indigo)
                                }
                            }
                            .onMove { from, to in
                                guard searchText.isEmpty else { return }
                                var updated = activeHabits
                                updated.move(fromOffsets: from, toOffset: to)
                                for (index, habit) in updated.enumerated() {
                                    habit.sortOrder = index
                                }
                                try? context.save()
                                HabitMirror.update(with: updated)
                                WidgetCenter.shared.reloadAllTimelines()
                            }
                        }

                        if !archivedHabits.isEmpty {
                            Section {
                                DisclosureGroup(isExpanded: $showArchived) {
                                    ForEach(archivedHabits) { habit in
                                        NavigationLink(value: habit) {
                                            HabitManageRow(habit: habit)
                                                .opacity(0.65)
                                        }
                                        .swipeActions(edge: .trailing) {
                                            Button(role: .destructive) {
                                                ReminderManager.removeReminder(for: habit.id)
                                                withAnimation { context.delete(habit) }
                                                try? context.save()
                                                HabitMirror.refreshFromStore(context)
                                                WidgetCenter.shared.reloadAllTimelines()
                                            } label: {
                                                Label("Delete", systemImage: "trash")
                                            }

                                            Button {
                                                withAnimation { habit.isArchived = false }
                                                ReminderManager.scheduleReminder(for: habit)
                                                try? context.save()
                                                HabitMirror.refreshFromStore(context)
                                                WidgetCenter.shared.reloadAllTimelines()
                                            } label: {
                                                Label("Restore", systemImage: "arrow.uturn.backward")
                                            }
                                            .tint(.green)
                                        }
                                    }
                                } label: {
                                    Label("Archived (\(archivedHabits.count))", systemImage: "archivebox")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .searchable(text: $searchText, prompt: "Search habits or categories")
                }
            }
            .navigationTitle("Habits")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !activeHabits.isEmpty && searchText.isEmpty {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                AddHabitView()
            }
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habit: habit)
            }
        }
    }
}

private struct HabitManageRow: View {
    let habit: Habit

    private var color: Color { Color(hex: habit.colorHex) }
    private var streak: Int { habit.streak(asOf: .now) }
    private var score: Int { habit.consistencyScore(asOf: .now) }

    var body: some View {
        HStack(spacing: 14) {
            SymbolSquare(symbol: habit.symbol, color: color, size: 42, filled: false)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(habit.name)
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .lineLimit(1)
                    if habit.reminderEnabled {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 6) {
                    Text(habit.scheduleSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if !habit.category.isEmpty {
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text(habit.category)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if streak > 0 {
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Label("\(streak)\(habit.schedule == .weeklyTarget ? "wk" : "d")", systemImage: "flame.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                }
            }
            Spacer()
            Text("\(score)%")
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(score >= 75 ? .green : (score >= 45 ? .orange : .secondary))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.tertiarySystemFill), in: Capsule())
        }
        .padding(.vertical, 2)
    }
}
