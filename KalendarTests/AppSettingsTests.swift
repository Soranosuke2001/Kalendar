//
//  AppSettingsTests.swift
//  KalendarTests
//

import Foundation
import SwiftUI
import Testing
@testable import Kalendar

@MainActor
struct AppSettingsTests {
    private func makeIsolatedDefaults() throws -> (UserDefaults, String) {
        try TestFixtures.makeIsolatedDefaults(prefix: "kalendar.tests.settings")
    }

    @Test func appearanceMapsToColorScheme() {
        let cases: [(AppAppearance, ColorScheme?)] = [
            (.system, nil),
            (.light, .light),
            (.dark, .dark)
        ]
        for (appearance, expected) in cases {
            #expect(appearance.colorScheme == expected)
        }
    }

    @Test func weekStartOptionConfiguresCalendarFirstWeekday() {
        let base = TestFixtures.calendar(firstWeekday: 4)

        #expect(WeekStartOption.system.firstWeekday == nil)
        #expect(WeekStartOption.system.configuredCalendar(from: base).firstWeekday == 4)

        #expect(WeekStartOption.sunday.firstWeekday == 1)
        #expect(WeekStartOption.sunday.configuredCalendar(from: base).firstWeekday == 1)

        #expect(WeekStartOption.monday.firstWeekday == 2)
        #expect(WeekStartOption.monday.configuredCalendar(from: base).firstWeekday == 2)
    }

    @Test func timeFormatOptionFormatsTimesAndHourLabels() {
        let calendar = TestFixtures.calendar()
        let afternoon = TestFixtures.date(2026, 6, 15, hour: 14, minute: 30, calendar: calendar)

        #expect(TimeFormatOption.system.overrideLocale == nil)
        #expect(TimeFormatOption.twelveHour.overrideLocale?.identifier == "en_US")
        #expect(TimeFormatOption.twentyFourHour.overrideLocale?.identifier == "en_GB")

        #expect(TimeFormatOption.twentyFourHour.formatTime(afternoon, calendar: calendar) == "14:30")
        let twelveHourTime = TimeFormatOption.twelveHour.formatTime(afternoon, calendar: calendar)
        #expect(twelveHourTime.contains("2:30"))
        #expect(twelveHourTime.contains("PM"))
        #expect(!TimeFormatOption.system.formatTime(afternoon, calendar: calendar).isEmpty)

        #expect(TimeFormatOption.twentyFourHour.formatHourLabel(hour: 0, calendar: calendar) == "00:00")
        #expect(TimeFormatOption.twentyFourHour.formatHourLabel(hour: 9, calendar: calendar) == "09:00")
        #expect(TimeFormatOption.twentyFourHour.formatHourLabel(hour: 14, calendar: calendar) == "14:00")

        let midnight12 = TimeFormatOption.twelveHour.formatHourLabel(hour: 0, calendar: calendar)
        #expect(midnight12.contains("12") && midnight12.contains("AM"))
        let afternoon12 = TimeFormatOption.twelveHour.formatHourLabel(hour: 14, calendar: calendar)
        #expect(afternoon12.contains("2") && afternoon12.contains("PM"))
        #expect(!TimeFormatOption.system.formatHourLabel(hour: 9, calendar: calendar).isEmpty)
    }

    @Test func defaultEventDurationExposesMinutesAndTitle() {
        let cases: [(DefaultEventDuration, Int, String)] = [
            (.thirtyMinutes, 30, "30 minutes"),
            (.oneHour, 60, "1 hour"),
            (.twoHours, 120, "2 hours")
        ]
        for (duration, expectedMinutes, expectedTitle) in cases {
            #expect(duration.minutes == expectedMinutes)
            #expect(duration.title == expectedTitle)
        }
    }

    @Test func languageMapsToLocaleResolvesPreferredLanguagesAndConfiguresCalendar() {
        #expect(AppLanguage.system.languageCode == nil)
        #expect(AppLanguage.english.languageCode == "en")
        #expect(AppLanguage.japanese.languageCode == "ja")

        #expect(AppLanguage.english.locale.identifier == "en")
        #expect(AppLanguage.japanese.locale.identifier == "ja")

        #expect(AppLanguage.system.resolvedLanguage(preferredLanguages: ["ja-JP", "en-US"]) == .japanese)
        #expect(AppLanguage.system.resolvedLanguage(preferredLanguages: ["en-US", "ja-JP"]) == .english)
        #expect(AppLanguage.system.resolvedLanguage(preferredLanguages: ["fr-FR", "de-DE"]) == .english)
        #expect(AppLanguage.system.resolvedLanguage(preferredLanguages: ["fr-FR", "ja-JP"]) == .japanese)
        #expect(AppLanguage.english.resolvedLanguage(preferredLanguages: ["ja-JP"]) == .english)
        #expect(AppLanguage.japanese.resolvedLanguage(preferredLanguages: ["en-US"]) == .japanese)

        let base = TestFixtures.calendar(timeZoneIdentifier: "Asia/Tokyo", firstWeekday: 1)
        let systemCal = AppLanguage.system.configuredCalendar(from: base)
        #expect(systemCal.locale?.identifier == "en_US")
        #expect(systemCal.timeZone.identifier == "Asia/Tokyo")

        let japaneseCal = AppLanguage.japanese.configuredCalendar(from: base)
        #expect(japaneseCal.locale?.identifier == "ja")
        #expect(japaneseCal.firstWeekday == 1)
        #expect(japaneseCal.timeZone.identifier == "Asia/Tokyo")

        let settings = AppSettings(inMemory: true)
        settings.weekStart = .monday
        settings.language = .japanese
        let combined = settings.configuredCalendar(from: base)
        #expect(combined.firstWeekday == 2)
        #expect(combined.locale?.identifier == "ja")
    }

