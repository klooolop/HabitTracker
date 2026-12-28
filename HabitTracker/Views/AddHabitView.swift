import SwiftUI
import SwiftData
import WidgetKit

private struct HabitTemplate: Identifiable {
    let id = UUID()
    let name: String
    let symbol: String
    let colorHex: String
    let kind: HabitKind
    let target: Double
    let step: Double
    let unit: String
    let schedule: HabitSchedule
    let weekdays: Set<Int>
    let timeOfDay: TimeOfDay
    let category: String
    let motivation: String
}

struct AddHabitView: View {
    let habitToEdit: Habit?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var allHabits: [Habit]

    @State private var name: String
    @State private var symbol: String
    @State private var color: Color
    @State private var kind: HabitKind
    @State private var targetValue: Double
    @State private var stepValue: Double
    @State private var unit: String
    @State private var schedule: HabitSchedule
    @State private var selectedWeekdays: Set<Int>
    @State private var weeklyTargetCount: Int
    @State private var timeOfDay: TimeOfDay
    @State private var category: String
    @State private var motivation: String
    @State private var reminderEnabled: Bool
    @State private var reminderTime: Date
    @State private var showReminderDenied = false

    private static let templates: [HabitTemplate] = [
        .init(name: "Drink Water", symbol: "drop.fill", colorHex: "32ADE6", kind: .count, target: 8, step: 1, unit: "glasses", schedule: .daily, weekdays: Set(1...7), timeOfDay: .morning, category: "Health", motivation: "Stay hydrated and energized all day"),
        .init(name: "Meditate", symbol: "sparkles", colorHex: "AF52DE", kind: .duration, target: 10, step: 5, unit: "min", schedule: .daily, weekdays: Set(1...7), timeOfDay: .morning, category: "Mind", motivation: "Calm mind, sharper focus"),
        .init(name: "Read", symbol: "book.fill", colorHex: "34C759", kind: .count, target: 20, step: 5, unit: "pages", schedule: .daily, weekdays: Set(1...7), timeOfDay: .evening, category: "Growth", motivation: "Read 20 pages instead of scrolling"),
        .init(name: "Workout", symbol: "dumbbell.fill", colorHex: "FF6B1A", kind: .check, target: 1, step: 1, unit: "", schedule: .customDays, weekdays: [2, 4, 6], timeOfDay: .afternoon, category: "Fitness", motivation: "Build strength and consistency"),
        .init(name: "Walk", symbol: "figure.walk", colorHex: "30B0C7", kind: .duration, target: 30, step: 10, unit: "min", schedule: .daily, weekdays: Set(1...7), timeOfDay: .afternoon, category: "Health", motivation: "Fresh air and movement"),
        .init(name: "Journal", symbol: "pencil.and.outline", colorHex: "FF2D55", kind: .check, target: 1, step: 1, unit: "", schedule: .daily, weekdays: Set(1...7), timeOfDay: .evening, category: "Mind", motivation: "Reflect on one win each day")
    ]

    private static let categories = ["Health", "Fitness", "Mind", "Focus", "Growth", "Finance", "Social", "Creative"]

    private static let symbols: [String] = [
        "star.fill", "flame.fill", "drop.fill", "bolt.fill",
        "leaf.fill", "figure.run", "figure.walk", "dumbbell.fill",
        "book.fill", "moon.fill", "heart.fill", "sparkles",
        "sun.max.fill", "cup.and.saucer.fill", "bed.double.fill", "fork.knife",
        "music.note", "paintbrush.fill", "pencil.and.outline", "brain.head.profile",
        "laptopcomputer", "figure.mind.and.body", "pills.fill", "bicycle",
        "dollarsign.circle.fill"
    ]

    private static let presets: [Color] = [
        Color(hex: "FF9F0A"), Color(hex: "FF6B1A"), Color(hex: "FF3B30"),
        Color(hex: "FF2D55"), Color(hex: "AF52DE"), Color(hex: "5E5CE6"),
        Color(hex: "0A84FF"), Color(hex: "32ADE6"), Color(hex: "30B0C7"),
        Color(hex: "34C759")
    ]

    private static let weekdayLabels: [(Int, String)] = [
        (2, "M"), (3, "T"), (4, "W"), (5, "T"), (6, "F"), (7, "S"), (1, "S")
    ]

