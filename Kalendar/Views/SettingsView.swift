//
//  SettingsView.swift
//  Kalendar
//

import SwiftUI

struct SettingsView: View {
    private enum SupportSheet: Identifiable {
        case faq
        case contactSupport

        var id: Self { self }
    }

    @Environment(\.dismiss) private var dismiss
    @Bindable var settings: AppSettings
    let calendarService: any CalendarServicing
    var onResetSampleData: (() -> Void)? = nil

    @State private var isShowingResetConfirmation = false
    @State private var activeSupportSheet: SupportSheet?

    private var calendarVisibilitySummary: LocalizedStringKey {
        _ = calendarService.storeChangeToken
        return calendarService.localizedCalendarVisibilitySummary
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { option in
                            Text(option.localizedTitle).tag(option)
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
                    Picker("Language", selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(option.localizedTitle).tag(option)
                        }
                    }
                } header: {
                    Text("Language")
                } footer: {
                    Text("System follows your iPhone language setting and falls back to English for unsupported languages.")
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
                            Text(mode.localizedTitle).tag(mode)
                        }
                    }

                    Picker("Start of Week", selection: $settings.weekStart) {
                        ForEach(WeekStartOption.allCases) { option in
                            Text(option.localizedTitle).tag(option)
                        }
                    }

                    Picker("Time Format", selection: $settings.timeFormat) {
                        ForEach(TimeFormatOption.allCases) { option in
                            Text(option.localizedTitle).tag(option)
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
                            Text(option.localizedTitle).tag(option)
                        }
                    }

                    Picker("Default Duration", selection: $settings.defaultEventDuration) {
                        ForEach(DefaultEventDuration.allCases) { option in
                            Text(option.localizedTitle).tag(option)
                        }
                    }
                }

                Section("Customer Support") {
                    Button {
                        activeSupportSheet = .faq
                    } label: {
                        Label("FAQ", systemImage: "questionmark.circle")
                            .foregroundStyle(.primary)
                    }

                    Button {
                        activeSupportSheet = .contactSupport
                    } label: {
                        Label("Contact Support", systemImage: "envelope")
                            .foregroundStyle(.primary)
                    }
                }

                #if DEBUG
                Section {
                    Toggle(isOn: $settings.useSampleData) {
                        Text(verbatim: "Use Sample Data")
                    }

                    if settings.useSampleData {
                        Button {
                            onResetSampleData?()
                        } label: {
                            Text(verbatim: "Reset Sample Data")
                        }
                    }

                    Toggle(isOn: $settings.simulateLoggedIn) {
                        Text(verbatim: "Simulate Logged In")
                    }
                } header: {
                    Text(verbatim: "Developer")
                } footer: {
                    Text(verbatim: "Sample Data uses an in-memory sandbox that never touches your real Apple Calendar. Simulate Logged In unlocks the Contact Support form for local testing.")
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
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                }
            }
            .sheet(item: $activeSupportSheet) { sheet in
                switch sheet {
                case .faq:
                    SupportFAQView()
                        .preferredColorScheme(settings.appearance.colorScheme)
                        .environment(\.locale, settings.language.locale)
                case .contactSupport:
                    SupportFormView(
                        isLoggedIn: settings.isUserLoggedIn,
                        appearance: settings.appearance
                    )
                    .environment(\.locale, settings.language.locale)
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
        .environment(\.locale, settings.language.locale)
    }

    private var themeSummaryBadge: some View {
        HStack(spacing: 6) {
            if settings.theme.isDefault {
                Text("Default")
                    .foregroundStyle(.secondary)
            } else {
                if let dateTextColor = settings.dateTextColor {
                    colorSwatchDot(dateTextColor.color)
                }
                if let holidayDateTextColor = settings.holidayDateTextColor {
                    colorSwatchDot(holidayDateTextColor.color)
                }
                if let todayHighlightColor = settings.todayHighlightColor {
                    colorSwatchDot(todayHighlightColor.color)
                }
                Text("Custom")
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
