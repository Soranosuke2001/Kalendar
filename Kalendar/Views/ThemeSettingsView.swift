//
//  ThemeSettingsView.swift
//  Kalendar
//

import Foundation
import PhotosUI
import SwiftUI

struct ThemeSettingsView: View {
    @Bindable var settings: AppSettings

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoErrorMessage: String?

    var body: some View {
        Form {
            Section("Preview") {
                ThemePreviewCard(theme: settings.theme)
                    .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            }

            Section {
                Picker("Background", selection: $settings.backgroundStyle) {
                    ForEach(CalendarBackgroundStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                switch settings.backgroundStyle {
                case .system:
                    Text("Matches your system Light or Dark appearance.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                case .color:
                    PresetSwatchStrip(
                        presets: ThemeColor.backgroundPresets,
                        selectedColor: settings.backgroundColor,
                        showsAutomaticOption: false
                    ) { selected in
                        if let selected {
                            settings.backgroundColor = selected
                        }
                    }

                    ColorPicker(
                        "Custom Color",
                        selection: backgroundColorBinding,
                        supportsOpacity: false
                    )

                case .image:
                    PhotosPicker(
                        selection: $selectedPhotoItem,
                        matching: .images
                    ) {
                        HStack {
                            Label(
                                settings.backgroundImageData == nil ? "Choose Photo" : "Change Photo",
                                systemImage: "photo.on.rectangle"
                            )
                            Spacer()
                            if isLoadingPhoto {
                                ProgressView()
                            }
                        }
                    }

                    if settings.backgroundImageData != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Dim Overlay")
                                Spacer()
                                Text("\(Int((settings.backgroundDimOpacity * 100).rounded()))%")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            Slider(
                                value: $settings.backgroundDimOpacity,
                                in: CalendarTheme.dimOpacityRange,
                                step: 0.05
                            )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Blur")
                                Spacer()
                                Text("\(Int(settings.backgroundBlurRadius.rounded())) pt")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            Slider(
                                value: $settings.backgroundBlurRadius,
                                in: CalendarTheme.blurRadiusRange,
                                step: 1
                            )
                        }

                        Button("Remove Photo", role: .destructive) {
                            settings.removeBackgroundImage()
                            selectedPhotoItem = nil
                            photoErrorMessage = nil
                        }
                    } else {
                        Text("Pick a photo from your library to use behind your Month, Week, and Day views.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    if let photoErrorMessage {
                        Text(photoErrorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            } header: {
                Text("Background")
            } footer: {
                if settings.backgroundStyle == .image && settings.backgroundImageData != nil {
                    Text("Adjust Dim Overlay and Blur to keep dates and events easy to read over bright or detailed photos.")
                }
            }

            Section("Date Text Color") {
                PresetSwatchStrip(
                    presets: ThemeColor.dateTextPresets,
                    selectedColor: settings.dateTextColor,
                    showsAutomaticOption: true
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
                    showsAutomaticOption: true,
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
                    selectedColor: settings.todayHighlightColor,
                    showsAutomaticOption: true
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
                    selectedPhotoItem = nil
                    photoErrorMessage = nil
                }
            }
        }
        .navigationTitle("Calendar Theme")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: selectedPhotoItem) {
            guard let item = selectedPhotoItem else { return }
            await loadSelectedPhoto(item)
        }
    }

    private var backgroundColorBinding: Binding<Color> {
        Binding(
            get: { settings.backgroundColor.color },
            set: { settings.backgroundColor = ThemeColor(color: $0) }
        )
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

    private func loadSelectedPhoto(_ item: PhotosPickerItem) async {
        isLoadingPhoto = true
        photoErrorMessage = nil
        defer { isLoadingPhoto = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                guard !Task.isCancelled else { return }
                photoErrorMessage = ThemeImageStorageError.invalidImageData.localizedDescription
                return
            }
            guard !Task.isCancelled else { return }
            try await settings.setBackgroundImageDataAsync(data)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            photoErrorMessage = error.localizedDescription
        }
    }
}

private struct PresetSwatchStrip: View {
    let presets: [ThemeColorPreset]
    let selectedColor: ThemeColor?
    let showsAutomaticOption: Bool
    var automaticLabel: String = "Auto"
    var automaticSwatchColor: Color? = nil
    let onSelect: (ThemeColor?) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                if showsAutomaticOption {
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
                    .accessibilityLabel("\(automaticLabel) color")
                }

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
    private struct PreviewDay: Identifiable {
        let weekday: String
        let number: String
        let isToday: Bool
        let isSelected: Bool
        let isCurrentMonth: Bool
        let isHoliday: Bool

        var id: String { number }
    }

    let theme: CalendarTheme

    private let sampleDays: [PreviewDay] = [
        PreviewDay(weekday: "SUN", number: "30", isToday: false, isSelected: false, isCurrentMonth: false, isHoliday: false),
        PreviewDay(weekday: "MON", number: "1", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekday: "TUE", number: "2", isToday: true, isSelected: false, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekday: "WED", number: "3", isToday: false, isSelected: true, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekday: "THU", number: "4", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: false),
        PreviewDay(weekday: "FRI", number: "5", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: true),
        PreviewDay(weekday: "SAT", number: "6", isToday: false, isSelected: false, isCurrentMonth: true, isHoliday: false)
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
                ForEach(sampleDays) { day in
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
            .background(
                theme.hasCustomBackground
                    ? AnyShapeStyle(.ultraThinMaterial)
                    : AnyShapeStyle(Color(.secondarySystemBackground)),
                in: RoundedRectangle(cornerRadius: 10)
            )
        }
        .padding(14)
        .background {
            CalendarBackgroundView(theme: theme)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color(.separator).opacity(0.4), lineWidth: 0.5)
        )
    }

    private func previewDayTextColor(day: PreviewDay) -> Color {
        if day.isSelected {
            return day.isToday ? theme.resolvedTodaySelectedTextColor : theme.resolvedSelectedDayTextColor
        }
        if day.isToday {
            return theme.resolvedTodayHighlightColor
        }
        return theme.resolvedDateTextColor(isCurrentMonth: day.isCurrentMonth, isHoliday: day.isHoliday)
    }

    @ViewBuilder
    private func previewDayBackground(day: PreviewDay) -> some View {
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