    init(habitToEdit: Habit? = nil) {
        self.habitToEdit = habitToEdit
        _name = State(initialValue: habitToEdit?.name ?? "")
        _symbol = State(initialValue: habitToEdit?.symbol ?? "star.fill")
        _color = State(initialValue: Color(hex: habitToEdit?.colorHex ?? "FF9F0A"))
        _kind = State(initialValue: habitToEdit?.kind ?? .check)
        _targetValue = State(initialValue: habitToEdit?.targetValue ?? 8)
        _stepValue = State(initialValue: habitToEdit?.stepValue ?? 1)
        _unit = State(initialValue: habitToEdit?.unit ?? "")
        _schedule = State(initialValue: habitToEdit?.schedule ?? .daily)
        _selectedWeekdays = State(initialValue: habitToEdit?.scheduledWeekdaySet ?? Set(1...7))
        _weeklyTargetCount = State(initialValue: habitToEdit?.weeklyTargetCount ?? 4)
        _timeOfDay = State(initialValue: habitToEdit?.timeOfDay ?? .anytime)
        _category = State(initialValue: habitToEdit?.category ?? "")
        _motivation = State(initialValue: habitToEdit?.motivation ?? "")
        _reminderEnabled = State(initialValue: habitToEdit?.reminderEnabled ?? false)
        let hour = habitToEdit?.reminderHour ?? 9
        let minute = habitToEdit?.reminderMinute ?? 0
        let defaultDate = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
        _reminderTime = State(initialValue: defaultDate)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)

