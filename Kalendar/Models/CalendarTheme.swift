//
//  CalendarTheme.swift
//  Kalendar
//

import Foundation
import SwiftUI
import UIKit

struct ThemeColor: Equatable, Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
        self.alpha = Self.clamp(alpha)
    }

    init?(rgbaComponents: [Double]) {
        guard rgbaComponents.count == 4 else { return nil }
        self.init(
            red: rgbaComponents[0],
            green: rgbaComponents[1],
            blue: rgbaComponents[2],
            alpha: rgbaComponents[3]
        )
    }

    var rgbaComponents: [Double] {
        [red, green, blue, alpha]
    }

    init(color: Color) {
        let uiColor = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0

        if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
            self.init(red: Double(r), green: Double(g), blue: Double(b), alpha: Double(a))
        } else if let srgbColor = uiColor.cgColor.converted(
            to: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            intent: .defaultIntent,
            options: nil
        ), let components = srgbColor.components, components.count >= 3 {
            let alphaComponent = components.count >= 4 ? components[3] : 1.0
            self.init(
                red: Double(components[0]),
                green: Double(components[1]),
                blue: Double(components[2]),
                alpha: Double(alphaComponent)
            )
        } else {
            self.init(red: 0, green: 0, blue: 0, alpha: 1)
        }
    }

    init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6 || cleaned.count == 8,
              let value = UInt64(cleaned, radix: 16) else {
            return nil
        }

        if cleaned.count == 6 {
            self.init(
                red: Double((value & 0xFF0000) >> 16) / 255.0,
                green: Double((value & 0x00FF00) >> 8) / 255.0,
                blue: Double(value & 0x0000FF) / 255.0,
                alpha: 1.0
            )
        } else {
            self.init(
                red: Double((value & 0xFF000000) >> 24) / 255.0,
                green: Double((value & 0x00FF0000) >> 16) / 255.0,
                blue: Double((value & 0x0000FF00) >> 8) / 255.0,
                alpha: Double(value & 0x000000FF) / 255.0
            )
        }
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    var hexString: String {
        let r = Int((red * 255.0).rounded())
        let g = Int((green * 255.0).rounded())
        let b = Int((blue * 255.0).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    /// Relative luminance approximation (Rec. 709) used to pick legible foreground text over this color.
    var relativeLuminance: Double {
        0.2126 * red + 0.7152 * green + 0.0722 * blue
    }

    var contrastingForegroundColor: Color {
        relativeLuminance > 0.6 ? .black : .white
    }

    private static func clamp(_ value: Double) -> Double {
        min(max(value, 0.0), 1.0)
    }
}

struct ThemeColorPreset: Identifiable, Hashable, Sendable {
    let name: String
    let color: ThemeColor

    var id: String { name }
}

extension ThemeColor {
    static let defaultBackground = ThemeColor(red: 0.96, green: 0.95, blue: 0.92) // Warm Paper

    static let backgroundPresets: [ThemeColorPreset] = [
        ThemeColorPreset(name: "Warm Paper", color: ThemeColor(red: 0.96, green: 0.95, blue: 0.92)),
        ThemeColorPreset(name: "Sage Mist", color: ThemeColor(red: 0.90, green: 0.94, blue: 0.91)),
        ThemeColorPreset(name: "Sky Wash", color: ThemeColor(red: 0.90, green: 0.94, blue: 0.98)),
        ThemeColorPreset(name: "Lavender Haze", color: ThemeColor(red: 0.94, green: 0.92, blue: 0.97)),
        ThemeColorPreset(name: "Rose Clay", color: ThemeColor(red: 0.97, green: 0.92, blue: 0.92)),
        ThemeColorPreset(name: "Slate Night", color: ThemeColor(red: 0.12, green: 0.15, blue: 0.20)),
        ThemeColorPreset(name: "Deep Forest", color: ThemeColor(red: 0.11, green: 0.18, blue: 0.15)),
        ThemeColorPreset(name: "Midnight Plum", color: ThemeColor(red: 0.17, green: 0.12, blue: 0.20))
    ]

    static let dateTextPresets: [ThemeColorPreset] = [
        ThemeColorPreset(name: "Charcoal", color: ThemeColor(red: 0.15, green: 0.16, blue: 0.18)),
        ThemeColorPreset(name: "Ivory", color: ThemeColor(red: 0.96, green: 0.95, blue: 0.92)),
        ThemeColorPreset(name: "Navy", color: ThemeColor(red: 0.12, green: 0.24, blue: 0.45)),
        ThemeColorPreset(name: "Forest", color: ThemeColor(red: 0.13, green: 0.36, blue: 0.24)),
        ThemeColorPreset(name: "Espresso", color: ThemeColor(red: 0.33, green: 0.22, blue: 0.16)),
        ThemeColorPreset(name: "Plum", color: ThemeColor(red: 0.38, green: 0.18, blue: 0.42))
    ]

    static let todayHighlightPresets: [ThemeColorPreset] = [
        ThemeColorPreset(name: "Coral", color: ThemeColor(red: 0.93, green: 0.36, blue: 0.32)),
        ThemeColorPreset(name: "Cobalt", color: ThemeColor(red: 0.16, green: 0.46, blue: 0.92)),
        ThemeColorPreset(name: "Emerald", color: ThemeColor(red: 0.14, green: 0.65, blue: 0.44)),
        ThemeColorPreset(name: "Amber", color: ThemeColor(red: 0.90, green: 0.56, blue: 0.12)),
        ThemeColorPreset(name: "Violet", color: ThemeColor(red: 0.55, green: 0.32, blue: 0.88)),
        ThemeColorPreset(name: "Rose", color: ThemeColor(red: 0.88, green: 0.28, blue: 0.52))
    ]

    static let holidayDateTextPresets: [ThemeColorPreset] = [
        ThemeColorPreset(name: "Crimson", color: ThemeColor(red: 0.86, green: 0.18, blue: 0.22)),
        ThemeColorPreset(name: "Coral", color: ThemeColor(red: 0.93, green: 0.36, blue: 0.32)),
        ThemeColorPreset(name: "Rose", color: ThemeColor(red: 0.85, green: 0.24, blue: 0.48)),
        ThemeColorPreset(name: "Amber", color: ThemeColor(red: 0.85, green: 0.48, blue: 0.08)),
        ThemeColorPreset(name: "Plum", color: ThemeColor(red: 0.52, green: 0.24, blue: 0.68)),
        ThemeColorPreset(name: "Teal", color: ThemeColor(red: 0.10, green: 0.56, blue: 0.58))
    ]
}

enum CalendarBackgroundStyle: String, CaseIterable, Identifiable, Hashable, Sendable {
    case system = "System"
    case color = "Color"
    case image = "Image"

    var id: String { rawValue }
}

struct CalendarTheme: Equatable, Sendable {
    static let dimOpacityRange: ClosedRange<Double> = 0.0...0.7
    static let defaultDimOpacity: Double = 0.25
    static let blurRadiusRange: ClosedRange<Double> = 0.0...20.0
    static let defaultBlurRadius: Double = 0.0

    var backgroundStyle: CalendarBackgroundStyle = .system
    var backgroundColor: ThemeColor = .defaultBackground
    var backgroundImageData: Data? = nil
    var backgroundDimOpacity: Double = defaultDimOpacity
    var backgroundBlurRadius: Double = defaultBlurRadius
    var dateTextColor: ThemeColor? = nil
    var holidayDateTextColor: ThemeColor? = nil
    var syncHolidayCalendarColor: Bool = true
    var todayHighlightColor: ThemeColor? = nil

    static let `default` = CalendarTheme()

    var hasCustomBackground: Bool {
        switch backgroundStyle {
        case .system:
            return false
        case .color:
            return true
        case .image:
            return backgroundImageData != nil
        }
    }

    var resolvedTodayHighlightColor: Color {
        todayHighlightColor?.color ?? .accentColor
    }

    var resolvedTodaySelectedTextColor: Color {
        todayHighlightColor?.contrastingForegroundColor ?? .white
    }

    var resolvedSelectedDayCircleColor: Color {
        dateTextColor?.color ?? .primary
    }

    var resolvedSelectedDayTextColor: Color {
        dateTextColor?.contrastingForegroundColor ?? Color(.systemBackground)
    }

    var resolvedCurrentTimeIndicatorColor: Color {
        todayHighlightColor?.color ?? .red
    }

    func resolvedHolidayDateTextColor(isCurrentMonth: Bool = true) -> Color {
        let baseColor = holidayDateTextColor?.color ?? .red
        return isCurrentMonth ? baseColor : baseColor.opacity(0.4)
    }

    func resolvedDateTextColor(isCurrentMonth: Bool = true, isHoliday: Bool = false) -> Color {
        if isHoliday {
            return resolvedHolidayDateTextColor(isCurrentMonth: isCurrentMonth)
        }
        if let custom = dateTextColor {
            return isCurrentMonth ? custom.color : custom.color.opacity(0.4)
        }
        return isCurrentMonth ? .primary : .secondary.opacity(0.4)
    }

    func resolvedEventColor(for event: CalendarEvent) -> Color {
        if syncHolidayCalendarColor && event.isHoliday {
            return resolvedHolidayDateTextColor(isCurrentMonth: true)
        }
        return event.calendarColor
    }

    func resolvedCalendarColor(for calendar: CalendarItem) -> Color {
        if syncHolidayCalendarColor && calendar.isHolidayCalendar {
            return resolvedHolidayDateTextColor(isCurrentMonth: true)
        }
        return calendar.color
    }

    static func clampedDimOpacity(_ value: Double) -> Double {
        min(max(value, dimOpacityRange.lowerBound), dimOpacityRange.upperBound)
    }

    static func clampedBlurRadius(_ value: Double) -> Double {
        min(max(value, blurRadiusRange.lowerBound), blurRadiusRange.upperBound)
    }
}
