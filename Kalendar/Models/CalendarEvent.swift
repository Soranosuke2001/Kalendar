//
//  CalendarEvent.swift
//  Kalendar
//

import EventKit
import SwiftUI

enum CalendarZoomDirection: Equatable, Hashable {
    case zoomIn
    case zoomOut
}

enum CalendarDisplayMode: String, CaseIterable, Identifiable, Hashable {
    case year = "Year"
    case month = "Month"
    case week = "Week"
    case day = "Day"

    var id: String { rawValue }

    var zoomLevel: Int {
        switch self {
        case .year: return 0
        case .month: return 1
        case .week: return 2
        case .day: return 3
        }
    }

    static func transitionDirection(
        from previous: CalendarDisplayMode,
        to next: CalendarDisplayMode
    ) -> CalendarZoomDirection {
        next.zoomLevel >= previous.zoomLevel ? .zoomIn : .zoomOut
    }

    /// Focal point for zoom transitions: anchors to the active month's cell in the 3x4 Year grid
    /// when transitioning to or from `.year`, and upper-center for Month/Week/Day transitions.
    static func zoomAnchor(
        from previous: CalendarDisplayMode,
        to next: CalendarDisplayMode,
        monthNumber: Int
    ) -> UnitPoint {
        if previous == .year || next == .year {
            let clamped = min(max(monthNumber, 1), 12) - 1
            let column = clamped % 3
            let row = clamped / 3
            let x = (Double(column) + 0.5) / 3.0
            let y = 0.14 + ((Double(row) + 0.5) / 4.0) * 0.80
            return UnitPoint(x: x, y: y)
        }
        return UnitPoint(x: 0.5, y: 0.25)
    }
}

enum EventReminderOption: String, CaseIterable, Identifiable, Hashable {
    case none = "None"
    case atTime = "At time of event"
    case tenMinutesBefore = "10 minutes before"
    case thirtyMinutesBefore = "30 minutes before"
    case oneHourBefore = "1 hour before"
    case oneDayBefore = "1 day before"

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
    var calendarIdentifier: String?
    var calendarTitle: String
    var calendarColor: Color
    var reminder: EventReminder
    var hasAlarm: Bool
    var recurrence: EventRecurrence
    var isHoliday: Bool

    var isRecurring: Bool {
        recurrence.isRecurring
    }

    init(
        id: String = UUID().uuidString,
        eventIdentifier: String? = nil,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false,
        location: String? = nil,
        notes: String? = nil,
        calendarIdentifier: String? = nil,
        calendarTitle: String = "Calendar",
        calendarColor: Color = .blue,
        reminder: EventReminder = .none,
        hasAlarm: Bool? = nil,
        recurrence: EventRecurrence = .never,
        isHoliday: Bool = false
    ) {
        self.id = id
        self.eventIdentifier = eventIdentifier
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.location = location
        self.notes = notes
        self.calendarIdentifier = calendarIdentifier
        self.calendarTitle = calendarTitle
        self.calendarColor = calendarColor
        self.reminder = reminder
        self.hasAlarm = hasAlarm ?? (reminder != .none)
        self.recurrence = recurrence
        self.isHoliday = isHoliday
    }

    init(ekEvent: EKEvent) {
        let baseIdentifier = ekEvent.eventIdentifier ?? UUID().uuidString
        let occurrenceTimestamp = ekEvent.startDate?.timeIntervalSince1970 ?? 0
        self.id = "\(baseIdentifier)_\(occurrenceTimestamp)"
        self.eventIdentifier = ekEvent.eventIdentifier
        if let title = ekEvent.title, !title.isEmpty {
            self.title = title
        } else {
            self.title = "Untitled Event"
        }
        self.startDate = ekEvent.startDate ?? .now
        self.endDate = ekEvent.endDate ?? ekEvent.startDate ?? .now
        self.isAllDay = ekEvent.isAllDay
        self.location = ekEvent.location
        self.notes = ekEvent.notes
        self.calendarIdentifier = ekEvent.calendar?.calendarIdentifier
        self.calendarTitle = ekEvent.calendar?.title ?? "Calendar"

        if let cgColor = ekEvent.calendar?.cgColor {
            self.calendarColor = Color(cgColor: cgColor)
        } else {
            self.calendarColor = .blue
        }

        self.reminder = EventReminder.from(alarms: ekEvent.alarms, eventStartDate: ekEvent.startDate)
        self.hasAlarm = !(ekEvent.alarms?.isEmpty ?? true)
        self.recurrence = EventRecurrence.from(
            rules: ekEvent.recurrenceRules,
            hasRecurrenceRules: ekEvent.hasRecurrenceRules
        )
        self.isHoliday = ekEvent.calendar.map { CalendarItem.detectHolidayCalendar(ekCalendar: $0) } ?? false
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
                calendarColor: .blue,
                reminder: .tenMinutesBefore,
                recurrence: .custom(
                    CustomRecurrenceRule(
                        frequency: .weekly,
                        interval: 1,
                        weekdays: [.monday, .wednesday, .friday]
                    )
                )
            ),
            CalendarEvent(
                title: "API Sync",
                startDate: makeDate(dayOffset: 0, hour: 10, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 11, minute: 0),
                location: "Zoom",
                calendarTitle: "Engineering",
                calendarColor: .purple,
                reminder: .custom(value: 15, unit: .minutes)
            ),
            CalendarEvent(
                title: "Lunch with Alex",
                startDate: makeDate(dayOffset: 0, hour: 12, minute: 30),
                endDate: makeDate(dayOffset: 0, hour: 13, minute: 30),
                location: "Blue Bottle Coffee",
                calendarTitle: "Social",
                calendarColor: .orange,
                reminder: .thirtyMinutesBefore
            ),
            CalendarEvent(
                title: "Company Offsite",
                startDate: makeDate(dayOffset: 0, hour: 0, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 23, minute: 59),
                isAllDay: true,
                calendarTitle: "Work",
                calendarColor: .teal,
                reminder: .oneDayBefore
            ),
            CalendarEvent(
                title: "Evening Run",
                startDate: makeDate(dayOffset: 0, hour: 18, minute: 0),
                endDate: makeDate(dayOffset: 0, hour: 19, minute: 0),
                location: "Riverside Park",
                calendarTitle: "Health",
                calendarColor: .green,
                recurrence: .daily
            )
        ]
    }
}
