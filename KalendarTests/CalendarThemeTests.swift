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
        let customToday = ThemeColor(red: 0.93, green: 0.36, blue: 0.32)

        settings.weekStart = .monday
        settings.backgroundStyle = .color
        settings.backgroundColor = customBg
        settings.backgroundDimOpacity = 0.5
        settings.backgroundBlurRadius = 12.0
        settings.dateTextColor = customDate
        settings.todayHighlightColor = customToday

        let reloaded = AppSettings(userDefaults: defaults, imageStorage: imageStorage)
        #expect(reloaded.backgroundStyle == .color)
        #expect(reloaded.backgroundColor == customBg)
        #expect(reloaded.backgroundDimOpacity == 0.5)
        #expect(reloaded.backgroundBlurRadius == 12.0)
        #expect(reloaded.dateTextColor == customDate)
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
        reloaded.resetThemeToDefaults()
        #expect(reloaded.backgroundStyle == .system)
        #expect(reloaded.backgroundColor == .defaultBackground)
        #expect(reloaded.backgroundDimOpacity == CalendarTheme.defaultDimOpacity)
        #expect(reloaded.backgroundBlurRadius == CalendarTheme.defaultBlurRadius)
        #expect(reloaded.dateTextColor == nil)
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

        let loaded = AppSettings(userDefaults: defaults, imageStorage: InMemoryThemeImageStorage())
        #expect(loaded.backgroundStyle == .system)
        #expect(loaded.backgroundColor == .defaultBackground)
        #expect(loaded.backgroundDimOpacity == CalendarTheme.dimOpacityRange.upperBound)
        #expect(loaded.backgroundBlurRadius == CalendarTheme.blurRadiusRange.lowerBound)
        #expect(loaded.dateTextColor == nil)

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
}
