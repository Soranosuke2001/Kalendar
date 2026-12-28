//
//  CalendarThemeTests.swift
//  KalendarTests
//

import Foundation
import SwiftUI
import Testing
import UIKit
@testable import Kalendar

@MainActor
struct CalendarThemeTests {
    private func makeIsolatedDefaults() throws -> (UserDefaults, String) {
        let suiteName = "kalendar.tests.theme.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        return (defaults, suiteName)
    }

    private func makeSamplePNGData(size: CGSize = CGSize(width: 16, height: 16)) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        return try #require(image.pngData())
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

    @Test func calendarThemeHasCustomBackgroundReflectsStyleAndImageAvailability() {
        var theme = CalendarTheme.default
        #expect(theme.hasCustomBackground == false)

        theme.backgroundStyle = .color
        #expect(theme.hasCustomBackground == true)

        theme.backgroundStyle = .image
        theme.backgroundImageData = nil
        #expect(theme.hasCustomBackground == false)

        theme.backgroundImageData = Data([0x01, 0x02])
        #expect(theme.hasCustomBackground == true)
    }

    @Test func calendarThemeClampsDimAndBlurRanges() {
        #expect(CalendarTheme.clampedDimOpacity(-0.3) == 0.0)
        #expect(CalendarTheme.clampedDimOpacity(0.4) == 0.4)
        #expect(CalendarTheme.clampedDimOpacity(0.95) == 0.7)

        #expect(CalendarTheme.clampedBlurRadius(-5.0) == 0.0)
        #expect(CalendarTheme.clampedBlurRadius(8.0) == 8.0)
        #expect(CalendarTheme.clampedBlurRadius(50.0) == 20.0)
    }

    @Test func appSettingsPersistsThemeAndResetsCleanly() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let imageStorage = InMemoryThemeImageStorage()
        let settings = AppSettings(userDefaults: defaults, imageStorage: imageStorage)
        let customBg = ThemeColor(red: 0.2, green: 0.3, blue: 0.4)
        let customDate = ThemeColor(red: 0.9, green: 0.9, blue: 0.85)
        let customHoliday = ThemeColor(red: 0.52, green: 0.24, blue: 0.68)
        let customToday = ThemeColor(red: 0.93, green: 0.36, blue: 0.32)

        settings.weekStart = .monday
        settings.backgroundStyle = .color
        settings.backgroundColor = customBg
        settings.backgroundDimOpacity = 0.5
        settings.backgroundBlurRadius = 12.0
        settings.dateTextColor = customDate
        settings.holidayDateTextColor = customHoliday
        settings.syncHolidayCalendarColor = false
        settings.todayHighlightColor = customToday

        let reloaded = AppSettings(userDefaults: defaults, imageStorage: imageStorage)
        #expect(reloaded.backgroundStyle == .color)
        #expect(reloaded.backgroundColor == customBg)
        #expect(reloaded.backgroundDimOpacity == 0.5)
        #expect(reloaded.backgroundBlurRadius == 12.0)
        #expect(reloaded.dateTextColor == customDate)
        #expect(reloaded.holidayDateTextColor == customHoliday)
        #expect(reloaded.syncHolidayCalendarColor == false)
        #expect(reloaded.todayHighlightColor == customToday)

        // Setting image switches style to .image and persists via imageStorage
        let sampleImage = Data([0xFF, 0xD8, 0xFF, 0xE0])
        try reloaded.setBackgroundImageData(sampleImage)
        #expect(reloaded.backgroundStyle == .image)
        #expect(reloaded.backgroundImageData == sampleImage)
        #expect(reloaded.theme.hasCustomBackground == true)

        // Removing image clears data and returns to .system
        reloaded.removeBackgroundImage()
        #expect(reloaded.backgroundImageData == nil)
        #expect(reloaded.backgroundStyle == .system)

