import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context

    @AppStorage(AppSettings.appearanceKey, store: AppSettings.sharedDefaults)
    private var appearanceRaw = AppearanceMode.system.rawValue

    @AppStorage(AppSettings.themeKey, store: AppSettings.sharedDefaults)
    private var themeRaw = AppTheme.standard.rawValue

    private var theme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .standard
    }

    private var colorScheme: ColorScheme? {
        AppearanceMode.effectiveAppearance(appearanceRaw: appearanceRaw, themeRaw: themeRaw)
    }

    var body: some View {
        TabView {
            TodayView()
                .tabItem {
                    Label("Today", systemImage: "sun.max.fill")
                }

            HabitsView()
                .tabItem {
                    Label("Habits", systemImage: "checklist")
                }

            StatsView()
                .tabItem {
                    Label("Stats", systemImage: "chart.bar.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(theme.accent)
        .preferredColorScheme(colorScheme)
        .task {
            HabitMirror.refreshFromStore(context)
            ReminderManager.restoreScheduledReminder()
            let descriptor = FetchDescriptor<Habit>()
            if let all = try? context.fetch(descriptor) {
                let totalCheckins = all.reduce(0) { $0 + Set($1.completedDates).count }
                AppSettings.checkAndAwardFreezeTokens(totalCompletions: totalCheckins)
            }
        }
    }
}
