//
//  CalendarEvent.swift
//  Kalendar
//

import SwiftUI

enum EventCategory: String, CaseIterable, Identifiable, Hashable {
    case work = "Work"
    case personal = "Personal"
    case health = "Health"
    case social = "Social"
    case travel = "Travel"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .work: .blue
        case .personal: .purple
        case .health: .green
        case .social: .orange
        case .travel: .teal
        }
    }
}

struct CalendarEvent: Identifiable, Hashable {
    let id: UUID
    var title: String
    var startDate: Date
    var endDate: Date
    var isAllDay: Bool
    var location: String?
    var notes: String?
    var category: EventCategory

    init(
        id: UUID = UUID(),
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        location: String? = nil,
        notes: String? = nil,
        category: EventCategory = .personal
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.location = location
        self.notes = notes
        self.category = category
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
                notes: "Walk through updated monthly grid spacing and typography.",
                category: .work
            ),
            CalendarEvent(
                title: "Lunch with Alex",
                startDate: makeDate(dayOffset: 0, hour: 12, minute: 30),
                endDate: makeDate(dayOffset: 0, hour: 13, minute: 30),
                location: "Blue Bottle Coffee",
                category: .social
            ),
            CalendarEvent(
                title: "Evening Run",
                startDate: makeDate(dayOffset: 0, hour: 18, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 19, minute: 0),
                location: "Riverside Park",
                category: .health
            ),
            CalendarEvent(
                title: "Sprint Planning",
                startDate: makeDate(dayOffset: 1, hour: 10, minute: 0),
                endDate: makeDate(dayOffset: 1, hour: 11, minute: 30),
                location: "Zoom",
                category: .work
            ),
            CalendarEvent(
                title: "Dentist Appointment",
                startDate: makeDate(dayOffset: 1, hour: 15, minute: 0),
                endDate: makeDate(dayOffset: 1, hour: 16, minute: 0),
                location: "Midtown Dental",
                category: .health
            ),
            CalendarEvent(
                title: "Project Milestone Freeze",
                startDate: makeDate(dayOffset: 3, hour: 0, minute: 0),
                endDate: makeDate(dayOffset: 3, hour: 23, minute: 59),
                isAllDay: true,
                notes: "Final check before release candidate.",
                category: .work
            ),
            CalendarEvent(
                title: "Dinner at Mom's",
                startDate: makeDate(dayOffset: -1, hour: 19, minute: 0),
                endDate: makeDate(dayOffset: -1, hour: 21, minute: 0),
                category: .personal
            ),
            CalendarEvent(
                title: "Weekend Cabin Trip",
                startDate: makeDate(dayOffset: 5, hour: 0, minute: 0),
                endDate: makeDate(dayOffset: 5, hour: 23, minute: 59),
                isAllDay: true,
                location: "Lake Tahoe",
                category: .travel
            ),
            CalendarEvent(
                title: "Yoga Class",
                startDate: makeDate(dayOffset: -3, hour: 7, minute: 30),
                endDate: makeDate(dayOffset: -3, hour: 8, minute: 30),
                location: "CoreFlow Studio",
                category: .health
            ),
            CalendarEvent(
                title: "Book Club",
                startDate: makeDate(dayOffset: 7, hour: 18, minute: 30),
                endDate: makeDate(dayOffset: 7, hour: 20, minute: 0),
                location: "Chapter One Cafe",
                category: .social
            )
        ]
    }
}
