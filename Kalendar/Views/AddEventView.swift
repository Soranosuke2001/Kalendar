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
    @State private var isShowingDeleteDialog = false

    private let editingEvent: CalendarEvent?
    private let isReadOnly: Bool
    private let writableCalendars: [CalendarItem]
    private let defaultDurationMinutes: Int
    private let calendar: Calendar
    private let timeFormat: TimeFormatOption
    private let onSave: (_ draft: EventDraft, _ span: EKSpan) -> Void
    private let onDelete: ((_ span: EKSpan) -> Void)?

    init(
        initialDate: Date,
        editingEvent: CalendarEvent? = nil,
        isReadOnly: Bool = false,
        writableCalendars: [CalendarItem],
        defaultCalendarIdentifier: String?,
        defaultReminder: EventReminderOption = .none,
        defaultDurationMinutes: Int = DefaultEventDuration.oneHour.minutes,
        calendar: Calendar = .current,
        timeFormat: TimeFormatOption = .system,
        onDelete: ((_ span: EKSpan) -> Void)? = nil,
        onSave: @escaping (_ draft: EventDraft, _ span: EKSpan) -> Void
    ) {
        self.editingEvent = editingEvent
        self.isReadOnly = isReadOnly
        self.writableCalendars = writableCalendars
        self.defaultDurationMinutes = max(1, defaultDurationMinutes)
        self.calendar = calendar
        self.timeFormat = timeFormat
        self.onSave = onSave
        self.onDelete = onDelete

        if let editingEvent {
            _title = State(initialValue: editingEvent.title)
            _location = State(initialValue: editingEvent.location ?? "")
            _notes = State(initialValue: editingEvent.notes ?? "")
            _isAllDay = State(initialValue: editingEvent.isAllDay)
            _startDate = State(initialValue: editingEvent.startDate)
            _endDate = State(initialValue: max(editingEvent.startDate, editingEvent.endDate))
            let writableMatch = editingEvent.calendarIdentifier.flatMap { id in
                writableCalendars.contains(where: { $0.id == id }) ? id : nil
            }
            _selectedCalendarIdentifier = State(
                initialValue: writableMatch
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

    private var didChangeRecurrence: Bool {
        guard let editingEvent else { return false }
        return recurrence != editingEvent.recurrence
    }

    private var hasNoWritableCalendarForNewEvent: Bool {
        !isEditing && writableCalendars.isEmpty
    }

    private var navigationTitleText: String {
        if isReadOnly {
            return "Event Details"
        }
        return isEditing ? "Edit Event" : "New Event"
    }

    var body: some View {
        NavigationStack {
            Form {
                if isReadOnly, let editingEvent {
                    Section {
                        Label(
                            "Read-only calendar (\(editingEvent.calendarTitle))",
                            systemImage: "lock.fill"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                } else if hasNoWritableCalendarForNewEvent {
                    Section {
                        Label(
                            "No writable calendars are available.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                }

                Section {
                    if isReadOnly {
                        Text(title)
                            .font(.body.weight(.semibold))
                            .textSelection(.enabled)
                        if !location.isEmpty {
                            Label(location, systemImage: "mappin.and.ellipse")
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    } else {
                        TextField("Title", text: $title)
                        TextField("Location", text: $location)
                    }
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
                .disabled(isReadOnly)

                Section {
                    if isReadOnly {
                        HStack {
                            Text("Repeat")
                            Spacer()
                            Text(recurrence.displayTitle(calendar: calendar))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }

                        HStack {
                            Text("Reminder")
                            Spacer()
                            Text(reminder.displayTitle)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                        }
                    } else {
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
                }

                if !isReadOnly || !notes.isEmpty {
                    Section("Notes") {
                        if isReadOnly {
                            Text(notes)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        } else {
                            TextField("Add notes...", text: $notes, axis: .vertical)
                                .lineLimit(3...6)
                        }
                    }
                }

                if isEditing && !isReadOnly && onDelete != nil {
                    Section {
                        Button("Delete Event", role: .destructive) {
                            isShowingDeleteDialog = true
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isReadOnly ? "Done" : "Cancel") {
                        dismiss()
                    }
                }

                if !isReadOnly {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(isEditing ? "Save" : "Add") {
                            handleSaveTapped()
                        }
                        .fontWeight(.semibold)
                        .disabled(
                            title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || hasNoWritableCalendarForNewEvent
                        )
                    }
                }
            }
            .confirmationDialog(
                "This is a recurring event.",
                isPresented: $isShowingRecurrenceDialog,
                titleVisibility: .visible
            ) {
                if !didChangeRecurrence {
                    Button("This Event Only") {
                        commitSave(span: .thisEvent)
                    }
                }

                Button("Future Events") {
                    commitSave(span: .futureEvents)
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                if didChangeRecurrence {
                    Text("Changing the repeat schedule applies to this and all future events.")
                } else {
                    Text("Do you want to save changes for this event only, or for this and future events?")
                }
            }
            .confirmationDialog(
                editingEvent?.isRecurring == true ? "Delete Recurring Event" : "Delete Event",
                isPresented: $isShowingDeleteDialog,
                titleVisibility: .visible
            ) {
                if editingEvent?.isRecurring == true {
                    Button("Delete This Event Only", role: .destructive) {
                        onDelete?(.thisEvent)
                        dismiss()
                    }
                    Button("Delete Future Events", role: .destructive) {
                        onDelete?(.futureEvents)
                        dismiss()
                    }
                } else {
                    Button("Delete Event", role: .destructive) {
                        onDelete?(.thisEvent)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if editingEvent?.isRecurring == true {
                    Text("Do you want to delete only this occurrence, or this and all future occurrences?")
                } else {
                    Text("Are you sure you want to delete this event?")
                }
            }
            .onChange(of: startDate) { oldStart, newStart in
                if endDate < newStart {
                    let previousDuration = endDate.timeIntervalSince(oldStart)
                    let preservedMinutes = previousDuration > 0
                        ? Int(round(previousDuration / 60))
                        : defaultDurationMinutes
                    endDate = calendar.date(
                        byAdding: .minute,
                        value: max(preservedMinutes, 1),
                        to: newStart
                    ) ?? newStart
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

        let resolvedStartDate = isAllDay ? calendar.startOfDay(for: startDate) : startDate
        let resolvedEndDate: Date
        if isAllDay {
            let normalizedEndDay = max(calendar.startOfDay(for: endDate), resolvedStartDate)
            resolvedEndDate = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: normalizedEndDay) ?? normalizedEndDay
        } else {
            resolvedEndDate = max(endDate, startDate)
        }

        let draft = EventDraft(
            title: trimmedTitle,
            startDate: resolvedStartDate,
            endDate: resolvedEndDate,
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
        writableCalendars: SampleCalendarData.calendars.filter(\.allowsContentModifications),
        defaultCalendarIdentifier: SampleCalendarData.workCalendar.id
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
