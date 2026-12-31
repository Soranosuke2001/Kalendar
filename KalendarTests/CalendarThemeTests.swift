//
//  CalendarThemeTests.swift
//  KalendarTests
//

import Foundation
import SwiftUI
import Testing
@testable import Kalendar

@MainActor
struct CalendarThemeTests {
    private func makeIsolatedDefaults() throws -> (UserDefaults, String) {
        try TestFixtures.makeIsolatedDefaults(prefix: "kalendar.tests.theme")
    }

    @Test func themeColorClampsComponents() {
        let clamped = ThemeColor(red: -0.5, green: 1.8, blue: 0.5, alpha: 2.0)
        #expect(clamped.red == 0.0)
        #expect(clamped.green == 1.0)
        #expect(clamped.blue == 0.5)
        #expect(clamped.alpha == 1.0)
    }

    @Test func themeColorContrastingForegroundRespectsLuminance() {
        let bright = ThemeColor(red: 0.95, green: 0.95, blue: 0.90)
        let dark = ThemeColor(red: 0.12, green: 0.15, blue: 0.22)

        #expect(bright.contrastingForegroundColor == .black)
        #expect(dark.contrastingForegroundColor == .white)
    }

    @Test func appSettingsPersistsThemeAndResetsCleanly() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(userDefaults: defaults)
        let customDate = ThemeColor(red: 0.9, green: 0.9, blue: 0.85)
        let customHoliday = ThemeColor(red: 0.52, green: 0.24, blue: 0.68)
        let customToday = ThemeColor(red: 0.93, green: 0.36, blue: 0.32)

        settings.weekStart = .monday
        settings.dateTextColor = customDate
        settings.holidayDateTextColor = customHoliday
        settings.syncHolidayCalendarColor = false
        settings.todayHighlightColor = customToday

        let reloaded = AppSettings(userDefaults: defaults)
        #expect(reloaded.dateTextColor == customDate)
        #expect(reloaded.holidayDateTextColor == customHoliday)
        #expect(reloaded.syncHolidayCalendarColor == false)
        #expect(reloaded.todayHighlightColor == customToday)

