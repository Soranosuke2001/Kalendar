//
//  AppSettings.swift
//  Kalendar
//

import Foundation
import Observation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable, Hashable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

enum WeekStartOption: String, CaseIterable, Identifiable, Hashable {
    case system = "System"
    case sunday = "Sunday"
    case monday = "Monday"

    var id: String { rawValue }

    var firstWeekday: Int? {
        switch self {
        case .system:
            return nil
        case .sunday:
            return 1
        case .monday:
            return 2
        }
    }

    func configuredCalendar(from baseCalendar: Calendar = .current) -> Calendar {
        guard let firstWeekday else { return baseCalendar }
        var copy = baseCalendar
        copy.firstWeekday = firstWeekday
        return copy
    }
}

enum TimeFormatOption: String, CaseIterable, Identifiable, Hashable {
    case system = "System"
    case twelveHour = "12-Hour"
    case twentyFourHour = "24-Hour"

    var id: String { rawValue }

    var overrideLocale: Locale? {
        switch self {
        case .system:
            return nil
        case .twelveHour:
            return Locale(identifier: "en_US")
        case .twentyFourHour:
            return Locale(identifier: "en_GB")
        }
    }

    func formatTime(_ date: Date, calendar: Calendar = .current) -> String {
        if let overrideLocale {
            return date.formatted(
                Date.FormatStyle(
                    date: .omitted,
                    time: .shortened,
                    locale: overrideLocale,
                    calendar: calendar,
                    timeZone: calendar.timeZone
                )
            )
        }
        return date.formatted(
            Date.FormatStyle(
                date: .omitted,
                time: .shortened,
                locale: calendar.locale ?? .autoupdatingCurrent,
                calendar: calendar,
                timeZone: calendar.timeZone
            )
        )
    }

    func formatHourLabel(hour: Int, calendar: Calendar = .current) -> String {
        switch self {
        case .twentyFourHour:
            return String(format: "%02d:00", hour)
        case .twelveHour:
            let sampleDate = calendar.date(from: DateComponents(hour: hour, minute: 0)) ?? .now
            return sampleDate.formatted(
                Date.FormatStyle(
                    locale: overrideLocale ?? calendar.locale ?? .autoupdatingCurrent,
                    calendar: calendar,
                    timeZone: calendar.timeZone
                ).hour()
            )
        case .system:
            let sampleDate = calendar.date(from: DateComponents(hour: hour, minute: 0)) ?? .now
            return sampleDate.formatted(
                Date.FormatStyle(
                    locale: calendar.locale ?? .autoupdatingCurrent,
                    calendar: calendar,
                    timeZone: calendar.timeZone
                ).hour()
            )
        }
    }
}

enum DefaultEventDuration: Int, CaseIterable, Identifiable, Hashable {
    case thirtyMinutes = 30
    case oneHour = 60
    case twoHours = 120

    var id: Int { rawValue }

    var minutes: Int { rawValue }

    var title: String {
        switch self {
        case .thirtyMinutes:
            return "30 minutes"
        case .oneHour:
            return "1 hour"
        case .twoHours:
            return "2 hours"
        }
    }
}

@MainActor
@Observable
final class AppSettings {
    private enum Keys {
        static let appearance = "settings.appearance"
        static let defaultLaunchView = "settings.defaultLaunchView"
        static let weekStart = "settings.weekStart"
        static let timeFormat = "settings.timeFormat"
        static let showTodayButton = "settings.showTodayButton"
        static let defaultReminder = "settings.defaultReminder"
        static let defaultEventDuration = "settings.defaultEventDuration"
        static let dateTextColor = "settings.theme.dateTextColor"
        static let holidayDateTextColor = "settings.theme.holidayDateTextColor"
        static let syncHolidayCalendarColor = "settings.theme.syncHolidayCalendarColor"
        static let todayHighlightColor = "settings.theme.todayHighlightColor"
        #if DEBUG
        static let useSampleData = "settings.debug.useSampleData"
        static let simulateLoggedIn = "settings.debug.simulateLoggedIn"
        #endif
    }

    @ObservationIgnored private let userDefaults: UserDefaults?

    var appearance: AppAppearance {
        didSet { persist(appearance.rawValue, forKey: Keys.appearance) }
    }

    var defaultLaunchView: CalendarDisplayMode {
        didSet { persist(defaultLaunchView.rawValue, forKey: Keys.defaultLaunchView) }
    }

    var weekStart: WeekStartOption {
        didSet { persist(weekStart.rawValue, forKey: Keys.weekStart) }
    }

    var timeFormat: TimeFormatOption {
        didSet { persist(timeFormat.rawValue, forKey: Keys.timeFormat) }
    }

    var showTodayButton: Bool {
        didSet { persist(showTodayButton, forKey: Keys.showTodayButton) }
    }

    var defaultReminder: EventReminderOption {
        didSet { persist(defaultReminder.rawValue, forKey: Keys.defaultReminder) }
    }

    var defaultEventDuration: DefaultEventDuration {
        didSet { persist(defaultEventDuration.rawValue, forKey: Keys.defaultEventDuration) }
    }

