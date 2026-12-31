//
//  CalendarServiceAndModelTests.swift
//  KalendarTests
//

import EventKit
import Foundation
import Testing
@testable import Kalendar

@MainActor
struct CalendarServiceAndModelTests {
    @Test func searchWindowDateRangeSpansExpectedMonths() {
        let calendar = TestFixtures.calendar()
        let reference = TestFixtures.date(2026, 6, 15, hour: 12, calendar: calendar)
        let cases: [(EventSearchWindow, Date, Date)] = [
            (
                .sixMonths,
                TestFixtures.date(2025, 12, 15, hour: 12, calendar: calendar),
                TestFixtures.date(2026, 12, 15, hour: 12, calendar: calendar)
            ),
            (
                .oneYear,
                TestFixtures.date(2025, 6, 15, hour: 12, calendar: calendar),
                TestFixtures.date(2027, 6, 15, hour: 12, calendar: calendar)
            ),
            (
                .twoYears,
                TestFixtures.date(2024, 6, 15, hour: 12, calendar: calendar),
                TestFixtures.date(2028, 6, 15, hour: 12, calendar: calendar)
            )
        ]

        for (window, expectedStart, expectedEnd) in cases {
            let range = window.dateRange(around: reference, calendar: calendar)
            #expect(range.start == expectedStart)
            #expect(range.end == expectedEnd)
        }
    }

    @Test func calendarServiceErrorProvidesUserFacingDescriptions() {
        #expect(CalendarServiceError.accessDenied.errorDescription?.isEmpty == false)
        #expect(CalendarServiceError.eventNotFound.errorDescription?.isEmpty == false)
        #expect(CalendarServiceError.readOnlyCalendar.errorDescription?.isEmpty == false)
    }

    @Test func calendarEventDefaultsAndMockEventsAreConsistent() {
        let calendar = TestFixtures.calendar()
        let start = TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        let end = TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)

        let plain = CalendarEvent(title: "Plain", startDate: start, endDate: end)
        #expect(plain.hasAlarm == false)
        #expect(plain.isRecurring == false)

        let withReminder = CalendarEvent(title: "Alerted", startDate: start, endDate: end, reminder: .tenMinutesBefore, recurrence: .weekly)
        #expect(withReminder.hasAlarm == true)
        #expect(withReminder.isRecurring == true)

        let overridden = CalendarEvent(title: "Override", startDate: start, endDate: end, reminder: .none, hasAlarm: true)
        #expect(overridden.hasAlarm == true)