    @Test func persistsChangesAcrossInstancesAndResetsToDefaults() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(userDefaults: defaults)
        #expect(settings.language == .system)
        #expect(settings.showTodayButton == false)
        settings.appearance = .dark
        settings.language = .japanese
        settings.defaultLaunchView = .week
        settings.weekStart = .monday
        settings.timeFormat = .twentyFourHour
        settings.showTodayButton = true
        settings.defaultReminder = .thirtyMinutesBefore
        settings.defaultEventDuration = .twoHours
        #if DEBUG
        settings.useSampleData = true
        settings.simulateLoggedIn = true
        #expect(settings.isUserLoggedIn == true)
        #endif

        let reloaded = AppSettings(userDefaults: defaults)
        #expect(reloaded.appearance == .dark)
        #expect(reloaded.language == .japanese)
        #expect(reloaded.defaultLaunchView == .week)
        #expect(reloaded.weekStart == .monday)
        #expect(reloaded.timeFormat == .twentyFourHour)
        #expect(reloaded.showTodayButton == true)
        #expect(reloaded.defaultReminder == .thirtyMinutesBefore)
        #expect(reloaded.defaultEventDuration == .twoHours)
        #if DEBUG
        #expect(reloaded.useSampleData == true)
        #expect(reloaded.simulateLoggedIn == true)
        #expect(reloaded.isUserLoggedIn == true)
        #endif

        reloaded.resetToDefaults()
        let afterReset = AppSettings(userDefaults: defaults)
        #expect(afterReset.appearance == .system)
        #expect(afterReset.language == .system)
        #expect(afterReset.defaultLaunchView == .month)
        #expect(afterReset.weekStart == .system)
        #expect(afterReset.timeFormat == .system)
        #expect(afterReset.showTodayButton == false)
        #expect(afterReset.defaultReminder == .none)
        #expect(afterReset.defaultEventDuration == .oneHour)
        #if DEBUG
        #expect(afterReset.useSampleData == false)
        #expect(afterReset.simulateLoggedIn == false)
        #expect(afterReset.isUserLoggedIn == false)
        #endif
    }

    @Test func persistsYearAsDefaultLaunchView() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(userDefaults: defaults)
        settings.defaultLaunchView = .year

        let reloaded = AppSettings(userDefaults: defaults)
        #expect(reloaded.defaultLaunchView == .year)

        reloaded.resetToDefaults()
        #expect(AppSettings(userDefaults: defaults).defaultLaunchView == .month)
    }

    @Test func invalidStoredValuesFallBackToDefaultsAndInMemoryDoesNotPersist() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("invalid", forKey: "settings.appearance")
        defaults.set("invalid", forKey: "settings.language")
        defaults.set("invalid", forKey: "settings.defaultLaunchView")
        defaults.set("invalid", forKey: "settings.weekStart")
        defaults.set("invalid", forKey: "settings.timeFormat")
        defaults.set("invalid", forKey: "settings.showTodayButton")
        defaults.set("invalid", forKey: "settings.defaultReminder")
        defaults.set(999, forKey: "settings.defaultEventDuration")

        let loaded = AppSettings(userDefaults: defaults)
        #expect(loaded.appearance == .system)
        #expect(loaded.language == .system)
        #expect(loaded.defaultLaunchView == .month)
        #expect(loaded.weekStart == .system)
        #expect(loaded.timeFormat == .system)
        #expect(loaded.showTodayButton == false)
        #expect(loaded.defaultReminder == .none)
        #expect(loaded.defaultEventDuration == .oneHour)

        let inMemory = AppSettings(userDefaults: defaults, inMemory: true)
        #expect(inMemory.language == .system)
        #expect(inMemory.showTodayButton == false)
        inMemory.appearance = .light
        inMemory.language = .japanese
        inMemory.showTodayButton = true
        #expect(defaults.string(forKey: "settings.appearance") == "invalid")
        #expect(defaults.string(forKey: "settings.language") == "invalid")
        #expect(defaults.string(forKey: "settings.showTodayButton") == "invalid")

        // Legacy stored "Day" default launch view falls back cleanly to .month.
        defaults.set("Day", forKey: "settings.defaultLaunchView")
        #expect(AppSettings(userDefaults: defaults).defaultLaunchView == .month)
    }
}
