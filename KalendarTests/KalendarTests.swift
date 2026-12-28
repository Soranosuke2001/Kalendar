//
//  KalendarTests.swift
//  KalendarTests
//

import EventKit
import Foundation
import Testing
@testable import Kalendar

@MainActor
struct KalendarTests {
    private func makeFixedCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 1
        return calendar
    }

    private func makeDate(
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 0,
        minute: Int = 0,
        calendar: Calendar
    ) -> Date {
        let components = DateComponents(
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
        return calendar.date(from: components)!
    }

    @Test func sampleCalendarsExcludeReadOnlyHolidaysFromWritableCalendars() {
        let calendar = makeFixedCalendar()
        let refDate = makeDate(year: 2026, month: 6, day: 15, hour: 9, calendar: calendar)
        let mock = MockCalendarService(referenceDate: refDate, calendar: calendar)

        #expect(mock.allCalendars.contains { $0.id == SampleCalendarData.holidaysCalendar.id })
        #expect(!mock.writableCalendars.contains { $0.id == SampleCalendarData.holidaysCalendar.id })
        #expect(mock.calendarGroups.count == 2)
    }

    @Test func mockServiceFilteringHidesEventsFromDisabledCalendar() {
        let calendar = makeFixedCalendar()
        let refDate = makeDate(year: 2026, month: 6, day: 15, hour: 9, calendar: calendar)
        let mock = MockCalendarService(referenceDate: refDate, calendar: calendar)

        let rangeStart = makeDate(year: 2026, month: 5, day: 1, calendar: calendar)
        let rangeEnd = makeDate(year: 2026, month: 8, day: 1, calendar: calendar)

        let before = mock.fetchEvents(from: rangeStart, to: rangeEnd)
        #expect(before.contains { $0.calendarIdentifier == SampleCalendarData.holidaysCalendar.id })

        mock.setCalendar(SampleCalendarData.holidaysCalendar.id, enabled: false)
        let after = mock.fetchEvents(from: rangeStart, to: rangeEnd)
        #expect(!after.contains { $0.calendarIdentifier == SampleCalendarData.holidaysCalendar.id })
    }

    @Test func mockServiceRecurringUpdateFutureEventsUpdatesFollowingOccurrences() throws {
        let calendar = makeFixedCalendar()
        let refDate = makeDate(year: 2026, month: 6, day: 15, hour: 9, calendar: calendar)
        let mock = MockCalendarService(referenceDate: refDate, calendar: calendar)

        let rangeStart = makeDate(year: 2026, month: 5, day: 1, calendar: calendar)
        let rangeEnd = makeDate(year: 2026, month: 8, day: 1, calendar: calendar)

        let standups = mock.fetchEvents(from: rangeStart, to: rangeEnd)
            .filter { $0.eventIdentifier == "sample-recurring-standup" }
            .sorted { $0.startDate < $1.startDate }

        #expect(standups.count >= 4)
        let pivot = standups[2]

        try mock.updateEvent(
            originalEvent: pivot,
            title: "Renamed Standup",
            startDate: pivot.startDate,
            endDate: pivot.endDate,
            isAllDay: false,
            location: pivot.location,
            notes: pivot.notes,
            calendarIdentifier: pivot.calendarIdentifier,
            reminder: pivot.reminder,
            span: .futureEvents
        )

        let updatedStandups = mock.fetchEvents(from: rangeStart, to: rangeEnd)
            .filter { $0.eventIdentifier == "sample-recurring-standup" }
            .sorted { $0.startDate < $1.startDate }

        #expect(updatedStandups[0].title == "Weekly Standup")
        #expect(updatedStandups[1].title == "Weekly Standup")
        #expect(updatedStandups[2].title == "Renamed Standup")
        #expect(updatedStandups[3].title == "Renamed Standup")
    }

    @Test func mockServiceCreateAndResetRestoresBaselineSampleData() throws {
        let calendar = makeFixedCalendar()
        let refDate = makeDate(year: 2026, month: 6, day: 15, hour: 9, calendar: calendar)
        let mock = MockCalendarService(referenceDate: refDate, calendar: calendar)

        let start = makeDate(year: 2026, month: 6, day: 15, hour: 16, calendar: calendar)
        let end = makeDate(year: 2026, month: 6, day: 15, hour: 17, calendar: calendar)

        try mock.saveEvent(
            title: "Temporary Sandbox Event",
            startDate: start,
            endDate: end,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: SampleCalendarData.workCalendar.id,
            reminder: .tenMinutesBefore
        )

        let searchRangeStart = makeDate(year: 2026, month: 6, day: 1, calendar: calendar)
        let searchRangeEnd = makeDate(year: 2026, month: 7, day: 1, calendar: calendar)
        #expect(mock.searchEvents(matching: "Temporary Sandbox Event", from: searchRangeStart, to: searchRangeEnd).count == 1)

        mock.resetToSampleData()
        #expect(mock.searchEvents(matching: "Temporary Sandbox Event", from: searchRangeStart, to: searchRangeEnd).isEmpty)
    }

    @Test func viewModelTimelineLayoutPlacesThreeOverlappingEventsIntoThreeColumns() {
        let calendar = makeFixedCalendar()
        let refDate = makeDate(year: 2026, month: 6, day: 15, hour: 9, calendar: calendar)
        let mock = MockCalendarService(referenceDate: refDate, calendar: calendar)
        let settings = AppSettings(inMemory: true)

        let viewModel = CalendarViewModel(
            referenceDate: refDate,
            calendar: calendar,
            calendarService: mock,
            mockCalendarService: mock,
            settings: settings
        )

        let layouts = viewModel.timelineLayout(for: refDate)
        let morningCluster = layouts.filter {
            ["Design Review", "API Sync", "Quick Check-In"].contains($0.event.title)
        }

        #expect(morningCluster.count == 3)
        #expect(morningCluster.allSatisfy { $0.columnCount == 3 })
        #expect(Set(morningCluster.map(\.columnIndex)) == [0, 1, 2])
    }
}
