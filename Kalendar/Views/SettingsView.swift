//
//  SettingsView.swift
//  Kalendar
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var settings: AppSettings
    let calendarService: any CalendarServicing
    var onResetSampleData: (() -> Void)? = nil

    @State private var isShowingResetConfirmation = false

    private var calendarVisibilitySummary: String {
        _ = calendarService.storeChangeToken
        return calendarService.calendarVisibilitySummary
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    NavigationLink {
                        ThemeSettingsView(settings: settings)
                    } label: {
                        HStack {
                            Text("Calendar Theme")
                            Spacer()
                            themeSummaryBadge
                        }
                    }
                }

                Section {
                    NavigationLink {
                        CalendarFilterView(
                            calendarService: calendarService,
                            theme: settings.theme
                        )
                    } label: {
                        HStack {
                            Text("Calendars")
                            Spacer()
                            Text(calendarVisibilitySummary)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(!calendarService.hasReadAccess)
                    .accessibilityHint(
                        calendarService.hasReadAccess
                            ? ""
                            : "Allow Calendar access in iOS Settings to manage visible calendars."
                    )

                    Picker("Default Launch View", selection: $settings.defaultLaunchView) {
                        ForEach(CalendarDisplayMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }

                    Picker("Start of Week", selection: $settings.weekStart) {
                        ForEach(WeekStartOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }

                    Picker("Time Format", selection: $settings.timeFormat) {
                        ForEach(TimeFormatOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }

                    Toggle("Show Today Button", isOn: $settings.showTodayButton)
                } header: {
                    Text("Calendar Display")
                } footer: {
                    Text("Default Launch View applies the next time you open Kalendar.")
                }

                Section("New Event Defaults") {
                    Picker("Default Reminder", selection: $settings.defaultReminder) {
                        ForEach(EventReminderOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }

                    Picker("Default Duration", selection: $settings.defaultEventDuration) {
                        ForEach(DefaultEventDuration.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }

                #if DEBUG
                Section {
                    Toggle("Use Sample Data", isOn: $settings.useSampleData)

                    if settings.useSampleData {
                        Button("Reset Sample Data") {
                            onResetSampleData?()
                        }
                    }
                } header: {
                    Text("Developer")
                } footer: {
                    Text("Uses an in-memory sandbox with sample calendars and events. Changes never touch your real Apple Calendar.")
                }
                #endif

                Section {
                    Button("Reset to Defaults", role: .destructive) {
                        isShowingResetConfirmation = true
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                "Reset all settings to defaults?",
                isPresented: $isShowingResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset to Defaults", role: .destructive) {
                    settings.resetToDefaults()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .preferredColorScheme(settings.appearance.colorScheme)
    }

    private var themeSummaryBadge: some View {
        HStack(spacing: 6) {
            if let dateTextColor = settings.dateTextColor {
                colorSwatchDot(dateTextColor.color)
            }
            if let holidayDateTextColor = settings.holidayDateTextColor {
                colorSwatchDot(holidayDateTextColor.color)
            }
            if let todayHighlightColor = settings.todayHighlightColor {
                colorSwatchDot(todayHighlightColor.color)
            }
            if settings.dateTextColor == nil
                && settings.holidayDateTextColor == nil
                && settings.todayHighlightColor == nil {
                Text("Default")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func colorSwatchDot(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: 14, height: 14)
            .overlay(
                Circle()
                    .strokeBorder(Color(.separator), lineWidth: 0.5)
            )
    }
}

#Preview {
    SettingsView(
        settings: AppSettings(inMemory: true),
        calendarService: MockCalendarService()
    )
}
