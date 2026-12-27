//
//  AddEventView.swift
//  Kalendar
//

import EventKit
import SwiftUI

struct AddEventView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var location = ""
    @State private var notes = ""
    @State private var isAllDay = false
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var selectedCalendarIdentifier: String

    private let writableCalendars: [EKCalendar]
    private let onSave: (
        _ title: String,
        _ startDate: Date,
        _ endDate: Date,
        _ isAllDay: Bool,
        _ location: String?,
        _ notes: String?,
        _ calendarIdentifier: String?
    ) -> Void

    init(
        initialDate: Date,
        writableCalendars: [EKCalendar],
        defaultCalendarIdentifier: String?,
        onSave: @escaping (
            _ title: String,
            _ startDate: Date,
            _ endDate: Date,
            _ isAllDay: Bool,
            _ location: String?,
            _ notes: String?,
            _ calendarIdentifier: String?
        ) -> Void
    ) {
        let calendar = Calendar.current
        let nowHour = calendar.component(.hour, from: .now)
        let defaultStart = calendar.date(
            bySettingHour: min(nowHour + 1, 22),
            minute: 0,
            second: 0,
            of: initialDate
        ) ?? initialDate
        let defaultEnd = calendar.date(byAdding: .hour, value: 1, to: defaultStart) ?? defaultStart

        _startDate = State(initialValue: defaultStart)
        _endDate = State(initialValue: defaultEnd)
        _selectedCalendarIdentifier = State(
            initialValue: defaultCalendarIdentifier ?? writableCalendars.first?.calendarIdentifier ?? ""
        )
        self.writableCalendars = writableCalendars
        self.onSave = onSave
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

                if !writableCalendars.isEmpty {
                    Section {
                        Picker("Calendar", selection: $selectedCalendarIdentifier) {
                            ForEach(writableCalendars, id: \.calendarIdentifier) { ekCalendar in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(Color(cgColor: ekCalendar.cgColor))
                                        .frame(width: 10, height: 10)
                                    Text(ekCalendar.title)
                                }
                                .tag(ekCalendar.calendarIdentifier)
                            }
                        }
                    }
                }

                Section("Notes") {
                    TextField("Add notes...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("New Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        saveEvent()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onChange(of: startDate) { _, newStart in
                if endDate < newStart {
                    endDate = Calendar.current.date(byAdding: .hour, value: 1, to: newStart) ?? newStart
                }
            }
        }
    }

    private func saveEvent() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        onSave(
            trimmedTitle,
            startDate,
            isAllDay ? startDate : endDate,
            isAllDay,
            trimmedLocation.isEmpty ? nil : trimmedLocation,
            trimmedNotes.isEmpty ? nil : trimmedNotes,
            selectedCalendarIdentifier.isEmpty ? nil : selectedCalendarIdentifier
        )
        dismiss()
    }
}

#Preview {
    AddEventView(
        initialDate: .now,
        writableCalendars: [],
        defaultCalendarIdentifier: nil
    ) { _, _, _, _, _, _, _ in }
}
