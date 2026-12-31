//
//  ReminderPickerView.swift
//  Kalendar
//

import SwiftUI

struct ReminderPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Binding var reminder: EventReminder

    @State private var customValue: Int
    @State private var customUnit: ReminderUnit

    init(reminder: Binding<EventReminder>) {
        _reminder = reminder
        if case .custom(let value, let unit) = reminder.wrappedValue {
            _customValue = State(initialValue: max(1, value))
            _customUnit = State(initialValue: unit)
        } else {
            _customValue = State(initialValue: 15)
            _customUnit = State(initialValue: .minutes)
        }
    }

    var body: some View {
        Form {
            Section {
                ForEach(EventReminder.presets, id: \.self) { preset in
                    Button {
                        reminder = preset
                        dismiss()
                    } label: {
                        HStack {
                            Text(preset.localizedDisplayTitle(locale: locale))
                                .foregroundStyle(.primary)
                            Spacer()
                            if reminder == preset {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }
            }

            Section {
                Button {
                    reminder = .custom(value: customValue, unit: customUnit)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Custom")
                                .foregroundStyle(.primary)
                            if reminder.isCustom {
                                Text(reminder.localizedDisplayTitle(locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if reminder.isCustom {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                                .fontWeight(.semibold)
                        }
                    }
                }

                if reminder.isCustom {
                    Stepper(value: $customValue, in: 1...999) {
                        Text(customUnit.localizedBeforeText(for: customValue, locale: locale))
                    }

                    Picker("Unit", selection: $customUnit) {
                        ForEach(ReminderUnit.allCases) { unit in
                            Text(unit.localizedTitle).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            } header: {
                Text("Custom Reminder")
            } footer: {
                if reminder.isCustom {
                    Text("Alerts sync natively with Apple Calendar.")
                }
            }
        }
        .navigationTitle("Reminder")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: customValue) { _, newValue in
            if reminder.isCustom {
                reminder = .custom(value: newValue, unit: customUnit)
            }
        }
        .onChange(of: customUnit) { _, newUnit in
            if reminder.isCustom {
                reminder = .custom(value: customValue, unit: newUnit)
            }
        }
    }
}

private struct ReminderPickerPreviewWrapper: View {
    @State var reminder: EventReminder

    var body: some View {
        NavigationStack {
            ReminderPickerView(reminder: $reminder)
        }
    }
}

#Preview("Preset Reminder") {
    ReminderPickerPreviewWrapper(reminder: .tenMinutesBefore)
}

#Preview("Custom Reminder") {
    ReminderPickerPreviewWrapper(reminder: .custom(value: 15, unit: .minutes))
}
