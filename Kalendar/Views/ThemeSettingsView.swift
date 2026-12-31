//
//  ThemeSettingsView.swift
//  Kalendar
//

import Foundation
import SwiftUI

struct ThemeSettingsView: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section("Preview") {
                ThemePreviewCard(theme: settings.theme)
                    .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            }

            Section("Date Text Color") {
                PresetSwatchStrip(
                    presets: ThemeColor.dateTextPresets,
                    selectedColor: settings.dateTextColor
                ) { selected in
                    settings.dateTextColor = selected
                }

                ColorPicker(
                    "Custom Date Color",
                    selection: dateTextColorBinding,
                    supportsOpacity: false
                )
            }

            Section {
                PresetSwatchStrip(
                    presets: ThemeColor.holidayDateTextPresets,
                    selectedColor: settings.holidayDateTextColor,
                    automaticLabel: "Default",
                    automaticSwatchColor: .red
                ) { selected in
                    settings.holidayDateTextColor = selected
                }

                ColorPicker(
                    "Custom Holiday Color",
                    selection: holidayDateTextColorBinding,
                    supportsOpacity: false
                )

                Toggle("Match Holiday Calendar Color", isOn: $settings.syncHolidayCalendarColor)
            } header: {
                Text("Holiday Date Color")
            } footer: {
                Text("When enabled, holiday events and the Holidays calendar indicator use your holiday date color instead of the calendar's original color.")
            }

            Section("Current Day Highlight") {
                PresetSwatchStrip(
                    presets: ThemeColor.todayHighlightPresets,
                    selectedColor: settings.todayHighlightColor
                ) { selected in
                    settings.todayHighlightColor = selected
                }

                ColorPicker(
                    "Custom Highlight Color",
                    selection: todayHighlightColorBinding,
                    supportsOpacity: false
                )
            }

            Section {
                Button("Reset Theme", role: .destructive) {
                    settings.resetThemeToDefaults()
                }
            }
        }
        .navigationTitle("Calendar Theme")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var dateTextColorBinding: Binding<Color> {
        Binding(
            get: { settings.dateTextColor?.color ?? Color.primary },
            set: { settings.dateTextColor = ThemeColor(color: $0) }
        )
    }

    private var holidayDateTextColorBinding: Binding<Color> {
        Binding(
            get: { settings.holidayDateTextColor?.color ?? Color.red },
            set: { settings.holidayDateTextColor = ThemeColor(color: $0) }
        )
    }

    private var todayHighlightColorBinding: Binding<Color> {
        Binding(
            get: { settings.todayHighlightColor?.color ?? Color.accentColor },
            set: { settings.todayHighlightColor = ThemeColor(color: $0) }
        )
    }
}

private struct PresetSwatchStrip: View {
    let presets: [ThemeColorPreset]
    let selectedColor: ThemeColor?
    var automaticLabel: LocalizedStringKey = "Auto"
    var automaticSwatchColor: Color? = nil
    let onSelect: (ThemeColor?) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                Button {
                    onSelect(nil)
                } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            Circle()
                                .fill(automaticSwatchColor ?? Color(.secondarySystemBackground))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selectedColor == nil ? Color.accentColor : Color(.separator),
                                            lineWidth: selectedColor == nil ? 2.5 : 1
                                        )
                                )

                            if automaticSwatchColor != nil {
                                if selectedColor == nil {
                                    Image(systemName: "checkmark")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.white)
                                }
                            } else {
                                Image(systemName: "circle.lefthalf.filled")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                            }
                        }

                        Text(automaticLabel)
                            .font(.caption2)
                            .foregroundStyle(selectedColor == nil ? .primary : .secondary)
                    }
                    .frame(minWidth: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(automaticLabel))

                ForEach(presets) { preset in
                    let isSelected = selectedColor == preset.color
                    Button {
                        onSelect(preset.color)
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle()
                                    .fill(preset.color.color)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                isSelected ? Color.accentColor : Color(.separator).opacity(0.6),
                                                lineWidth: isSelected ? 2.5 : 1
                                            )
                                    )

                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(preset.color.contrastingForegroundColor)
                                }
                            }

                            Text(LocalizedStringKey(preset.name))
                                .font(.caption2)
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .lineLimit(1)
                        }
                        .frame(minWidth: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(LocalizedStringKey(preset.name)))
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct ThemePreviewCard: View {
    private struct PreviewDay: Identifiable {
        let weekdayIndex: Int
        let number: String
        let isToday: Bool
        let isSelected: Bool
        let isCurrentMonth: Bool
        let isHoliday: Bool

        var id: String { number }
    }

    @Environment(\.locale) private var locale
    let theme: CalendarTheme

    private let sampleDays: [PreviewDay] = [
        PreviewDay(weekdayIndex: 0, number: "30", isToday: false, isSelected: false, isCurrentMonth: false, isHoliday: false),
        PreviewDay(weekdayIndex: 1, number: "1", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekdayIndex: 2, number: "2", isToday: true, isSelected: false, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekdayIndex: 3, number: "3", isToday: false, isSelected: true, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekdayIndex: 4, number: "4", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekdayIndex: 5, number: "5", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: true),
        PreviewDay(weekdayIndex: 6, number: "6", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: false)
    ]

    private var previewCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar
    }

    private var previewMonthTitle: String {
        let sampleDate = previewCalendar.date(from: DateComponents(year: 2026, month: 12, day: 1)) ?? .now
        return sampleDate.formatted(
            Date.FormatStyle(locale: locale, calendar: previewCalendar).year().month(.wide)
        )
    }

    private var weekdaySymbols: [String] {
        previewCalendar.shortWeekdaySymbols
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(previewMonthTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(theme.resolvedDateTextColor(isCurrentMonth: true))
                Spacer()
                Text("Today")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.resolvedTodayHighlightColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(theme.resolvedTodayHighlightColor.opacity(0.14), in: Capsule())
            }

            HStack(spacing: 0) {
                ForEach(sampleDays) { day in
                    let symbol = weekdaySymbols.indices.contains(day.weekdayIndex)
                        ? weekdaySymbols[day.weekdayIndex].uppercased()
                        : ""
                    VStack(spacing: 4) {
                        Text(symbol)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(day.isToday ? theme.resolvedTodayHighlightColor : .secondary)

                        Text(day.number)
                            .font(.caption.weight(day.isToday || day.isSelected ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(
                                theme.dayForegroundColor(
                                    isSelected: day.isSelected,
                                    isToday: day.isToday,
                                    isHoliday: day.isHoliday,
                                    isCurrentMonth: day.isCurrentMonth
                                )
                            )
                            .frame(width: 28, height: 28)
                            .background(
                                Circle().fill(theme.dayBackgroundColor(isSelected: day.isSelected, isToday: day.isToday))
                            )

                        Circle()
                            .fill(
                                day.isHoliday
                                    ? (theme.syncHolidayCalendarColor
                                        ? theme.resolvedHolidayDateTextColor(isCurrentMonth: true)
                                        : Color.green)
                                    : Color.clear
                            )
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            HStack(spacing: 8) {
                Capsule()
                    .fill(theme.resolvedTodayHighlightColor)
                    .frame(width: 3, height: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Design Review")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("10:00 – 11:00")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(14)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color(.separator).opacity(0.4), lineWidth: 0.5)
        )
    }
}

#Preview {
    NavigationStack {
        ThemeSettingsView(settings: AppSettings(inMemory: true))
    }
}