    var body: some View {
        NavigationStack {
            Form {
                if habitToEdit == nil {
                    Section("Quick-start templates") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(Self.templates) { tpl in
                                    Button {
                                        applyTemplate(tpl)
                                    } label: {
                                        HStack(spacing: 8) {
                                            SymbolSquare(symbol: tpl.symbol, color: Color(hex: tpl.colorHex), size: 30, filled: true)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(tpl.name)
                                                    .font(.system(.caption, design: .rounded, weight: .bold))
                                                    .foregroundStyle(.primary)
                                                Text(tpl.kind == .check ? tpl.schedule.shortLabel : "\(Int(tpl.target)) \(tpl.unit)")
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(Color(hex: tpl.colorHex).opacity(0.25), lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("Basics") {
                    TextField("e.g. Morning run", text: $name)
                        .font(.system(.body, design: .rounded))
                    TextField("Why does this matter? (optional)", text: $motivation)
                        .font(.system(.subheadline, design: .rounded))
                }

                Section("Goal Type") {
                    Picker("Tracking style", selection: $kind) {
                        ForEach(HabitKind.allCases) { item in
                            Label(item.label, systemImage: item.icon).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, newKind in
                        if habitToEdit == nil {
                            targetValue = newKind.defaultTarget
                            stepValue = newKind.defaultStep
                            unit = newKind.defaultUnit
                        } else if unit.isEmpty && newKind != .check {
                            unit = newKind.defaultUnit
                        }
                    }

                    if kind != .check {
                        Stepper(value: $targetValue, in: 1...500, step: kind == .duration ? 5 : 1) {
                            HStack {
                                Text("Daily target")
                                Spacer()
                                Text("\(Int(targetValue))")
                                    .fontWeight(.bold)
                                    .foregroundStyle(color)
                            }
                        }

                        Stepper(value: $stepValue, in: 1...100, step: 1) {
                            HStack {
                                Text("Quick-add step")
                                Spacer()
                                Text("+\(Int(stepValue))")
                                    .foregroundStyle(.secondary)
                            }
                        }

                        TextField(kind == .duration ? "Unit (e.g. min)" : "Unit (e.g. glasses, pages)", text: $unit)
                    }
                }

                Section("Schedule") {
                    Picker("Frequency", selection: $schedule) {
                        ForEach(HabitSchedule.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }

                    if schedule == .customDays {
                        HStack(spacing: 6) {
                            ForEach(Self.weekdayLabels, id: \.0) { day, label in
                                let active = selectedWeekdays.contains(day)
                                Button {
                                    if active {
                                        if selectedWeekdays.count > 1 {
                                            selectedWeekdays.remove(day)
                                        }
                                    } else {
                                        selectedWeekdays.insert(day)
                                    }
                                } label: {
                                    Text(label)
                                        .font(.system(.caption, design: .rounded, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 36)
                                        .foregroundStyle(active ? .white : .primary)
                                        .background(
                                            Circle()
                                                .fill(active ? color : Color(.tertiarySystemFill))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    } else if schedule == .weeklyTarget {
                        Stepper(value: $weeklyTargetCount, in: 1...7) {
                            HStack {
                                Text("Goal per week")
                                Spacer()
                                Text("\(weeklyTargetCount)× / week")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(color)
                            }
                        }
                    }

                    Picker("Time of day", selection: $timeOfDay) {
                        ForEach(TimeOfDay.allCases) { slot in
                            Label(slot.label, systemImage: slot.icon).tag(slot)
                        }
                    }
                }

                Section("Category") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(title: "None", isSelected: category.isEmpty, tint: .secondary) {
                                category = ""
                            }
                            ForEach(Self.categories, id: \.self) { cat in
                                FilterChip(title: cat, isSelected: category == cat, tint: color) {
                                    category = cat
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section("Reminder") {
                    Toggle("Habit reminder", isOn: $reminderEnabled)
                        .tint(color)
                        .onChange(of: reminderEnabled) { _, enabled in
                            guard enabled else { return }
                            Task { @MainActor in
                                let granted = await ReminderManager.requestPermission()
                                if !granted {
                                    reminderEnabled = false
                                    showReminderDenied = true
                                }
                            }
                        }
                    if reminderEnabled {
                        DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    }
                }

                Section("Icon") {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(Self.symbols, id: \.self) { item in
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    symbol = item
                                }
                            } label: {
                                Image(systemName: item)
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(symbol == item ? .white : color)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 42)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(symbol == item ? color : color.opacity(0.12))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Color") {
                    HStack(spacing: 8) {
                        ForEach(Self.presets, id: \.self) { preset in
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    color = preset
                                }
                            } label: {
                                Circle()
                                    .fill(preset)
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        if color.hexString == preset.hexString {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .shadow(color: preset.opacity(0.35), radius: 3, y: 1)
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 4)

                    ColorPicker("Custom color", selection: $color, supportsOpacity: false)
                }
            }
            .navigationTitle(habitToEdit == nil ? "New Habit" : "Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .alert("Notifications are off", isPresented: $showReminderDenied) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Enable notifications for Habits in System Settings to receive habit reminders.")
            }
        }
    }

    private func applyTemplate(_ tpl: HabitTemplate) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            name = tpl.name
            symbol = tpl.symbol
            color = Color(hex: tpl.colorHex)
            kind = tpl.kind
            targetValue = tpl.target
            stepValue = tpl.step
            unit = tpl.unit
            schedule = tpl.schedule
            selectedWeekdays = tpl.weekdays
            timeOfDay = tpl.timeOfDay
            category = tpl.category
            motivation = tpl.motivation
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedUnit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMotivation = motivation.trimmingCharacters(in: .whitespacesAndNewlines)
        let comps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let hour = comps.hour ?? 9
        let minute = comps.minute ?? 0
        let mask = Habit.weekdayMask(for: selectedWeekdays)

        let savedHabit: Habit
        if let habit = habitToEdit {
            habit.name = trimmed
            habit.symbol = symbol
            habit.colorHex = color.hexString
            habit.kind = kind
            habit.targetValue = max(1, targetValue)
            habit.stepValue = max(0.25, stepValue)
            habit.unit = kind == .check ? "" : trimmedUnit
            habit.schedule = schedule
            habit.scheduledWeekdaysMask = mask
            habit.weeklyTargetCount = weeklyTargetCount
            habit.timeOfDay = timeOfDay
            habit.category = category
            habit.motivation = trimmedMotivation
            habit.reminderEnabled = reminderEnabled
            habit.reminderHour = hour
            habit.reminderMinute = minute
            savedHabit = habit
        } else {
            let nextOrder = (allHabits.map(\.sortOrder).max() ?? -1) + 1
            let habit = Habit(
                name: trimmed,
                symbol: symbol,
                colorHex: color.hexString,
                sortOrder: nextOrder,
                kind: kind,
                targetValue: targetValue,
                stepValue: stepValue,
                unit: kind == .check ? "" : trimmedUnit,
                schedule: schedule,
                scheduledWeekdaysMask: mask,
                weeklyTargetCount: weeklyTargetCount,
                timeOfDay: timeOfDay,
                category: category,
                motivation: trimmedMotivation,
                reminderEnabled: reminderEnabled,
                reminderHour: hour,
                reminderMinute: minute
            )
            context.insert(habit)
            savedHabit = habit
        }
        try? context.save()
        ReminderManager.scheduleReminder(for: savedHabit)
        HabitMirror.refreshFromStore(context)
        WidgetCenter.shared.reloadAllTimelines()
        dismiss()
    }
}
