import Foundation
import SwiftData
import SwiftUI

enum WidgetConstants {
    static let kind = "HabitCalendarWidget"
    static let todayOverviewKind = "TodayOverviewWidget"
    static let appGroupID = "group.com.louay.habittracker"
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    static func effectiveAppearance(appearanceRaw: String?, themeRaw: String?) -> ColorScheme? {
        let appearance = AppearanceMode(rawValue: appearanceRaw ?? AppearanceMode.system.rawValue) ?? .system
        if let explicit = appearance.colorScheme { return explicit }
        let theme = AppTheme(rawValue: themeRaw ?? AppTheme.standard.rawValue) ?? .standard
        return theme.preferredAppearance
    }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case standard
    case sakura
    case matrix
    case classic
    case ocean
    case sunset

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: return "Default"
        case .sakura: return "Sakura"
        case .matrix: return "Terminal"
        case .classic: return "Classic"
        case .ocean: return "Ocean"
        case .sunset: return "Sunset"
        }
    }

    var accent: Color {
        switch self {
        case .standard: return Color(hex: "FF6B1A")
        case .sakura: return Color(hex: "FF8FB1")
        case .matrix: return Color(hex: "00FF41")
        case .classic: return Color(hex: "B5651D")
        case .ocean: return Color(hex: "0EA5E9")
        case .sunset: return Color(hex: "F43F5E")
        }
    }

    var preferredAppearance: ColorScheme? {
        switch self {
        case .matrix: return .dark
        default: return nil
        }
    }

    var swatchColors: [Color] {
        switch self {
        case .standard: return [Color(hex: "FF6B1A"), Color(hex: "0A84FF")]
        case .sakura: return [Color(hex: "FF8FB1"), Color(hex: "F8C3D2")]
        case .matrix: return [Color(hex: "00FF41"), Color(hex: "003B10")]
        case .classic: return [Color(hex: "B5651D"), Color(hex: "E0A458")]
        case .ocean: return [Color(hex: "0EA5E9"), Color(hex: "6366F1")]
        case .sunset: return [Color(hex: "F43F5E"), Color(hex: "FB923C")]
        }
    }

    var backgroundTint: Color {
        switch self {
        case .standard: return .clear
        case .sakura: return Color(hex: "FF8FB1")
        case .matrix: return Color(hex: "00FF41")
        case .classic: return Color(hex: "B5651D")
        case .ocean: return Color(hex: "0EA5E9")
        case .sunset: return Color(hex: "F43F5E")
        }
    }
}

enum FirstDayOfWeek: String, CaseIterable, Identifiable {
    case system
    case monday
    case sunday

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .monday: return "Monday"
        case .sunday: return "Sunday"
        }
    }

    var calendarWeekday: Int {
        switch self {
        case .system: return Calendar.current.firstWeekday
        case .monday: return 2
        case .sunday: return 1
        }
    }
}

enum AppSettings {
    static let appearanceKey = "appearanceMode"
    static let themeKey = "themeMode"
    static let vacationModeKey = "vacationModeEnabled"
    static let vacationStartKey = "vacationModeStartDate"
    static let freezeTokensKey = "streakFreezeTokens"
    static let autoFreezeKey = "autoFreezeEnabled"
    static let firstDayOfWeekKey = "firstDayOfWeek"
    static let awardedFreezeCountKey = "awardedFreezeMilestones"
    static let groupByTimeOfDayKey = "groupByTimeOfDay"

    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: WidgetConstants.appGroupID)
    }

    static var isVacationMode: Bool {
        sharedDefaults?.bool(forKey: vacationModeKey) ?? false
    }

    static var vacationStartDate: Date? {
        guard isVacationMode, let raw = sharedDefaults?.double(forKey: vacationStartKey), raw > 0 else {
            return nil
        }
        return Date(timeIntervalSince1970: raw)
    }

    static func setVacationMode(_ enabled: Bool) {
        sharedDefaults?.set(enabled, forKey: vacationModeKey)
        if enabled {
            sharedDefaults?.set(Date.now.startOfDay.timeIntervalSince1970, forKey: vacationStartKey)
        } else {
            sharedDefaults?.removeObject(forKey: vacationStartKey)
        }
    }

    static var freezeTokens: Int {
        get {
            guard let defaults = sharedDefaults else { return 2 }
            if defaults.object(forKey: freezeTokensKey) == nil {
                defaults.set(2, forKey: freezeTokensKey)
            }
            return defaults.integer(forKey: freezeTokensKey)
        }
        set {
            sharedDefaults?.set(max(0, newValue), forKey: freezeTokensKey)
        }
    }

    static var effectiveFirstWeekday: Int {
        let raw = sharedDefaults?.string(forKey: firstDayOfWeekKey) ?? FirstDayOfWeek.system.rawValue
        return (FirstDayOfWeek(rawValue: raw) ?? .system).calendarWeekday
    }

    /// Grants 1 freeze token for every 7 total completed check-ins above the previous award watermark (capped at 10).
    static func checkAndAwardFreezeTokens(totalCompletions: Int) {
        guard let defaults = sharedDefaults else { return }
        let earnedTotal = totalCompletions / 7
        let alreadyAwarded = defaults.integer(forKey: awardedFreezeCountKey)
        if earnedTotal > alreadyAwarded {
            let delta = earnedTotal - alreadyAwarded
            let current = freezeTokens
            freezeTokens = min(10, current + delta)
            defaults.set(earnedTotal, forKey: awardedFreezeCountKey)
        }
    }
}

enum Persistence {
    static var sharedContainerURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: WidgetConstants.appGroupID)?
            .appendingPathComponent("HabitTracker.store")
    }

    static func modelContainer() throws -> ModelContainer {
        let schema = Schema([Habit.self])
        if let url = sharedContainerURL {
            let configuration = ModelConfiguration(schema: schema, url: url)
            return try ModelContainer(for: schema, configurations: [configuration])
        }
        let configuration = ModelConfiguration(schema: schema)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    static func migrateLegacyDataIfNeeded() {
        guard let groupStore = sharedContainerURL else { return }
        let fileManager = FileManager.default
        guard !fileManager.fileExists(atPath: groupStore.path) else { return }

        let legacyStore = URL.applicationSupportDirectory.appending(path: "default.store")
        guard fileManager.fileExists(atPath: legacyStore.path) else { return }

        for suffix in ["", "-wal", "-shm"] {
            let source = URL(fileURLWithPath: legacyStore.path + suffix)
            let destination = URL(fileURLWithPath: groupStore.path + suffix)
            try? fileManager.copyItem(at: source, to: destination)
        }
    }
}
