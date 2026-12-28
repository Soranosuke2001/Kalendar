//
//  AddEventView.swift
//  Kalendar
//

import EventKit
import SwiftUI

struct EventDraft {
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let location: String?
    let notes: String?
    let calendarIdentifier: String?
    let reminder: EventReminder
    let recurrence: EventRecurrence
}

struct AddEventView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var title: String
    @State private var location: String
    @State private var notes: String
    @State private var isAllDay: Bool
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var selectedCalendarIdentifier: String
    @State private var reminder: EventReminder
    @State private var recurrence: EventRecurrence
    @State private var isShowingRecurrenceDialog = false

    private let editingEvent: CalendarEvent?
    private let writableCalendars: [CalendarItem]
    private let calendar: Calendar
    private let timeFormat: TimeFormatOption
    private let onSave: (_ draft: EventDraft, _ span: EKSpan) -> Void

    init(
        initialDate: Date,
        editingEvent: CalendarEvent? = nil,
        writableCalendars: [CalendarItem],
        defaultCalendarIdentifier: String?,
        defaultReminder: EventReminderOption = .none,
        defaultDurationMinutes: Int = DefaultEventDuration.oneHour.minutes,
        calendar: Calendar = .current,
        timeFormat: TimeFormatOption = .system,
        onSave: @escaping (_ draft: EventDraft, _ span: EKSpan) -> Void
    ) {
        self.editingEvent = editingEvent
        self.writableCalendars = writableCalendars
        self.calendar = calendar
        self.timeFormat = timeFormat
        self.onSave = onSave

        if let editingEvent {
            _title = State(initialValue: editingEvent.title)
            _location = State(initialValue: editingEvent.location ?? "")
            _notes = State(initialValue: editingEvent.notes ?? "")
            _isAllDay = State(initialValue: editingEvent.isAllDay)
            _startDate = State(initialValue: editingEvent.startDate)
            _endDate = State(initialValue: max(editingEvent.startDate, editingEvent.endDate))
            _selectedCalendarIdentifier = State(
                initialValue: editingEvent.calendarIdentifier
                    ?? defaultCalendarIdentifier
                    ?? writableCalendars.first?.id
                    ?? ""
            )
            _reminder = State(initialValue: editingEvent.reminder)
            _recurrence = State(initialValue: editingEvent.recurrence)
        } else {
            let nowHour = calendar.component(.hour, from: .now)
            let defaultStart = calendar.date(
                bySettingHour: min(nowHour + 1, 22),
                minute: 0,
                second: 0,
                of: initialDate
            ) ?? initialDate
            let defaultEnd = calendar.date(byAdding: .minute, value: defaultDurationMinutes, to: defaultStart) ?? defaultStart

            _title = State(initialValue: "")
            _location = State(initialValue: "")
            _notes = State(initialValue: "")
            _isAllDay = State(initialValue: false)
            _startDate = State(initialValue: defaultStart)
            _endDate = State(initialValue: defaultEnd)
            _selectedCalendarIdentifier = State(
                initialValue: defaultCalendarIdentifier
                    ?? writableCalendars.first?.id
                    ?? ""
            )
            _reminder = State(initialValue: EventReminder(preset: defaultReminder))
            _recurrence = State(initialValue: .never)
        }
    }

    private var isEditing: Bool {
        editingEvent != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    TextField("Location", text: $location)
                }

                Section {
                    Toggle("All-day", isOn: $isAllDay)

                    DatePicker(
                        "Starts",
                        selection: $startDate,
                        displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                    )

                    DatePicker(
                        "Ends",
                        selection: $endDate,
                        in: startDate...,
                        displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                }
                .environment(\.locale, timeFormat.overrideLocale ?? locale)

                Section {
                    NavigationLink {
                        RecurrencePickerView(
                            recurrence: $recurrence,
                            eventStartDate: startDate,
                            calendar: calendar
                        )
                    } label: {
                        HStack {
                            Text("Repeat")
                            Spacer()
                            Text(recurrence.displayTitle(calendar: calendar))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    }

                    NavigationLink {
                        ReminderPickerView(reminder: $reminder)
                    } label: {
                        HStack {
                            Text("Reminder")
                            Spacer()
                            Text(reminder.displayTitle)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    }

                    if !writableCalendars.isEmpty {
                        Picker("Calendar", selection: $selectedCalendarIdentifier) {
                            ForEach(writableCalendars) { item in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(item.color)
                                        .frame(width: 10, height: 10)
                                    Text(item.title)
                                }
                                .tag(item.id)
                            }
                        }
                    }
                }

                Section("Notes") {
                    TextField("Add notes...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(isEditing ? "Edit Event" : "New Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(isEditing ? "Save" : "Add") {
                        handleSaveTapped()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .confirmationDialog(
                "This is a recurring event.",
                isPresented: $isShowingRecurrenceDialog,
                titleVisibility: .visible
            ) {
                Button("This Event Only") {
                    commitSave(span: .thisEvent)
                }

                Button("Future Events") {
                    commitSave(span: .futureEvents)
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Do you want to save changes for this event only, or for this and future events?")
            }
            .onChange(of: startDate) { _, newStart in
                if endDate < newStart {
                    endDate = calendar.date(byAdding: .hour, value: 1, to: newStart) ?? newStart
                }
                if case .custom(var rule) = recurrence,
                   case .onDate(let recurrenceEndDate) = rule.end,
                   recurrenceEndDate < newStart {
                    rule.end = .onDate(newStart)
                    recurrence = .custom(rule)
                }
            }
        }
    }

    private func handleSaveTapped() {
        if editingEvent?.isRecurring == true {
            isShowingRecurrenceDialog = true
        } else {
            commitSave(span: .thisEvent)
        }
    }

    private func commitSave(span: EKSpan) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        let draft = EventDraft(
            title: trimmedTitle,
            startDate: startDate,
            endDate: isAllDay ? startDate : endDate,
            isAllDay: isAllDay,
            location: trimmedLocation.isEmpty ? nil : trimmedLocation,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
            calendarIdentifier: selectedCalendarIdentifier.isEmpty ? nil : selectedCalendarIdentifier,
            reminder: reminder,
            recurrence: recurrence
        )

        onSave(draft, span)
        dismiss()
    }
}

#Preview("New Event") {
    AddEventView(
        initialDate: .now,
        writableCalendars: [],
        defaultCalendarIdentifier: nil
    ) { _, _ in }
}

#Preview("Edit Recurring Event") {
    AddEventView(
        initialDate: .now,
        editingEvent: CalendarEvent.mockEvents().first,
        writableCalendars: [],
        defaultCalendarIdentifier: nil
    ) { _, _ in }
}
