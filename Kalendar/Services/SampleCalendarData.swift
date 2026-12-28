//
//  SampleCalendarData.swift
//  Kalendar
//

import SwiftUI

enum SampleCalendarData {
    static let workCalendar = CalendarItem(
        id: "sample-cal-work",
        title: "Work",
        color: .blue,
        sourceIdentifier: "sample-src-icloud",
        sourceTitle: "iCloud",
        allowsContentModifications: true
    )

    static let personalCalendar = CalendarItem(
        id: "sample-cal-personal",
        title: "Personal",
        color: .green,
        sourceIdentifier: "sample-src-icloud",
        sourceTitle: "iCloud",
        allowsContentModifications: true
    )

    static let socialCalendar = CalendarItem(
        id: "sample-cal-social",
        title: "Social",
        color: .orange,
        sourceIdentifier: "sample-src-icloud",
        sourceTitle: "iCloud",
        allowsContentModifications: true
    )

    static let healthCalendar = CalendarItem(
        id: "sample-cal-health",
        title: "Health",
        color: .teal,
        sourceIdentifier: "sample-src-icloud",
        sourceTitle: "iCloud",
        allowsContentModifications: true
    )

    static let holidaysCalendar = CalendarItem(
        id: "sample-cal-holidays",
        title: "Holidays",
        color: .red,
        sourceIdentifier: "sample-src-subscribed",
        sourceTitle: "Subscribed",
        allowsContentModifications: false
    )

    static let calendars: [CalendarItem] = [
        workCalendar,
        personalCalendar,
        socialCalendar,
        healthCalendar,
        holidaysCalendar
    ]