        let mocks = CalendarEvent.mockEvents(relativeTo: start, calendar: calendar)
        #expect(mocks.count == 5)
        #expect(mocks.contains { $0.isAllDay })
        #expect(mocks.contains { $0.isRecurring })
    }

    @Test func mockServiceCalendarTogglingAndDefaultCalendar() {
        let calendar = TestFixtures.calendar()
        let ref = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let mock = MockCalendarService(events: [], referenceDate: ref, calendar: calendar)

        #expect(mock.defaultCalendar?.id == SampleCalendarData.workCalendar.id)
        #expect(mock.isCalendarEnabled(SampleCalendarData.workCalendar.id) == true)

        mock.setAllCalendars(enabled: false)
        #expect(mock.enabledCalendars.isEmpty)
        #expect(mock.isCalendarEnabled(SampleCalendarData.workCalendar.id) == false)

        mock.setAllCalendars(enabled: true)
        #expect(mock.enabledCalendars.count == mock.allCalendars.count)
    }

    @Test func calendarVisibilitySummaryReflectsAccessAndEnabledCount() {
        let calendar = TestFixtures.calendar()
        let ref = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let mock = MockCalendarService(events: [], referenceDate: ref, calendar: calendar)
        let total = mock.allCalendars.count

        #expect(total == 5)
        #expect(mock.calendarVisibilitySummary == "All")

        mock.setCalendar(SampleCalendarData.workCalendar.id, enabled: false)
        #expect(mock.calendarVisibilitySummary == "4 of 5")

        mock.setAllCalendars(enabled: false)
        #expect(mock.calendarVisibilitySummary == "0 of 5")

        mock.setAllCalendars(enabled: true)
        // A stale disabled ID that does not match any active calendar still reports "All".
        mock.setCalendar("deleted-calendar-id", enabled: false)
        #expect(mock.calendarVisibilitySummary == "All")

        let emptyMock = MockCalendarService(calendars: [], events: [], referenceDate: ref, calendar: calendar)
        #expect(emptyMock.calendarVisibilitySummary == "None")

        let deniedService = StubCalendarService(authorizationStatus: .denied)
        #expect(deniedService.calendarVisibilitySummary == "Access Needed")
    }

    @Test func mockServiceFetchAndSearchHandleBoundariesAndFields() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let june16 = TestFixtures.date(2026, 6, 16, calendar: calendar)

        let byLocation = TestFixtures.event(
            id: "loc",
            title: "Beta",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar),
            location: "Shibuya HQ"
        )
        let byNotes = TestFixtures.event(
            id: "notes",
            title: "Alpha",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar), // zero-duration
            notes: "Meet near SHIBUYA station"
        )
        let hiddenCalendarEvent = TestFixtures.event(
            id: "hidden",
            title: "Shibuya Holiday",
            start: june15,
            end: TestFixtures.date(2026, 6, 15, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true,
            calendarIdentifier: SampleCalendarData.holidaysCalendar.id
        )

        let mock = MockCalendarService(
            events: [byLocation, byNotes, hiddenCalendarEvent],
            referenceDate: june15,
            calendar: calendar
        )

        // Invalid range returns empty.
        #expect(mock.fetchEvents(from: june16, to: june15).isEmpty)
        #expect(mock.fetchEvents(from: june15, to: june15).isEmpty)
        #expect(mock.fetchEvents(from: june15, to: june16).count == 3)

        // Blank search returns empty; disabling holidays hides its match; ties sort by title.
        #expect(mock.searchEvents(matching: "   ", from: june15, to: june16).isEmpty)
        mock.setCalendar(SampleCalendarData.holidaysCalendar.id, enabled: false)
        let matches = mock.searchEvents(matching: "shibuya", from: june15, to: june16)
        #expect(matches.map(\.id) == ["notes", "loc"])
    }

    @Test func mockServiceSaveUpdateAndDeleteEnforceInvariantsAndSpans() throws {
        let calendar = TestFixtures.calendar()
        let start = TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        let earlierEnd = TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar)

        let mock = MockCalendarService(events: [], referenceDate: start, calendar: calendar)
        var changeNotifications = 0
        mock.onStoreChanged = { changeNotifications += 1 }
        let initialToken = mock.storeChangeToken

        // Saving with endDate < startDate clamps endDate, and read-only calendar falls back to defaultCalendar.
        try mock.saveEvent(
            title: "Clamped",
            startDate: start,
            endDate: earlierEnd,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: SampleCalendarData.holidaysCalendar.id,
            reminder: .none
        )

        #expect(changeNotifications == 1)
        #expect(mock.storeChangeToken != initialToken)

        let rangeStart = TestFixtures.date(2026, 6, 1, calendar: calendar)
        let rangeEnd = TestFixtures.date(2026, 7, 1, calendar: calendar)
        let saved = try #require(mock.fetchEvents(from: rangeStart, to: rangeEnd).first)
        #expect(saved.endDate == start)
        #expect(saved.calendarIdentifier == SampleCalendarData.workCalendar.id)

        // Updating a non-existent event throws eventNotFound.
        let ghost = TestFixtures.event(id: "missing", title: "Ghost", start: start, end: start)
        #expect(throws: CalendarServiceError.eventNotFound) {
            try mock.updateEvent(
                originalEvent: ghost,
                title: "Nope",
                startDate: start,
                endDate: start,
                isAllDay: false,
                location: nil,
                notes: nil,
                calendarIdentifier: nil,
                reminder: .none,
                span: .thisEvent
            )
        }

        // Recurring deletion: .thisEvent removes one occurrence; .futureEvents removes target and later ones.
        let seriesEvents = (0..<4).map { week in
            let occStart = TestFixtures.date(2026, 6, 1 + week * 7, hour: 9, calendar: calendar)
            let occEnd = TestFixtures.date(2026, 6, 1 + week * 7, hour: 10, calendar: calendar)
            return TestFixtures.event(
                id: "series-\(week)",
                eventIdentifier: "series-id",
                title: "Weekly",
                start: occStart,
                end: occEnd,
                recurrence: .weekly
            )
        }
        let seriesMock = MockCalendarService(events: seriesEvents, referenceDate: start, calendar: calendar)

        try seriesMock.deleteEvent(seriesEvents[0], span: .thisEvent)
        #expect(seriesMock.fetchEvents(from: rangeStart, to: rangeEnd).map(\.id) == ["series-1", "series-2", "series-3"])

        try seriesMock.deleteEvent(seriesEvents[2], span: .futureEvents)
        #expect(seriesMock.fetchEvents(from: rangeStart, to: rangeEnd).map(\.id) == ["series-1"])

        // Deleting a non-existent event throws eventNotFound.
        #expect(throws: CalendarServiceError.eventNotFound) {
            try seriesMock.deleteEvent(ghost, span: .thisEvent)
        }
    }

    @Test func mockCalendarServiceRejectsReadOnlyCalendarMutations() {
        let calendar = TestFixtures.calendar()
        let day = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let holiday = TestFixtures.event(
            id: "holiday-ro",
            eventIdentifier: "holiday-ro",
            title: "Holiday",
            start: day,
            end: TestFixtures.date(2026, 6, 15, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true,
            calendarIdentifier: SampleCalendarData.holidaysCalendar.id,
            calendarTitle: SampleCalendarData.holidaysCalendar.title
        )
        let mock = MockCalendarService(events: [holiday], referenceDate: day, calendar: calendar)

        #expect(throws: CalendarServiceError.readOnlyCalendar) {
            try mock.updateEvent(
                originalEvent: holiday,
                title: "Edited",
                startDate: holiday.startDate,
                endDate: holiday.endDate,
                isAllDay: true,
                location: nil,
                notes: nil,
                calendarIdentifier: holiday.calendarIdentifier,
                reminder: .none,
                span: .thisEvent
            )
        }

        #expect(throws: CalendarServiceError.readOnlyCalendar) {
            try mock.deleteEvent(holiday, span: .thisEvent)
        }
    }

    @Test func holidayCalendarDetectionMatchesReadOnlyAndSubscribedHolidayCalendars() {
        #expect(CalendarItem.detectHolidayCalendar(title: "US Holidays", allowsContentModifications: false) == true)
        #expect(CalendarItem.detectHolidayCalendar(title: "Japanese Holidays", allowsContentModifications: false) == true)
        #expect(CalendarItem.detectHolidayCalendar(title: "日本の祝日", allowsContentModifications: false) == true)
        #expect(CalendarItem.detectHolidayCalendar(title: "Holidays", allowsContentModifications: true, isSubscribed: true) == true)

        // Writable personal calendars or non-holiday read-only calendars are not flagged as holiday calendars.
        #expect(CalendarItem.detectHolidayCalendar(title: "Holiday Plans", allowsContentModifications: true) == false)
        #expect(CalendarItem.detectHolidayCalendar(title: "Birthdays", allowsContentModifications: false) == false)
        #expect(CalendarItem.detectHolidayCalendar(title: "Work", allowsContentModifications: true) == false)

        // Sample data marks the read-only Holidays calendar and its events as holidays.
        #expect(SampleCalendarData.holidaysCalendar.isHolidayCalendar == true)
        #expect(SampleCalendarData.workCalendar.isHolidayCalendar == false)
        let sampleEvents = SampleCalendarData.makeEvents(
            relativeTo: TestFixtures.date(2026, 6, 15, calendar: TestFixtures.calendar()),
            calendar: TestFixtures.calendar()
        )
        #expect(sampleEvents.contains { $0.isHoliday && $0.calendarIdentifier == SampleCalendarData.holidaysCalendar.id })
        #expect(sampleEvents.filter { $0.calendarIdentifier == SampleCalendarData.workCalendar.id }.allSatisfy { !$0.isHoliday })
    }

    @Test func mockServiceRejectsReadOnlyTargetCalendarAndNoWritableCalendars() throws {
        let calendar = TestFixtures.calendar()
        let day = TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        let end = TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)

        // Saving when zero writable calendars exist throws readOnlyCalendar.
        let readOnlyOnlyMock = MockCalendarService(
            calendars: [SampleCalendarData.holidaysCalendar],
            events: [],
            referenceDate: day,
            calendar: calendar
        )
        #expect(throws: CalendarServiceError.readOnlyCalendar) {
            try readOnlyOnlyMock.saveEvent(
                title: "Blocked",
                startDate: day,
                endDate: end,
                isAllDay: false,
                location: nil,
                notes: nil,
                calendarIdentifier: SampleCalendarData.holidaysCalendar.id,
                reminder: .none
            )
        }

        // Moving an existing writable event onto a read-only calendar throws readOnlyCalendar.
        let writableEvent = TestFixtures.event(
            id: "w-1",
            eventIdentifier: "w-1",
            title: "Standup",
            start: day,
            end: end,
            calendarIdentifier: SampleCalendarData.workCalendar.id
        )
        let mock = MockCalendarService(events: [writableEvent], referenceDate: day, calendar: calendar)
        #expect(throws: CalendarServiceError.readOnlyCalendar) {
            try mock.updateEvent(
                originalEvent: writableEvent,
                title: "Moved",
                startDate: day,
                endDate: end,
                isAllDay: false,
                location: nil,
                notes: nil,
                calendarIdentifier: SampleCalendarData.holidaysCalendar.id,
                reminder: .none,
                span: .thisEvent
            )
        }
    }

    @Test func convenienceUpdateEventPreservesOriginalRecurrenceAndFutureShiftPreservesWallClockAcrossDST() throws {
        let pacific = TestFixtures.calendar(timeZoneIdentifier: "America/Los_Angeles", firstWeekday: 1)
        let beforeDSTStart = TestFixtures.date(2026, 3, 1, hour: 9, calendar: pacific)
        let beforeDSTEnd = TestFixtures.date(2026, 3, 1, hour: 10, calendar: pacific)
        let afterDSTStart = TestFixtures.date(2026, 3, 15, hour: 9, calendar: pacific)
        let afterDSTEnd = TestFixtures.date(2026, 3, 15, hour: 10, calendar: pacific)

        let occ1 = TestFixtures.event(
            id: "dst-1",
            eventIdentifier: "dst-series",
            title: "Weekly Sync",
            start: beforeDSTStart,
            end: beforeDSTEnd,
            recurrence: .weekly
        )
        let occ2 = TestFixtures.event(
            id: "dst-2",
            eventIdentifier: "dst-series",
            title: "Weekly Sync",
            start: afterDSTStart,
            end: afterDSTEnd,
            recurrence: .weekly
        )

        let mock = MockCalendarService(events: [occ1, occ2], referenceDate: beforeDSTStart, calendar: pacific)

        // Convenience updateEvent overload without explicit recurrence must keep .weekly intact.
        try mock.updateEvent(
            originalEvent: occ1,
            title: "Renamed Sync",
            startDate: beforeDSTStart,
            endDate: beforeDSTEnd,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: occ1.calendarIdentifier,
            reminder: .none,
            span: .thisEvent
        )

        let rangeStart = TestFixtures.date(2026, 2, 20, calendar: pacific)
        let rangeEnd = TestFixtures.date(2026, 3, 30, calendar: pacific)
        let afterRename = try #require(
            mock.fetchEvents(from: rangeStart, to: rangeEnd).first { $0.id == "dst-1" }
        )
        #expect(afterRename.title == "Renamed Sync")
        #expect(afterRename.recurrence == .weekly)

        // Moving future events from 9:00 AM -> 10:30 AM keeps post-DST occurrence at 10:30 AM local time.
        let shiftedStart = TestFixtures.date(2026, 3, 1, hour: 10, minute: 30, calendar: pacific)
        let shiftedEnd = TestFixtures.date(2026, 3, 1, hour: 11, minute: 30, calendar: pacific)
        try mock.updateEvent(
            originalEvent: afterRename,
            title: "Shifted Sync",
            startDate: shiftedStart,
            endDate: shiftedEnd,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: afterRename.calendarIdentifier,
            reminder: .none,
            recurrence: .weekly,
            span: .futureEvents,
            calendar: pacific
        )

        let updatedEvents = mock.fetchEvents(from: rangeStart, to: rangeEnd)
            .sorted { $0.startDate < $1.startDate }
        #expect(updatedEvents.count == 2)
        let postDSTComponents = pacific.dateComponents([.year, .month, .day, .hour, .minute], from: updatedEvents[1].startDate)
        #expect(postDSTComponents.year == 2026)
        #expect(postDSTComponents.month == 3)
        #expect(postDSTComponents.day == 15)
        #expect(postDSTComponents.hour == 10)
        #expect(postDSTComponents.minute == 30)
    }
}