        // Reset theme only preserves non-theme settings
        reloaded.backgroundStyle = .color
        reloaded.dateTextColor = customDate
        reloaded.holidayDateTextColor = customHoliday
        reloaded.syncHolidayCalendarColor = false
        reloaded.resetThemeToDefaults()
        #expect(reloaded.backgroundStyle == .system)
        #expect(reloaded.backgroundColor == .defaultBackground)
        #expect(reloaded.backgroundDimOpacity == CalendarTheme.defaultDimOpacity)
        #expect(reloaded.backgroundBlurRadius == CalendarTheme.defaultBlurRadius)
        #expect(reloaded.dateTextColor == nil)
        #expect(reloaded.holidayDateTextColor == nil)
        #expect(reloaded.syncHolidayCalendarColor == true)
        #expect(reloaded.todayHighlightColor == nil)
        #expect(reloaded.weekStart == .monday)
    }

    @Test func appSettingsClampsOutOfRangeThemeValuesAndFallsBackOnInvalidData() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set("invalid", forKey: "settings.theme.backgroundStyle")
        defaults.set([0.5, 0.5], forKey: "settings.theme.backgroundColor")
        defaults.set(5.0, forKey: "settings.theme.backgroundDimOpacity")
        defaults.set(-10.0, forKey: "settings.theme.backgroundBlurRadius")
        defaults.set("corrupt", forKey: "settings.theme.dateTextColor")
        defaults.set("corrupt", forKey: "settings.theme.holidayDateTextColor")

        let loaded = AppSettings(userDefaults: defaults, imageStorage: InMemoryThemeImageStorage())
        #expect(loaded.backgroundStyle == .system)
        #expect(loaded.backgroundColor == .defaultBackground)
        #expect(loaded.backgroundDimOpacity == CalendarTheme.dimOpacityRange.upperBound)
        #expect(loaded.backgroundBlurRadius == CalendarTheme.blurRadiusRange.lowerBound)
        #expect(loaded.dateTextColor == nil)
        #expect(loaded.holidayDateTextColor == nil)

        loaded.backgroundDimOpacity = 99.0
        loaded.backgroundBlurRadius = 99.0
        #expect(loaded.backgroundDimOpacity == CalendarTheme.dimOpacityRange.upperBound)
        #expect(loaded.backgroundBlurRadius == CalendarTheme.blurRadiusRange.upperBound)
    }

    @Test func diskThemeImageStorageSavesLoadsDeletesAndRejectsInvalidData() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("kalendar-theme-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = DiskThemeImageStorage(directoryURL: tempDir, maxPixelDimension: 128)
        #expect(storage.loadBackgroundImageData() == nil)

        #expect(throws: ThemeImageStorageError.self) {
            _ = try storage.saveBackgroundImageData(Data("not-an-image".utf8))
        }

        let pngData = try makeSamplePNGData(size: CGSize(width: 256, height: 128))
        let saved = try storage.saveBackgroundImageData(pngData)
        #expect(!saved.isEmpty)

        let loaded = try #require(storage.loadBackgroundImageData())
        #expect(loaded == saved)

        let decodedImage = try #require(UIImage(data: loaded))
        let maxSide = max(decodedImage.size.width * decodedImage.scale, decodedImage.size.height * decodedImage.scale)
        #expect(maxSide <= 128)

        storage.deleteBackgroundImage()
        #expect(storage.loadBackgroundImageData() == nil)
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
        #expect(defaults.resolvedHolidayDateTextColor(isCurrentMonth: true) == .red)
        #expect(defaults.resolvedDateTextColor(isCurrentMonth: true, isHoliday: true) == .red)
        #expect(defaults.resolvedDateTextColor(isCurrentMonth: false, isHoliday: true) == Color.red.opacity(0.4))

        let brightToday = ThemeColor(red: 0.95, green: 0.92, blue: 0.70)
        let darkDate = ThemeColor(red: 0.12, green: 0.18, blue: 0.28)
        let customHoliday = ThemeColor(red: 0.52, green: 0.24, blue: 0.68)
        let custom = CalendarTheme(
            backgroundStyle: .color,
            dateTextColor: darkDate,
            holidayDateTextColor: customHoliday,
            todayHighlightColor: brightToday
        )
        #expect(custom.resolvedTodayHighlightColor == brightToday.color)
        #expect(custom.resolvedTodaySelectedTextColor == .black)
        #expect(custom.resolvedCurrentTimeIndicatorColor == brightToday.color)
        #expect(custom.resolvedSelectedDayCircleColor == darkDate.color)
        #expect(custom.resolvedSelectedDayTextColor == .white)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: true) == darkDate.color)
        #expect(custom.resolvedHolidayDateTextColor(isCurrentMonth: true) == customHoliday.color)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: true, isHoliday: true) == customHoliday.color)
        #expect(custom.resolvedDateTextColor(isCurrentMonth: false, isHoliday: true) == customHoliday.color.opacity(0.4))

        let presetGroups = [
            ThemeColor.backgroundPresets,
            ThemeColor.dateTextPresets,
            ThemeColor.holidayDateTextPresets,
            ThemeColor.todayHighlightPresets
        ]
        for group in presetGroups {
            #expect(!group.isEmpty)
            #expect(Set(group.map(\.id)).count == group.count)
        }
    }

    @Test func appSettingsInMemoryIsolationAndFullResetClearsThemeAndImage() throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let inMemory = AppSettings(userDefaults: defaults, inMemory: true)
        inMemory.backgroundStyle = .color
        inMemory.backgroundColor = ThemeColor(red: 0.3, green: 0.4, blue: 0.5)
        inMemory.backgroundDimOpacity = 0.55
        inMemory.backgroundBlurRadius = 10.0
        inMemory.dateTextColor = ThemeColor(red: 0.1, green: 0.1, blue: 0.1)
        inMemory.holidayDateTextColor = ThemeColor(red: 0.85, green: 0.24, blue: 0.48)
        inMemory.syncHolidayCalendarColor = false
        inMemory.todayHighlightColor = ThemeColor(red: 0.9, green: 0.2, blue: 0.2)
        try inMemory.setBackgroundImageData(Data([0x01, 0x02, 0x03]))

        #expect(defaults.object(forKey: "settings.theme.backgroundStyle") == nil)
        #expect(defaults.object(forKey: "settings.theme.backgroundColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.backgroundDimOpacity") == nil)
        #expect(defaults.object(forKey: "settings.theme.backgroundBlurRadius") == nil)
        #expect(defaults.object(forKey: "settings.theme.dateTextColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.holidayDateTextColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.syncHolidayCalendarColor") == nil)
        #expect(defaults.object(forKey: "settings.theme.todayHighlightColor") == nil)

        let imageStorage = InMemoryThemeImageStorage()
        let persisted = AppSettings(userDefaults: defaults, imageStorage: imageStorage)
        persisted.dateTextColor = ThemeColor(red: 0.2, green: 0.2, blue: 0.2)
        persisted.holidayDateTextColor = ThemeColor(red: 0.85, green: 0.24, blue: 0.48)
        persisted.syncHolidayCalendarColor = false
        persisted.todayHighlightColor = ThemeColor(red: 0.8, green: 0.3, blue: 0.3)
        try persisted.setBackgroundImageData(Data([0xAA, 0xBB]))
        #expect(imageStorage.loadBackgroundImageData() == Data([0xAA, 0xBB]))

        persisted.resetToDefaults()
        #expect(persisted.backgroundStyle == .system)
        #expect(persisted.backgroundImageData == nil)
        #expect(persisted.dateTextColor == nil)
        #expect(persisted.holidayDateTextColor == nil)
        #expect(persisted.syncHolidayCalendarColor == true)
        #expect(persisted.todayHighlightColor == nil)
        #expect(imageStorage.loadBackgroundImageData() == nil)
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

    @Test func diskThemeImageStorageDoesNotUpscaleSmallerImages() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("kalendar-theme-small-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = DiskThemeImageStorage(directoryURL: tempDir, maxPixelDimension: 512)
        let smallPNG = try makeSamplePNGData(size: CGSize(width: 32, height: 24))
        let saved = try storage.saveBackgroundImageData(smallPNG)

        let decodedImage = try #require(UIImage(data: saved))
        let width = decodedImage.size.width * decodedImage.scale
        let height = decodedImage.size.height * decodedImage.scale
        #expect(width == 32)
        #expect(height == 24)
    }

    @Test func appSettingsAsyncImageSavePersistsToDiskStorage() async throws {
        let (defaults, suiteName) = try makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("kalendar-theme-async-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let storage = DiskThemeImageStorage(directoryURL: tempDir, maxPixelDimension: 128)
        let settings = AppSettings(userDefaults: defaults, imageStorage: storage)

        let pngData = try makeSamplePNGData(size: CGSize(width: 256, height: 128))
        try await settings.setBackgroundImageDataAsync(pngData)

        #expect(settings.backgroundStyle == .image)
        let saved = try #require(settings.backgroundImageData)
        #expect(storage.loadBackgroundImageData() == saved)
    }
}