    static func makeEvents(
        relativeTo referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> [CalendarEvent] {
        let today = calendar.startOfDay(for: referenceDate)

        func date(dayOffset: Int, hour: Int, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        func endOfDay(dayOffset: Int) -> Date {
            let day = calendar.date(byAdding: .day, value: dayOffset, to: today) ?? today
            return calendar.date(bySettingHour: 23, minute: 59, second: 59, of: day) ?? day
        }

        func makeEvent(
            id: String? = nil,
            eventIdentifier: String,
            title: String,
            startDate: Date,
            endDate: Date,
            isAllDay: Bool = false,
            location: String? = nil,
            notes: String? = nil,
            calendarItem: CalendarItem,
            reminder: EventReminder = .none,
            recurrence: EventRecurrence = .never
        ) -> CalendarEvent {
            CalendarEvent(
                id: id ?? "\(eventIdentifier)_\(startDate.timeIntervalSince1970)",
                eventIdentifier: eventIdentifier,
                title: title,
                startDate: startDate,
                endDate: endDate,
                isAllDay: isAllDay,
                location: location,
                notes: notes,
                calendarIdentifier: calendarItem.id,
                calendarTitle: calendarItem.title,
                calendarColor: calendarItem.color,
                reminder: reminder,
                recurrence: recurrence,
                isHoliday: calendarItem.isHolidayCalendar
            )
        }

        var items: [CalendarEvent] = [
            // Today: 3-column overlapping cluster + lunch + evening run
            makeEvent(
                eventIdentifier: "sample-design-review",
                title: "Design Review",
                startDate: date(dayOffset: 0, hour: 9, minute: 30),
                endDate: date(dayOffset: 0, hour: 10, minute: 30),
                location: "Studio B",
                notes: "Walk through updated timeline spacing and dark mode contrast.",
                calendarItem: workCalendar,
                reminder: .tenMinutesBefore
            ),
            makeEvent(
                eventIdentifier: "sample-api-sync",
                title: "API Sync",
                startDate: date(dayOffset: 0, hour: 10, minute: 0),
                endDate: date(dayOffset: 0, hour: 11, minute: 0),
                location: "Zoom",
                notes: "Finalize EventKit seam and recurrence rule payload.",
                calendarItem: workCalendar,
                reminder: .atTime
            ),
            makeEvent(
                eventIdentifier: "sample-quick-checkin",
                title: "Quick Check-In",
                startDate: date(dayOffset: 0, hour: 10, minute: 15),
                endDate: date(dayOffset: 0, hour: 10, minute: 45),
                location: "Slack Huddle",
                calendarItem: personalCalendar
            ),
            makeEvent(
                eventIdentifier: "sample-lunch-alex",
                title: "Lunch with Alex",
                startDate: date(dayOffset: 0, hour: 12, minute: 30),
                endDate: date(dayOffset: 0, hour: 13, minute: 30),
                location: "Blue Bottle Coffee",
                notes: "Catch up on weekend hiking plans.",
                calendarItem: socialCalendar,
                reminder: .thirtyMinutesBefore
            ),
            makeEvent(
                eventIdentifier: "sample-evening-run",
                title: "Evening Run",
                startDate: date(dayOffset: 0, hour: 18, minute: 0),
                endDate: date(dayOffset: 0, hour: 19, minute: 0),
                location: "Riverside Park",
                notes: "5K easy pace.",
                calendarItem: healthCalendar,
                reminder: .tenMinutesBefore
            ),

            // Multi-day all-day event spanning today through +2 days
            makeEvent(
                eventIdentifier: "sample-team-offsite",
                title: "Team Offsite",
                startDate: date(dayOffset: 0, hour: 0, minute: 0),
                endDate: endOfDay(dayOffset: 2),
                isAllDay: true,
                location: "Shibuya Conference Hall",
                notes: "Q1 roadmap planning and design workshops.",
                calendarItem: workCalendar,
                reminder: .oneDayBefore
            ),

            // Midnight-spanning timed event (today 23:00 -> tomorrow 01:00)
            makeEvent(
                eventIdentifier: "sample-midnight-deploy",
                title: "Late Night Release Window",
                startDate: date(dayOffset: 1, hour: 23, minute: 0),
                endDate: date(dayOffset: 2, hour: 1, minute: 0),
                location: "Remote",
                notes: "Monitor rollout metrics across midnight boundary.",
                calendarItem: workCalendar,
                reminder: .thirtyMinutesBefore
            ),

            // Nearby single events in current, previous, and next month
            makeEvent(
                eventIdentifier: "sample-dentist",
                title: "Dentist Appointment",
                startDate: date(dayOffset: 3, hour: 14, minute: 0),
                endDate: date(dayOffset: 3, hour: 15, minute: 0),
                location: "Central Dental Clinic",
                notes: "Bring insurance card.",
                calendarItem: healthCalendar,
                reminder: .oneHourBefore
            ),
            makeEvent(
                eventIdentifier: "sample-dinner-friends",
                title: "Ramen Dinner",
                startDate: date(dayOffset: 5, hour: 19, minute: 30),
                endDate: date(dayOffset: 5, hour: 21, minute: 0),
                location: "Shinjuku",
                notes: "Reservation under Sora.",
                calendarItem: socialCalendar,
                reminder: .thirtyMinutesBefore
            ),
            makeEvent(
                eventIdentifier: "sample-prev-month-retro",
                title: "Monthly Retro",
                startDate: date(dayOffset: -18, hour: 15, minute: 0),
                endDate: date(dayOffset: -18, hour: 16, minute: 0),
                location: "Room 4A",
                notes: "Review shipped features from last month.",
                calendarItem: workCalendar,
                reminder: .tenMinutesBefore
            ),
            makeEvent(
                eventIdentifier: "sample-next-month-trip",
                title: "Weekend Kyoto Trip",
                startDate: date(dayOffset: 26, hour: 0, minute: 0),
                endDate: endOfDay(dayOffset: 28),
                isAllDay: true,
                location: "Kyoto",
                notes: "Shinkansen tickets booked.",
                calendarItem: personalCalendar,
                reminder: .oneDayBefore
            ),

            // Read-only Holidays across previous, current, and next month
            makeEvent(
                eventIdentifier: "sample-holiday-prev",
                title: "Autumn Holiday",
                startDate: date(dayOffset: -22, hour: 0, minute: 0),
                endDate: endOfDay(dayOffset: -22),
                isAllDay: true,
                calendarItem: holidaysCalendar
            ),
            makeEvent(
                eventIdentifier: "sample-holiday-current",
                title: "Public Holiday",
                startDate: date(dayOffset: 4, hour: 0, minute: 0),
                endDate: endOfDay(dayOffset: 4),
                isAllDay: true,
                calendarItem: holidaysCalendar
            ),
            makeEvent(
                eventIdentifier: "sample-holiday-next",
                title: "National Holiday",
                startDate: date(dayOffset: 32, hour: 0, minute: 0),
                endDate: endOfDay(dayOffset: 32),
                isAllDay: true,
                calendarItem: holidaysCalendar
            )
        ]

        // Weekly recurring series: Team Standup (-4 weeks to +5 weeks)
        for weekOffset in -4...5 {
            let dayOffset = weekOffset * 7 + 1
            items.append(
                makeEvent(
                    eventIdentifier: "sample-recurring-standup",
                    title: "Weekly Standup",
                    startDate: date(dayOffset: dayOffset, hour: 10, minute: 0),
                    endDate: date(dayOffset: dayOffset, hour: 10, minute: 30),
                    location: "Meet",
                    notes: "Weekly progress sync and blockers.",
                    calendarItem: workCalendar,
                    reminder: .tenMinutesBefore,
                    recurrence: .weekly
                )
            )
        }

        // Bi-weekly recurring series: 1:1 Catch-Up
        for step in -2...2 {
            let dayOffset = step * 14 + 2
            items.append(
                makeEvent(
                    eventIdentifier: "sample-recurring-1on1",
                    title: "1:1 Catch-Up",
                    startDate: date(dayOffset: dayOffset, hour: 15, minute: 0),
                    endDate: date(dayOffset: dayOffset, hour: 15, minute: 45),
                    location: "Room 2C",
                    calendarItem: workCalendar,
                    reminder: .tenMinutesBefore,
                    recurrence: .custom(CustomRecurrenceRule(frequency: .weekly, interval: 2))
                )
            )
        }

        // Weekly recurring series: Gym Session
        for weekOffset in -3...4 {
            let dayOffset = weekOffset * 7 + 3
            items.append(
                makeEvent(
                    eventIdentifier: "sample-recurring-gym",
                    title: "Gym Session",
                    startDate: date(dayOffset: dayOffset, hour: 18, minute: 30),
                    endDate: date(dayOffset: dayOffset, hour: 19, minute: 45),
                    location: "Anytime Fitness",
                    calendarItem: healthCalendar,
                    reminder: .thirtyMinutesBefore,
                    recurrence: .weekly
                )
            )
        }

        return items
    }
}
