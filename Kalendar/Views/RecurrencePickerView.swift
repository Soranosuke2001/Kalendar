//
//  RecurrencePickerView.swift
//  Kalendar
//

import SwiftUI

struct RecurrencePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Binding var recurrence: EventRecurrence

    let eventStartDate: Date
    let calendar: Calendar

    var body: some View {
        Form {
            if recurrence.isUnsupportedExisting {
                Section {
                    HStack {
                        Text(recurrence.localizedDisplayTitle(calendar: calendar, locale: locale))
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "checkmark")
                            .foregroundStyle(Color.accentColor)
                            .fontWeight(.semibold)
                    }
                } footer: {
                    Text("This event uses an advanced Apple Calendar repeat rule. Keep this selected to preserve it, or choose another option below to replace it.")
                }
            }

            Section {
                ForEach(EventRecurrence.presets, id: \.self) { preset in
                    Button {
                        recurrence = preset
                        dismiss()
                    } label: {
                        HStack {
                            Text(preset.localizedDisplayTitle(calendar: calendar, locale: locale))
                                .foregroundStyle(.primary)
                            Spacer()
                            if recurrence == preset {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }
            }

            Section {
                NavigationLink {
                    CustomRecurrenceView(
                        recurrence: $recurrence,
                        eventStartDate: eventStartDate,
                        calendar: calendar
                    )
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Custom")
                                .foregroundStyle(.primary)
                            if recurrence.isCustom {
                                Text(recurrence.localizedDisplayTitle(calendar: calendar, locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if recurrence.isCustom {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
        }
        .navigationTitle("Repeat")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CustomRecurrenceView: View {
    private enum EndMode: String, CaseIterable, Identifiable {
        case never = "Never"
        case onDate = "On Date"
        case afterCount = "After Count"

        var id: String { rawValue }

        var localizedTitle: LocalizedStringKey {
            LocalizedStringKey(rawValue)
        }
    }

    @Environment(\.locale) private var locale
    @Binding var recurrence: EventRecurrence
    let eventStartDate: Date
    let calendar: Calendar

    @State private var frequency: RecurrenceFrequency
    @State private var interval: Int
    @State private var weekdays: Set<RecurrenceWeekday>
    @State private var endMode: EndMode
    @State private var endDate: Date
    @State private var occurrenceCount: Int

    init(
        recurrence: Binding<EventRecurrence>,
        eventStartDate: Date,
        calendar: Calendar = .current
    ) {
        _recurrence = recurrence
        self.eventStartDate = eventStartDate
        self.calendar = calendar

        let defaultWeekday = RecurrenceWeekday.from(date: eventStartDate, calendar: calendar)
        let defaultEndDate = calendar.date(byAdding: .month, value: 1, to: eventStartDate) ?? eventStartDate

        if case .custom(let rule) = recurrence.wrappedValue {
            _frequency = State(initialValue: rule.frequency)
            _interval = State(initialValue: max(1, rule.interval))
            _weekdays = State(initialValue: rule.weekdays.isEmpty ? [defaultWeekday] : rule.weekdays)

            switch rule.end {
            case .never:
                _endMode = State(initialValue: .never)
                _endDate = State(initialValue: defaultEndDate)
                _occurrenceCount = State(initialValue: 10)
            case .onDate(let date):
                _endMode = State(initialValue: .onDate)
                _endDate = State(initialValue: max(eventStartDate, date))
                _occurrenceCount = State(initialValue: 10)
            case .afterCount(let count):
                _endMode = State(initialValue: .afterCount)
                _endDate = State(initialValue: defaultEndDate)
                _occurrenceCount = State(initialValue: max(1, count))
            }
        } else {
            let initialFrequency: RecurrenceFrequency
            switch recurrence.wrappedValue {
            case .daily:
                initialFrequency = .daily
            case .weekly:
                initialFrequency = .weekly
            case .monthly:
                initialFrequency = .monthly
            case .yearly:
                initialFrequency = .yearly
            case .never, .custom, .unsupportedExisting:
                initialFrequency = .weekly
            }

            _frequency = State(initialValue: initialFrequency)
            _interval = State(initialValue: 1)
            _weekdays = State(initialValue: [defaultWeekday])
            _endMode = State(initialValue: .never)
            _endDate = State(initialValue: defaultEndDate)
            _occurrenceCount = State(initialValue: 10)
        }
    }

    private var currentRule: CustomRecurrenceRule {
        let resolvedEnd: RecurrenceEnd
        switch endMode {
        case .never:
            resolvedEnd = .never
        case .onDate:
            resolvedEnd = .onDate(endDate)
        case .afterCount:
            resolvedEnd = .afterCount(occurrenceCount)
        }

        return CustomRecurrenceRule(
            frequency: frequency,
            interval: interval,
            weekdays: frequency == .weekly ? weekdays : [],
            end: resolvedEnd
        )
    }

    private var localizedCalendar: Calendar {
        var copy = calendar
        copy.locale = locale
        return copy
    }

    var body: some View {
        Form {
            Section {
                Picker("Frequency", selection: $frequency) {
                    ForEach(RecurrenceFrequency.allCases) { option in
                        Text(option.localizedTitle).tag(option)
                    }
                }

                Stepper(value: $interval, in: 1...999) {
                    Text(frequency.localizedIntervalText(interval: interval, locale: locale))
                }
            } footer: {
                Text(currentRule.localizedSummary(calendar: calendar, locale: locale))
            }

            if frequency == .weekly {
                Section("Repeat On") {
                    ForEach(RecurrenceWeekday.orderedWeekdays(startingWith: calendar.firstWeekday)) { day in
                        Button {
                            toggleWeekday(day)
                        } label: {
                            HStack {
                                Text(day.fullName(calendar: localizedCalendar))
                                    .foregroundStyle(.primary)
                                Spacer()
                                if weekdays.contains(day) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                        .fontWeight(.semibold)
                                }
                            }
                        }
                    }
                }
            }

            Section("End Repeat") {
                Picker("Ends", selection: $endMode) {
                    ForEach(EndMode.allCases) { mode in
                        Text(mode.localizedTitle).tag(mode)
                    }
                }

                switch endMode {
                case .never:
                    EmptyView()
                case .onDate:
                    DatePicker(
                        "End Date",
                        selection: $endDate,
                        in: eventStartDate...,
                        displayedComponents: [.date]
                    )
                case .afterCount:
                    Stepper(value: $occurrenceCount, in: 1...999) {
                        if occurrenceCount == 1 {
                            Text("\(occurrenceCount) occurrence")
                        } else {
                            Text("\(occurrenceCount) occurrences")
                        }
                    }
                }
            }
        }
        .navigationTitle("Custom Repeat")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            syncRecurrence()
        }
        .onChange(of: frequency) { _, _ in
            syncRecurrence()
        }
        .onChange(of: interval) { _, _ in
            syncRecurrence()
        }
        .onChange(of: weekdays) { _, _ in
            syncRecurrence()
        }
        .onChange(of: endMode) { _, _ in
            syncRecurrence()
        }
        .onChange(of: endDate) { _, _ in
            syncRecurrence()
        }
        .onChange(of: occurrenceCount) { _, _ in
            syncRecurrence()
        }
    }

    private func toggleWeekday(_ day: RecurrenceWeekday) {
        if weekdays.contains(day) {
            if weekdays.count > 1 {
                weekdays.remove(day)
            }
        } else {
            weekdays.insert(day)
        }
    }

    private func syncRecurrence() {
        recurrence = .custom(currentRule)
    }
}

private struct RecurrencePickerPreviewWrapper: View {
    @State var recurrence: EventRecurrence

    var body: some View {
        NavigationStack {
            RecurrencePickerView(
                recurrence: $recurrence,
                eventStartDate: .now,
                calendar: .current
            )
        }
    }
}

#Preview("Repeat Picker") {
    RecurrencePickerPreviewWrapper(recurrence: .weekly)
}

#Preview("Unsupported Existing Repeat") {
    RecurrencePickerPreviewWrapper(recurrence: .unsupportedExisting)
}

#Preview("Custom Repeat") {
    NavigationStack {
        CustomRecurrenceView(
            recurrence: .constant(
                .custom(
                    CustomRecurrenceRule(
                        frequency: .weekly,
                        interval: 2,
                        weekdays: [.monday, .wednesday, .friday],
                        end: .afterCount(10)
                    )
                )
            ),
            eventStartDate: .now,
            calendar: .current
        )
    }
}
