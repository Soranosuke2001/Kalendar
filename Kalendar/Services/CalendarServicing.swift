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
    let isHolidayCalendar: Bool

    private static let holidayKeywords: [String] = [
        "holiday",
        "祝日",
        "祭日",
        "公休日",
        "节假日",
        "節假日",
        "假日",
        "공휴일",
        "feriado",
        "festivo",
        "férié",
        "feiertag",
        "festività"
    ]

    init(
        id: String,
        title: String,
        color: Color,
        sourceIdentifier: String,
        sourceTitle: String,
        allowsContentModifications: Bool = true,
        isHolidayCalendar: Bool? = nil
    ) {
        self.id = id
        self.title = title
        self.color = color
        self.sourceIdentifier = sourceIdentifier
        self.sourceTitle = sourceTitle
        self.allowsContentModifications = allowsContentModifications
        self.isHolidayCalendar = isHolidayCalendar ?? Self.detectHolidayCalendar(
            title: title,
            allowsContentModifications: allowsContentModifications
        )
    }

    init(ekCalendar: EKCalendar) {
        self.id = ekCalendar.calendarIdentifier
        self.title = ekCalendar.title
        self.color = Color(cgColor: ekCalendar.cgColor)
        self.sourceIdentifier = ekCalendar.source?.sourceIdentifier ?? "unknown"
        if let sourceTitle = ekCalendar.source?.title, !sourceTitle.isEmpty {
            self.sourceTitle = sourceTitle
        } else {
            self.sourceTitle = "Other"
        }
        self.allowsContentModifications = ekCalendar.allowsContentModifications
        self.isHolidayCalendar = Self.detectHolidayCalendar(ekCalendar: ekCalendar)
    }

    static func detectHolidayCalendar(ekCalendar: EKCalendar) -> Bool {
        detectHolidayCalendar(
            title: ekCalendar.title,
            allowsContentModifications: ekCalendar.allowsContentModifications,
            isSubscribed: ekCalendar.type == .subscription
        )
    }

    static func detectHolidayCalendar(
        title: String,
        allowsContentModifications: Bool,
        isSubscribed: Bool = false
    ) -> Bool {
        guard !allowsContentModifications || isSubscribed else {
            return false
        }
        return holidayKeywords.contains { keyword in
            title.localizedCaseInsensitiveContains(keyword)
        }
    }
}

struct CalendarSourceGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let calendars: [CalendarItem]
}

@MainActor
protocol CalendarServicing: AnyObject {
    var authorizationStatus: EKAuthorizationStatus { get }
    var hasReadAccess: Bool { get }
    var storeChangeToken: UUID { get }
    var disabledCalendarIdentifiers: Set<String> { get }
    var onStoreChanged: (@MainActor () -> Void)? { get set }

    var allCalendars: [CalendarItem] { get }
    var calendarGroups: [CalendarSourceGroup] { get }
    var enabledCalendars: [CalendarItem] { get }
    var writableCalendars: [CalendarItem] { get }
    var defaultCalendar: CalendarItem? { get }

    @discardableResult
    func requestAccess() async -> Bool
    func refreshAuthorizationStatus()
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
    func refreshAuthorizationStatus() {}

    var calendarGroups: [CalendarSourceGroup] {
        let grouped = Dictionary(grouping: allCalendars, by: \.sourceIdentifier)
        return grouped
            .map { sourceID, items in
                let title = items.first?.sourceTitle ?? "Other"
                return CalendarSourceGroup(
                    id: sourceID,
                    title: title,
                    calendars: items.sorted {
                        $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                    }
                )
            }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var enabledCalendars: [CalendarItem] {
        allCalendars.filter { !disabledCalendarIdentifiers.contains($0.id) }
    }

    var writableCalendars: [CalendarItem] {
        allCalendars.filter(\.allowsContentModifications)
    }

    func isCalendarEnabled(_ calendarIdentifier: String) -> Bool {
        !disabledCalendarIdentifiers.contains(calendarIdentifier)
    }

    var calendarVisibilitySummary: String {
        guard hasReadAccess else {
            return "Access Needed"
        }
        let total = allCalendars.count
        guard total > 0 else {
            return "None"
        }
        let enabled = enabledCalendars.count
        if enabled == total {
            return "All"
        }
        return "\(enabled) of \(total)"
    }

    var localizedCalendarVisibilitySummary: LocalizedStringKey {
        guard hasReadAccess else {
            return "Access Needed"
        }
        let total = allCalendars.count
        guard total > 0 else {
            return "None"
        }
        let enabled = enabledCalendars.count
        if enabled == total {
            return "All"
        }
        return "\(enabled) of \(total)"
    }

    func searchEvents(
        matching query: String,
        from startDate: Date,
        to endDate: Date
    ) -> [CalendarEvent] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return [] }

        return fetchEvents(from: startDate, to: endDate)
            .filter { event in
                if event.title.localizedCaseInsensitiveContains(trimmedQuery) {
                    return true
                }
                if let location = event.location, location.localizedCaseInsensitiveContains(trimmedQuery) {
                    return true
                }
                if let notes = event.notes, notes.localizedCaseInsensitiveContains(trimmedQuery) {
                    return true
                }
                return false
            }
            .sorted { lhs, rhs in
                if lhs.startDate != rhs.startDate {
                    return lhs.startDate < rhs.startDate
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
    }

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
            recurrence: originalEvent.recurrence,
            span: span,
            calendar: .current
        )
    }

    func deleteEvent(_ event: CalendarEvent) throws {
        try deleteEvent(event, span: .thisEvent)
    }
}
