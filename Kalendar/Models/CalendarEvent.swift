//
//  CalendarEvent.swift
//  Kalendar
//

import EventKit
import SwiftUI

enum CalendarDisplayMode: String, CaseIterable, Identifiable, Hashable {
    case month = "Month"
    case week = "Week"
    case day = "Day"

    var id: String { rawValue }
}

struct CalendarEvent: Identifiable, Hashable {
    let id: String
    let eventIdentifier: String?
    var title: String
    var startDate: Date
    var endDate: Date
    var isAllDay: Bool
    var location: String?
    var notes: String?
    var calendarTitle: String
    var calendarColor: Color

    init(
        id: String = UUID().uuidString,
        eventIdentifier: String? = nil,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        location: String? = nil,
        notes: String? = nil,
        calendarTitle: String = "Calendar",
        calendarColor: Color = .blue
    ) {
        self.id = id
        self.eventIdentifier = eventIdentifier
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.location = location
        self.notes = notes
        self.calendarTitle = calendarTitle
        self.calendarColor = calendarColor
    }

    init(ekEvent: EKEvent) {
        let baseIdentifier = ekEvent.eventIdentifier ?? UUID().uuidString
        let occurrenceTimestamp = ekEvent.startDate?.timeIntervalSince1970 ?? 0
        self.id = "\(baseIdentifier)_\(occurrenceTimestamp)"
        self.eventIdentifier = ekEvent.eventIdentifier
        self.title = ekEvent.title?.isEmpty == false ? ekEvent.title : "Untitled Event"
        self.startDate = ekEvent.startDate ?? .now
        self.endDate = ekEvent.endDate ?? ekEvent.startDate ?? .now
        self.isAllDay = ekEvent.isAllDay
        self.location = ekEvent.location
        self.notes = ekEvent.notes
        self.calendarTitle = ekEvent.calendar?.title ?? "Calendar"

        if let cgColor = ekEvent.calendar?.cgColor {
            self.calendarColor = Color(cgColor: cgColor)
        } else {
            self.calendarColor = .blue
        }
    }
}

extension CalendarEvent {
    static func mockEvents(
        relativeTo referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> [CalendarEvent] {
        let today = calendar.startOfDay(for: referenceDate)

        func makeDate(dayOffset: Int, hour: Int, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        return [
            CalendarEvent(
                title: "Design Review",
                startDate: makeDate(dayOffset: 0, hour: 9, minute: 30),
                endDate: makeDate(dayOffset: 0, hour: 10, minute: 30),
                location: "Studio B",
                notes: "Walk through updated timeline spacing.",
                calendarTitle: "Work",
                calendarColor: .blue
            ),
            CalendarEvent(
                title: "API Sync",
                startDate: makeDate(dayOffset: 0, hour: 10, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 11, minute: 0),
                location: "Zoom",
                calendarTitle: "Engineering",
                calendarColor: .purple
            ),
            CalendarEvent(
                title: "Lunch with Alex",
                startDate: makeDate(dayOffset: 0, hour: 12, minute: 30),
                endDate: makeDate(dayOffset: 0, hour: 13, minute: 30),
                location: "Blue Bottle Coffee",
                calendarTitle: "Social",
                calendarColor: .orange
            ),
            CalendarEvent(
                title: "Company Offsite",
                startDate: makeDate(dayOffset: 0, hour: 0, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 23, minute: 59),
                isAllDay: true,
                calendarTitle: "Work",
                calendarColor: .teal
            ),
            CalendarEvent(
                title: "Evening Run",
                startDate: makeDate(dayOffset: 0, hour: 18, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 19, minute: 0),
                location: "Riverside Park",
                calendarTitle: "Health",
                calendarColor: .green
            )
        ]
    }
}
