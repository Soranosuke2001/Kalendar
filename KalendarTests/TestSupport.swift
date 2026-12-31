//
//  TestSupport.swift
//  KalendarTests
//

import EventKit
import Foundation
import SwiftUI
import Testing
@testable import Kalendar

@MainActor
enum TestFixtures {
    static func makeIsolatedDefaults(prefix: String = "kalendar.tests") throws -> (UserDefaults, String) {
        let suiteName = "\(prefix).\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        return (defaults, suiteName)
    }

    static func calendar(
        timeZoneIdentifier: String = "UTC",
        firstWeekday: Int = 1
    ) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = TimeZone(identifier: timeZoneIdentifier) ?? .gmt
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 0,
        minute: Int = 0,
        second: Int = 0,
        calendar: Calendar
    ) -> Date {
        let components = DateComponents(
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            second: second
        )
        guard let date = calendar.date(from: components) else {
            preconditionFailure("Invalid test date components: \(components)")
        }
        return date
    }

    static func event(
        id: String = UUID().uuidString,
        eventIdentifier: String? = nil,
        title: String = "Test Event",
        start: Date,
        end: Date,
        isAllDay: Bool = false,
        location: String? = nil,
        notes: String? = nil,
        calendarIdentifier: String? = nil,
        calendarTitle: String? = nil,
        calendarColor: Color? = nil,
        reminder: EventReminder = .none,
        recurrence: EventRecurrence = .never,
        isHoliday: Bool = false
    ) -> CalendarEvent {
        let defaultCalendar = SampleCalendarData.workCalendar
        return CalendarEvent(
            id: id,
            eventIdentifier: eventIdentifier,
            title: title,
            startDate: start,
            endDate: end,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            calendarIdentifier: calendarIdentifier ?? defaultCalendar.id,
            calendarTitle: calendarTitle ?? defaultCalendar.title,
            calendarColor: calendarColor ?? defaultCalendar.color,
            reminder: reminder,
            recurrence: recurrence,
            isHoliday: isHoliday
        )
    }

    static func viewModel(
        referenceDate: Date,
        calendar: Calendar,
        events: [CalendarEvent] = [],
        settings: AppSettings? = nil
    ) -> CalendarViewModel {
        CalendarViewModel(
            referenceDate: referenceDate,
            calendar: calendar,
            settings: settings ?? AppSettings(inMemory: true),
            previewEvents: events
        )
    }
}

@MainActor
final class StubCalendarService: CalendarServicing {
    var authorizationStatus: EKAuthorizationStatus
    var storeChangeToken = UUID()
    var disabledCalendarIdentifiers: Set<String> = []
    var onStoreChanged: (@MainActor () -> Void)?

    var allCalendars: [CalendarItem] = []
    var calendarGroups: [CalendarSourceGroup] = []
    var enabledCalendars: [CalendarItem] = []
    var writableCalendars: [CalendarItem] = []
    var defaultCalendar: CalendarItem?

    var requestAccessResult: Bool
    var pendingAuthorizationStatus: EKAuthorizationStatus?
    var fetchedEvents: [CalendarEvent]
    var fetchEventsCallCount = 0
    var mutationError: Error?

    init(
        authorizationStatus: EKAuthorizationStatus = .denied,
        requestAccessResult: Bool = false,
        fetchedEvents: [CalendarEvent] = [],
        mutationError: Error? = nil
    ) {
        self.authorizationStatus = authorizationStatus
        self.requestAccessResult = requestAccessResult
        self.fetchedEvents = fetchedEvents
        self.mutationError = mutationError
    }

    var hasReadAccess: Bool {
        authorizationStatus == .fullAccess
    }

    @discardableResult
    func requestAccess() async -> Bool {
        authorizationStatus = requestAccessResult ? .fullAccess : .denied
        return requestAccessResult
    }

    func refreshAuthorizationStatus() {
        if let pendingAuthorizationStatus, pendingAuthorizationStatus != authorizationStatus {
            authorizationStatus = pendingAuthorizationStatus
            storeChangeToken = UUID()
        }
    }

    func isCalendarEnabled(_ calendarIdentifier: String) -> Bool {
        !disabledCalendarIdentifiers.contains(calendarIdentifier)
    }

    func setCalendar(_ calendarIdentifier: String, enabled: Bool) {}
    func setAllCalendars(enabled: Bool) {}

    func fetchEvents(from startDate: Date, to endDate: Date) -> [CalendarEvent] {
        fetchEventsCallCount += 1
        return fetchedEvents
    }

    func searchEvents(matching query: String, from startDate: Date, to endDate: Date) -> [CalendarEvent] {
        fetchedEvents
    }

    func saveEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String?,
        reminder: EventReminder,
        recurrence: EventRecurrence,
        calendar: Calendar
    ) throws {
        if let mutationError { throw mutationError }
    }

    func updateEvent(
        originalEvent: CalendarEvent,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String?,
        reminder: EventReminder,
        recurrence: EventRecurrence,
        span: EKSpan,
        calendar: Calendar
    ) throws {
        if let mutationError { throw mutationError }
    }

    func deleteEvent(_ event: CalendarEvent, span: EKSpan) throws {
        if let mutationError { throw mutationError }
    }
}
