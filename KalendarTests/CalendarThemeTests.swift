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
        let suiteName = "kalendar.tests.theme.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        return (defaults, suiteName)
    }

    @Test func themeColorClampsComponentsAndParsesHex() throws {
        let clamped = ThemeColor(red: -0.5, green: 1.8, blue: 0.5, alpha: 2.0)
        #expect(clamped.red == 0.0)
        #expect(clamped.green == 1.0)
        #expect(clamped.blue == 0.5)
        #expect(clamped.alpha == 1.0)

        let sixDigit = try #require(ThemeColor(hex: "#336699"))
        #expect(sixDigit.hexString == "#336699")
        #expect(sixDigit.alpha == 1.0)

        let eightDigit = try #require(ThemeColor(hex: "FF000080"))
        #expect(eightDigit.red == 1.0)
        #expect(eightDigit.green == 0.0)
        #expect(eightDigit.blue == 0.0)
        #expect(abs(eightDigit.alpha - (128.0 / 255.0)) < 0.01)

        #expect(ThemeColor(hex: "not-a-color") == nil)
        #expect(ThemeColor(hex: "#12345") == nil)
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
        let customToday = ThemeColor(red: 0.93, green: 0.36, blue: 0.32)

        settings.weekStart = .monday
        settings.dateTextColor = customDate
        settings.todayHighlightColor = customToday

        let reloaded = AppSettings(userDefaults: defaults)
        #expect(reloaded.dateTextColor == customDate)
        #expect(reloaded.todayHighlightColor == customToday)

        // Reset theme only preserves non-theme settings
        reloaded.resetThemeToDefaults()
        #expect(reloaded.dateTextColor == nil)
        #expect(reloaded.todayHighlightColor == nil)
        #expect(reloaded.weekStart == .monday)
    }

    @Test func appSettingsFallsBackOnInvalidThemeData() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("corrupt", forKey: "settings.theme.dateTextColor")
        defaults.set([0.5, 0.5], forKey: "settings.theme.todayHighlightColor")

        let loaded = AppSettings(userDefaults: defaults)
        #expect(loaded.dateTextColor == nil)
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
        #expect(defaults.resolvedTodayHighlightColor == .accentColor)
        #expect(defaults.resolvedTodaySelectedTextColor == .white)
        #expect(defaults.resolvedSelectedDayCircleColor == .primary)
        #expect(defaults.resolvedCurrentTimeIndicatorColor == .red)
        #expect(defaults.resolvedDateTextColor(isCurrentMonth: true) == .primary)

        let brightToday = ThemeColor(red: 0.95, green: 0.92, blue: 0.70)
        let darkDate = ThemeColor(red: 0.12, green: 0.18, blue: 0.28)
        let custom = CalendarTheme(
            dateTextColor: darkDate,
            todayHighlightColor: brightToday
        )
        #expect(custom.resolvedTodayHighlightColor == brightToday.color)
        #expect(custom.resolvedTodaySelectedTextColor == .black)
        #expect(custom.resolvedCurrentTimeIndicatorColor == brightToday.color)
        #expect(custom.resolvedSelectedDayCircleColor == darkDate.color)
        #expect(custom.resolvedSelectedDayTextColor == .white)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: true) == darkDate.color)

        let presetGroups = [
            ThemeColor.dateTextPresets,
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
        inMemory.todayHighlightColor = ThemeColor(red: 0.9, green: 0.2, blue: 0.2)

        #expect(defaults.object(forKey: "settings.theme.dateTextColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.todayHighlightColor") == nil)

        let persisted = AppSettings(userDefaults: defaults)
        persisted.dateTextColor = ThemeColor(red: 0.2, green: 0.2, blue: 0.2)
        persisted.todayHighlightColor = ThemeColor(red: 0.8, green: 0.3, blue: 0.3)

        persisted.resetToDefaults()
        #expect(persisted.dateTextColor == nil)
        #expect(persisted.todayHighlightColor == nil)
    }
}
