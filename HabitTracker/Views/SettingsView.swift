import SwiftUI
import SwiftData
import WidgetKit
import UserNotifications
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query(sort: \Habit.sortOrder) private var allHabits: [Habit]

    @AppStorage(AppSettings.appearanceKey, store: AppSettings.sharedDefaults)
    private var appearanceRaw = AppearanceMode.system.rawValue

    @AppStorage(AppSettings.themeKey, store: AppSettings.sharedDefaults)
    private var themeRaw = AppTheme.standard.rawValue

    @AppStorage(AppSettings.vacationModeKey, store: AppSettings.sharedDefaults)
    private var vacationMode = false

    @AppStorage(AppSettings.freezeTokensKey, store: AppSettings.sharedDefaults)
    private var freezeTokens = 2

    @AppStorage(AppSettings.firstDayOfWeekKey, store: AppSettings.sharedDefaults)
    private var firstDayRaw = FirstDayOfWeek.system.rawValue

    @AppStorage(ReminderManager.enabledKey, store: AppSettings.sharedDefaults)
    private var remindersEnabled = false

    @AppStorage(ReminderManager.timeKey, store: AppSettings.sharedDefaults)
    private var reminderTimeRaw = ReminderManager.defaultTime.timeIntervalSince1970

    private var reminderTime: Date {
        Date(timeIntervalSince1970: reminderTimeRaw)
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: { Date(timeIntervalSince1970: reminderTimeRaw) },
            set: { reminderTimeRaw = $0.timeIntervalSince1970 }
        )
    }

    @State private var permissionDenied = false
    @State private var iconName = UIApplication.shared.alternateIconName
    @State private var showImporter = false
    @State private var statusAlertTitle = ""
    @State private var statusAlertMessage = ""
    @State private var showStatusAlert = false
    @State private var shareURL: URL? = nil
    @State private var showShareSheet = false
    @State private var confirmClearAll = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Appearance", selection: $appearanceRaw) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.label).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .onChange(of: appearanceRaw) { _, _ in
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("Applied to the app and all Home Screen widgets.")
                }

                Section {
                    ForEach(AppTheme.allCases) { theme in
                        HStack(spacing: 10) {
                            HStack(spacing: -6) {
                                ForEach(theme.swatchColors, id: \.self) { color in
                                    Circle()
                                        .fill(color)
                                        .frame(width: 20, height: 20)
                                        .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                                }
                            }
                            Text(theme.displayName)
                            Spacer()
                            if theme.rawValue == themeRaw {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            themeRaw = theme.rawValue
                        }
                    }
                } header: {
                    Text("Theme")
                } footer: {
                    Text("Terminal switches automatically to dark mode. Choose from 6 color themes.")
                }
                .onChange(of: themeRaw) { _, _ in
                    WidgetCenter.shared.reloadAllTimelines()
                }

                Section {
                    Picker("App Icon", selection: $iconName) {
                        Label {
                            Text("Classic")
                        } icon: {
                            Image(uiImage: iconImage("AppIcon"))
                                .resizable()
                                .frame(width: 32, height: 32)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .tag(nil as String?)

                        Label {
                            Text("Midnight")
                        } icon: {
                            Image(uiImage: iconImage("Midnight"))
                                .resizable()
                                .frame(width: 32, height: 32)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .tag("Midnight")
                    }
                    .pickerStyle(.inline)
                    .onChange(of: iconName) { _, newName in
                        guard UIApplication.shared.alternateIconName != newName else { return }
                        UIApplication.shared.setAlternateIconName(newName) { error in
                            if let error {
                                print("Icon change failed: \(error)")
                                DispatchQueue.main.async {
                                    iconName = UIApplication.shared.alternateIconName
                                }
                            }
                        }
                    }
                } header: {
                    Text("App Icon")
                } footer: {
                    Text("Midnight pairs with dark backgrounds and low-light use.")
                }

                Section {
                    Toggle("Vacation mode", isOn: $vacationMode)
                        .tint(.orange)
                        .onChange(of: vacationMode) { _, enabled in
                            AppSettings.setVacationMode(enabled)
                            WidgetCenter.shared.reloadAllTimelines()
                        }
                    HStack {
                        Label("Streak freeze tokens", systemImage: "snowflake")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(freezeTokens)")
                            .font(.system(.body, design: .rounded, weight: .bold))
                            .foregroundStyle(.cyan)
                    }
                    Picker("First day of week", selection: $firstDayRaw) {
                        ForEach(FirstDayOfWeek.allCases) { item in
                            Text(item.label).tag(item.rawValue)
                        }
                    }
                } header: {
                    Text("Streaks & Calendar")
                } footer: {
                    Text("Earn 1 streak freeze token automatically for every 7 completed check-ins (up to 10). Use a freeze from a habit's context menu to protect yesterday's streak.")
                }

                Section {
                    Toggle("Daily reminder", isOn: $remindersEnabled)
                        .tint(.accentColor)
                    if remindersEnabled {
                        DatePicker("Remind me at", selection: reminderTimeBinding, displayedComponents: .hourAndMinute)
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("You can also set custom per-habit reminders inside each habit's editor.")
                }
                .onChange(of: remindersEnabled) { _, enabled in
                    if enabled {
                        requestPermissionAndSchedule()
                    } else {
                        ReminderManager.reschedule(ifEnabled: false, time: reminderTime)
                    }
                }
                .onChange(of: reminderTimeRaw) { _, _ in
                    guard remindersEnabled else { return }
                    ReminderManager.reschedule(ifEnabled: true, time: reminderTime)
                }

                Section {
                    Button {
                        exportJSON()
                    } label: {
                        Label("Export JSON Backup", systemImage: "square.and.arrow.up")
                    }
                    .disabled(allHabits.isEmpty)

                    Button {
                        exportCSV()
                    } label: {
                        Label("Export CSV Spreadsheet", systemImage: "tablecells")
                    }
                    .disabled(allHabits.isEmpty)

                    Button {
                        showImporter = true
                    } label: {
                        Label("Import JSON Backup", systemImage: "square.and.arrow.down")
                    }

                    Button {
                        loadSampleData()
                    } label: {
                        Label("Load Sample Habits", systemImage: "wand.and.stars")
                    }

                    if !allHabits.isEmpty {
                        Button(role: .destructive) {
                            confirmClearAll = true
                        } label: {
                            Label("Delete All Habits", systemImage: "trash")
                        }
                    }
                } header: {
                    Text("Data & Backups")
                } footer: {
                    Text("All habit data stays privately on this device. Export JSON for full restore backups or CSV for spreadsheets.")
                }

                Section {
                    NavigationLink {
                        WidgetGuideView()
                    } label: {
                        Label {
                            Text("Widget Setup Guide")
                        } icon: {
                            Image(systemName: "calendar.badge.plus")
                                .foregroundStyle(.tint)
                        }
                    }
                } header: {
                    Text("Widgets")
                } footer: {
                    Text("Add either a Habit Calendar Heatmap widget or the interactive Today Overview widget.")
                }

                Section {
                    LabeledContent("Version", value: "2.0")
                    LabeledContent("Storage", value: "On-device (App Group)")
                    LabeledContent("Habits tracked", value: "\(allHabits.count)")
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Settings")
            .alert("Notifications are off", isPresented: $permissionDenied) {
                Button("OK", role: .cancel) {}
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            } message: {
                Text("Enable notifications for Habits in System Settings to get daily reminders.")
            }
            .alert(statusAlertTitle, isPresented: $showStatusAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(statusAlertMessage)
            }
            .alert("Delete all habits?", isPresented: $confirmClearAll) {
                Button("Cancel", role: .cancel) {}
                Button("Delete All", role: .destructive) {
                    for habit in allHabits {
                        ReminderManager.removeReminder(for: habit.id)
                        context.delete(habit)
                    }
                    try? context.save()
                    HabitMirror.refreshFromStore(context)
                    WidgetCenter.shared.reloadAllTimelines()
                }
            } message: {
                Text("This permanently removes all habits, streaks, and notes on this device.")
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = shareURL {
                    ActivityShareSheet(items: [url])
                }
            }
        }
    }

    private func iconImage(_ name: String) -> UIImage {
        if let img = UIImage(named: name) { return img }
        for suffix in ["60x60@3x", "60x60@2x", "@3x", "@2x", ""] {
            if let path = Bundle.main.path(forResource: name + suffix, ofType: "png"),
               let img = UIImage(contentsOfFile: path) {
                return img
            }
        }
        return UIImage()
    }

    private func requestPermissionAndSchedule() {
        Task { @MainActor in
            let granted = await ReminderManager.requestPermission()
            if granted {
                ReminderManager.reschedule(ifEnabled: true, time: reminderTime)
            } else {
                remindersEnabled = false
                permissionDenied = true
            }
        }
    }

    private func exportJSON() {
        do {
            let data = try HabitDataTransfer.exportJSON(habits: allHabits)
            if let url = HabitDataTransfer.writeTempFile(name: "HabitTracker-Backup.json", content: data) {
                shareURL = url
                showShareSheet = true
            }
        } catch {
            statusAlertTitle = "Export failed"
            statusAlertMessage = error.localizedDescription
            showStatusAlert = true
        }
    }

    private func exportCSV() {
        let csv = HabitDataTransfer.exportCSV(habits: allHabits)
        if let data = csv.data(using: .utf8),
           let url = HabitDataTransfer.writeTempFile(name: "HabitTracker-Export.csv", content: data) {
            shareURL = url
            showShareSheet = true
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let count = try HabitDataTransfer.importJSON(data, into: context, existing: allHabits)
                HabitMirror.refreshFromStore(context)
                WidgetCenter.shared.reloadAllTimelines()
                statusAlertTitle = "Import complete"
                statusAlertMessage = "Merged or restored \(count) habit\(count == 1 ? "" : "s")."
                showStatusAlert = true
            } catch {
                statusAlertTitle = "Import failed"
                statusAlertMessage = "Could not read backup file: \(error.localizedDescription)"
                showStatusAlert = true
            }
        case .failure(let error):
            statusAlertTitle = "Import canceled"
            statusAlertMessage = error.localizedDescription
            showStatusAlert = true
        }
    }

    private func loadSampleData() {
        let startOrder = (allHabits.map(\.sortOrder).max() ?? -1) + 1
        HabitDataTransfer.loadSampleHabits(into: context, startOrder: startOrder)
        HabitMirror.refreshFromStore(context)
        WidgetCenter.shared.reloadAllTimelines()
        statusAlertTitle = "Sample habits loaded"
        statusAlertMessage = "Added 6 example habits with history, notes, rest days, and a freeze so you can explore charts and heatmaps."
        showStatusAlert = true
    }
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
