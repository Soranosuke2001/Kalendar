//
//  CalendarServicing.swift
//  Kalendar
//

import EventKit
import SwiftUI

struct CalendarItem: Identifiable, Hashable {
    let id: String
    let title: String
    let color: Color
    let sourceIdentifier: String
    let sourceTitle: String
    let allowsContentModifications: Bool

    init(
        id: String,
        title: String,
        color: Color,
        sourceIdentifier: String,
        sourceTitle: String,
        allowsContentModifications: Bool = true
    ) {
        self.id = id
        self.title = title
        self.color = color
        self.sourceIdentifier = sourceIdentifier
        self.sourceTitle = sourceTitle
        self.allowsContentModifications = allowsContentModifications
    }

    init(ekCalendar: EKCalendar) {
        self.id = ekCalendar.calendarIdentifier
        self.title = ekCalendar.title
        self.color = Color(cgColor: ekCalendar.cgColor)
        self.sourceIdentifier = ekCalendar.source?.sourceIdentifier ?? "unknown"
        let sourceTitle = ekCalendar.source?.title
        self.sourceTitle = (sourceTitle?.isEmpty == false) ? sourceTitle! : "Other"
        self.allowsContentModifications = ekCalendar.allowsContentModifications
    }
}

struct CalendarSourceGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let calendars: [CalendarItem]
}

protocol CalendarServicing: AnyObject {
    var authorizationStatus: EKAuthorizationStatus { get }
    var hasReadAccess: Bool { get }
    var storeChangeToken: UUID { get }
    var disabledCalendarIdentifiers: Set<String> { get }
    var onStoreChanged: (() -> Void)? { get set }

    var allCalendars: [CalendarItem] { get }
    var calendarGroups: [CalendarSourceGroup] { get }
    var enabledCalendars: [CalendarItem] { get }
    var writableCalendars: [CalendarItem] { get }
    var defaultCalendar: CalendarItem? { get }

    @discardableResult
    func requestAccess() async -> Bool
    func isCalendarEnabled(_ calendarIdentifier: String) -> Bool
    func setCalendar(_ calendarIdentifier: String, enabled: Bool)
    func setAllCalendars(enabled: Bool)

    func fetchEvents(from startDate: Date, to endDate: Date) -> [CalendarEvent]
    func searchEvents(matching query: String, from startDate: Date, to endDate: Date) -> [CalendarEvent]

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
    ) throws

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
    ) throws

    func deleteEvent(_ event: CalendarEvent, span: EKSpan) throws
}

extension CalendarServicing {
    func saveEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String?,
        reminder: EventReminder
    ) throws {
        try saveEvent(
            title: title,
            startDate: startDate,
            endDate: endDate,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            calendarIdentifier: calendarIdentifier,
            reminder: reminder,
            recurrence: .never,
            calendar: .current
        )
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
        span: EKSpan
    ) throws {
        try updateEvent(
            originalEvent: originalEvent,
            title: title,
            startDate: startDate,
            endDate: endDate,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            calendarIdentifier: calendarIdentifier,
            reminder: reminder,
            recurrence: .never,
            span: span,
            calendar: .current
        )
    }

    func deleteEvent(_ event: CalendarEvent) throws {
        try deleteEvent(event, span: .thisEvent)
    }
}