    var dateTextColor: ThemeColor? {
        didSet { persistColor(dateTextColor, forKey: Keys.dateTextColor) }
    }

    var holidayDateTextColor: ThemeColor? {
        didSet { persistColor(holidayDateTextColor, forKey: Keys.holidayDateTextColor) }
    }

    var syncHolidayCalendarColor: Bool {
        didSet { persist(syncHolidayCalendarColor, forKey: Keys.syncHolidayCalendarColor) }
    }

    var todayHighlightColor: ThemeColor? {
        didSet { persistColor(todayHighlightColor, forKey: Keys.todayHighlightColor) }
    }

    var theme: CalendarTheme {
        CalendarTheme(
            dateTextColor: dateTextColor,
            holidayDateTextColor: holidayDateTextColor,
            syncHolidayCalendarColor: syncHolidayCalendarColor,
            todayHighlightColor: todayHighlightColor
        )
    }

    #if DEBUG
    var useSampleData: Bool {
        didSet { persist(useSampleData, forKey: Keys.useSampleData) }
    }

    var simulateLoggedIn: Bool {
        didSet { persist(simulateLoggedIn, forKey: Keys.simulateLoggedIn) }
    }
    #endif

    /// Whether the user currently has an active account session.
    /// Login is not yet implemented, so production builds always return `false`.
    var isUserLoggedIn: Bool {
        #if DEBUG
        return simulateLoggedIn
        #else
        return false
        #endif
    }

    init(
        userDefaults: UserDefaults = .standard,
        inMemory: Bool = false
    ) {
        self.userDefaults = inMemory ? nil : userDefaults

        if inMemory {
            self.appearance = .system
            self.defaultLaunchView = .month
            self.weekStart = .system
            self.timeFormat = .system
            self.showTodayButton = false
            self.defaultReminder = .none
            self.defaultEventDuration = .oneHour
            self.dateTextColor = nil
            self.holidayDateTextColor = nil
            self.syncHolidayCalendarColor = true
            self.todayHighlightColor = nil
            #if DEBUG
            self.useSampleData = false
            self.simulateLoggedIn = false
            #endif
        } else {
            self.appearance = userDefaults.string(forKey: Keys.appearance)
                .flatMap(AppAppearance.init(rawValue:)) ?? .system
            self.defaultLaunchView = userDefaults.string(forKey: Keys.defaultLaunchView)
                .flatMap(CalendarDisplayMode.init(rawValue:)) ?? .month
            self.weekStart = userDefaults.string(forKey: Keys.weekStart)
                .flatMap(WeekStartOption.init(rawValue:)) ?? .system
            self.timeFormat = userDefaults.string(forKey: Keys.timeFormat)
                .flatMap(TimeFormatOption.init(rawValue:)) ?? .system
            self.showTodayButton = userDefaults.object(forKey: Keys.showTodayButton) as? Bool ?? false
            self.defaultReminder = userDefaults.string(forKey: Keys.defaultReminder)
                .flatMap(EventReminderOption.init(rawValue:)) ?? .none
            let savedMinutes = userDefaults.integer(forKey: Keys.defaultEventDuration)
            self.defaultEventDuration = DefaultEventDuration(rawValue: savedMinutes) ?? .oneHour

            self.dateTextColor = Self.loadColor(from: userDefaults, forKey: Keys.dateTextColor)
            self.holidayDateTextColor = Self.loadColor(from: userDefaults, forKey: Keys.holidayDateTextColor)
            self.syncHolidayCalendarColor = userDefaults.object(forKey: Keys.syncHolidayCalendarColor) as? Bool ?? true
            self.todayHighlightColor = Self.loadColor(from: userDefaults, forKey: Keys.todayHighlightColor)

            #if DEBUG
            self.useSampleData = userDefaults.bool(forKey: Keys.useSampleData)
            self.simulateLoggedIn = userDefaults.bool(forKey: Keys.simulateLoggedIn)
            #endif
        }
    }

    func resetThemeToDefaults() {
        dateTextColor = nil
        holidayDateTextColor = nil
        syncHolidayCalendarColor = true
        todayHighlightColor = nil
    }

    func resetToDefaults() {
        appearance = .system
        defaultLaunchView = .month
        weekStart = .system
        timeFormat = .system
        showTodayButton = false
        defaultReminder = .none
        defaultEventDuration = .oneHour
        resetThemeToDefaults()
        #if DEBUG
        useSampleData = false
        simulateLoggedIn = false
        #endif
    }

    private func persist(_ value: Any, forKey key: String) {
        userDefaults?.set(value, forKey: key)
    }

    private func persistColor(_ color: ThemeColor?, forKey key: String) {
        guard let userDefaults else { return }
        guard let color else {
            userDefaults.removeObject(forKey: key)
            return
        }
        userDefaults.set(color.rgbaComponents, forKey: key)
    }

    private static func loadColor(from userDefaults: UserDefaults, forKey key: String) -> ThemeColor? {
        guard let components = userDefaults.array(forKey: key) as? [Double] else { return nil }
        return ThemeColor(rgbaComponents: components)
    }
}
