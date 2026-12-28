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
                                .fill(Color(.secondarySystemBackground))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selectedColor == nil ? Color.accentColor : Color(.separator),
                                            lineWidth: selectedColor == nil ? 2.5 : 1
                                        )
                                )

                            Image(systemName: "circle.lefthalf.filled")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                        }

                        Text("Auto")
                            .font(.caption2)
                            .foregroundStyle(selectedColor == nil ? .primary : .secondary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Automatic color")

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

                            Text(preset.name)
                                .font(.caption2)
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .lineLimit(1)
                        }
                        .frame(minWidth: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(preset.name)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct ThemePreviewCard: View {
    let theme: CalendarTheme

    private let sampleDays: [(weekday: String, number: String, isToday: Bool, isSelected: Bool, isCurrentMonth: Bool)] = [
        ("SUN", "30", false, false, false),
        ("MON", "1", false, false, true),
        ("TUE", "2", true, false, true),
        ("WED", "3", false, true, true),
        ("THU", "4", false, false, true),
        ("FRI", "5", false, false, true),
        ("SAT", "6", false, false, true)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("December 2026")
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
                ForEach(sampleDays, id: \.number) { day in
                    VStack(spacing: 4) {
                        Text(day.weekday)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(day.isToday ? theme.resolvedTodayHighlightColor : .secondary)

                        Text(day.number)
                            .font(.caption.weight(day.isToday || day.isSelected ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(previewDayTextColor(day: day))
                            .frame(width: 28, height: 28)
                            .background(previewDayBackground(day: day))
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

    private func previewDayTextColor(
        day: (weekday: String, number: String, isToday: Bool, isSelected: Bool, isCurrentMonth: Bool)
    ) -> Color {
        if day.isSelected {
            return day.isToday ? theme.resolvedTodaySelectedTextColor : theme.resolvedSelectedDayTextColor
        }
        if day.isToday {
            return theme.resolvedTodayHighlightColor
        }
        return theme.resolvedDateTextColor(isCurrentMonth: day.isCurrentMonth)
    }

    @ViewBuilder
    private func previewDayBackground(
        day: (weekday: String, number: String, isToday: Bool, isSelected: Bool, isCurrentMonth: Bool)
    ) -> some View {
        if day.isSelected {
            Circle()
                .fill(day.isToday ? theme.resolvedTodayHighlightColor : theme.resolvedSelectedDayCircleColor)
        } else if day.isToday {
            Circle()
                .fill(theme.resolvedTodayHighlightColor.opacity(0.16))
        } else {
            Color.clear
        }
    }
}

#Preview {
    NavigationStack {
        ThemeSettingsView(settings: AppSettings(inMemory: true))
    }
}