        // Reset theme only preserves non-theme settings
        reloaded.resetThemeToDefaults()
        #expect(reloaded.dateTextColor == nil)
        #expect(reloaded.holidayDateTextColor == nil)
        #expect(reloaded.syncHolidayCalendarColor == true)
        #expect(reloaded.todayHighlightColor == nil)
        #expect(reloaded.weekStart == .monday)
    }

    @Test func appSettingsFallsBackOnInvalidThemeData() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("corrupt", forKey: "settings.theme.dateTextColor")
        defaults.set("corrupt", forKey: "settings.theme.holidayDateTextColor")
        defaults.set([0.5, 0.5], forKey: "settings.theme.todayHighlightColor")

        let loaded = AppSettings(userDefaults: defaults)
        #expect(loaded.dateTextColor == nil)
        #expect(loaded.holidayDateTextColor == nil)
        #expect(loaded.todayHighlightColor == nil)
    }

    @Test func themeColorConvertsFromSwiftUIColorAndValidatesRGBAComponents() throws {
        let valid = try #require(ThemeColor(rgbaComponents: [0.2, 0.4, 0.6, 0.8]))
        #expect(valid.rgbaComponents == [0.2, 0.4, 0.6, 0.8])

        let clamped = try #require(ThemeColor(rgbaComponents: [-1.0, 2.0, 0.5, 1.5]))
        #expect(clamped.rgbaComponents == [0.0, 1.0, 0.5, 1.0])

        #expect(ThemeColor(rgbaComponents: [0.2, 0.4]) == nil)
        #expect(ThemeColor(rgbaComponents: [0.1, 0.2, 0.3, 0.4, 0.5]) == nil)

        let swiftUIColor = Color(.sRGB, red: 0.25, green: 0.5, blue: 0.75, opacity: 1.0)
        let converted = ThemeColor(color: swiftUIColor)
        #expect(abs(converted.red - 0.25) < 0.01)
        #expect(abs(converted.green - 0.5) < 0.01)
        #expect(abs(converted.blue - 0.75) < 0.01)
        #expect(abs(converted.alpha - 1.0) < 0.01)
    }

    @Test func calendarThemeResolvedColorsAndPresetUniqueness() {
        let defaults = CalendarTheme.default
        #expect(defaults.isDefault)
        #expect(defaults.resolvedTodayHighlightColor == .accentColor)
        #expect(defaults.resolvedTodaySelectedTextColor == .white)
        #expect(defaults.resolvedSelectedDayCircleColor == .accentColor)
        #expect(defaults.resolvedSelectedDayTextColor == .white)
        #expect(defaults.resolvedCurrentTimeIndicatorColor == .red)
        #expect(defaults.resolvedDateTextColor(isCurrentMonth: true) == .primary)
        #expect(defaults.resolvedHolidayDateTextColor(isCurrentMonth: true) == .red)
        #expect(defaults.resolvedDateTextColor(isCurrentMonth: true, isHoliday: true) == .red)
        #expect(defaults.resolvedDateTextColor(isCurrentMonth: false, isHoliday: true) == Color.red.opacity(0.4))
        #expect(defaults.dayForegroundColor(isSelected: true, isToday: false) == .white)
        #expect(defaults.dayBackgroundColor(isSelected: true, isToday: false) == .accentColor)
        #expect(defaults.dayForegroundColor(isSelected: false, isToday: true) == .accentColor)

        let brightToday = ThemeColor(red: 0.95, green: 0.92, blue: 0.70)
        let darkDate = ThemeColor(red: 0.12, green: 0.18, blue: 0.28)
        let customHoliday = ThemeColor(red: 0.52, green: 0.24, blue: 0.68)
        let custom = CalendarTheme(
            dateTextColor: darkDate,
            holidayDateTextColor: customHoliday,
            todayHighlightColor: brightToday
        )
        #expect(!custom.isDefault)
        #expect(custom.resolvedTodayHighlightColor == brightToday.color)
        #expect(custom.resolvedTodaySelectedTextColor == .black)
        #expect(custom.resolvedCurrentTimeIndicatorColor == brightToday.color)
        #expect(custom.resolvedSelectedDayCircleColor == brightToday.color)
        #expect(custom.resolvedSelectedDayTextColor == .black)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: true) == darkDate.color)
        #expect(custom.resolvedHolidayDateTextColor(isCurrentMonth: true) == customHoliday.color)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: true, isHoliday: true) == customHoliday.color)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: false, isHoliday: true) == customHoliday.color.opacity(0.4))
        #expect(custom.dayForegroundColor(isSelected: true, isToday: true) == .black)
        #expect(custom.dayForegroundColor(isSelected: true, isToday: false) == .black)
        #expect(custom.dayForegroundColor(isSelected: false, isToday: true) == brightToday.color)
        #expect(custom.dayForegroundColor(isSelected: false, isToday: false) == darkDate.color)
        #expect(custom.dayForegroundColor(isSelected: false, isToday: false, isHoliday: true) == customHoliday.color)
        #expect(custom.dayBackgroundColor(isSelected: true, isToday: true) == brightToday.color)
        #expect(custom.dayBackgroundColor(isSelected: true, isToday: false) == brightToday.color)
        #expect(custom.dayBackgroundColor(isSelected: false, isToday: false) == .clear)

        // Changing any theme option marks it as custom (not default)
        #expect(!CalendarTheme(dateTextColor: darkDate).isDefault)
        #expect(!CalendarTheme(holidayDateTextColor: customHoliday).isDefault)
        #expect(!CalendarTheme(syncHolidayCalendarColor: false).isDefault)
        #expect(!CalendarTheme(todayHighlightColor: brightToday).isDefault)

        let presetGroups = [
            ThemeColor.dateTextPresets,
            ThemeColor.holidayDateTextPresets,
            ThemeColor.todayHighlightPresets
        ]
        for group in presetGroups {
            #expect(!group.isEmpty)
            #expect(Set(group.map(\.id)).count == group.count)
        }
    }

    @Test func appSettingsInMemoryIsolationAndFullResetClearsTheme() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let inMemory = AppSettings(userDefaults: defaults, inMemory: true)
        inMemory.dateTextColor = ThemeColor(red: 0.1, green: 0.1, blue: 0.1)
        inMemory.holidayDateTextColor = ThemeColor(red: 0.85, green: 0.24, blue: 0.48)
        inMemory.syncHolidayCalendarColor = false
        inMemory.todayHighlightColor = ThemeColor(red: 0.9, green: 0.2, blue: 0.2)

        #expect(defaults.object(forKey: "settings.theme.dateTextColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.holidayDateTextColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.syncHolidayCalendarColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.todayHighlightColor") == nil)

        let persisted = AppSettings(userDefaults: defaults)
        persisted.dateTextColor = ThemeColor(red: 0.2, green: 0.2, blue: 0.2)
        persisted.holidayDateTextColor = ThemeColor(red: 0.85, green: 0.24, blue: 0.48)
        persisted.syncHolidayCalendarColor = false
        persisted.todayHighlightColor = ThemeColor(red: 0.8, green: 0.3, blue: 0.3)

        persisted.resetToDefaults()
        #expect(persisted.dateTextColor == nil)
        #expect(persisted.holidayDateTextColor == nil)
        #expect(persisted.syncHolidayCalendarColor == true)
        #expect(persisted.todayHighlightColor == nil)
    }

    @Test func holidayCalendarColorSyncResolvesEventAndCalendarColors() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        let holidayEvent = CalendarEvent(
            title: "Public Holiday",
            startDate: now,
            endDate: now,
            isAllDay: true,
            calendarTitle: "Holidays",
            calendarColor: .green,
            isHoliday: true
        )
        let regularEvent = CalendarEvent(
            title: "Standup",
            startDate: now,
            endDate: now.addingTimeInterval(3600),
            calendarTitle: "Work",
            calendarColor: .blue,
            isHoliday: false
        )
        let holidayCalendar = CalendarItem(
            id: "cal-hol",
            title: "US Holidays",
            color: .green,
            sourceIdentifier: "src-sub",
            sourceTitle: "Subscribed",
            allowsContentModifications: false
        )
        let workCalendar = CalendarItem(
            id: "cal-work",
            title: "Work",
            color: .blue,
            sourceIdentifier: "src-icloud",
            sourceTitle: "iCloud",
            allowsContentModifications: true
        )

        let customHoliday = ThemeColor(red: 0.52, green: 0.24, blue: 0.68)

        // Default synced + default red holiday color
        let defaultTheme = CalendarTheme.default
        #expect(defaultTheme.syncHolidayCalendarColor == true)
        #expect(defaultTheme.resolvedEventColor(for: holidayEvent) == .red)
        #expect(defaultTheme.resolvedEventColor(for: regularEvent) == .blue)
        #expect(defaultTheme.resolvedCalendarColor(for: holidayCalendar) == .red)
        #expect(defaultTheme.resolvedCalendarColor(for: workCalendar) == .blue)

        // Synced + custom holiday color
        let syncedCustom = CalendarTheme(
            holidayDateTextColor: customHoliday,
            syncHolidayCalendarColor: true
        )
        #expect(syncedCustom.resolvedEventColor(for: holidayEvent) == customHoliday.color)
        #expect(syncedCustom.resolvedEventColor(for: regularEvent) == .blue)
        #expect(syncedCustom.resolvedCalendarColor(for: holidayCalendar) == customHoliday.color)
        #expect(syncedCustom.resolvedCalendarColor(for: workCalendar) == .blue)

        // Unlinked keeps original calendar colors for holiday events and calendar swatch
        let unlinkedCustom = CalendarTheme(
            holidayDateTextColor: customHoliday,
            syncHolidayCalendarColor: false
        )
        #expect(unlinkedCustom.resolvedEventColor(for: holidayEvent) == .green)
        #expect(unlinkedCustom.resolvedEventColor(for: regularEvent) == .blue)
        #expect(unlinkedCustom.resolvedCalendarColor(for: holidayCalendar) == .green)
        #expect(unlinkedCustom.resolvedCalendarColor(for: workCalendar) == .blue)
    }
}
