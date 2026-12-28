//
//  MockCalendarService.swift
//  Kalendar
//

import EventKit
import Observation
import SwiftUI

@MainActor
@Observable
final class MockCalendarService: CalendarServicing {
    private(set) var authorizationStatus: EKAuthorizationStatus = .fullAccess
    private(set) var storeChangeToken = UUID()
    private(set) var disabledCalendarIdentifiers: Set<String> = []

    var onStoreChanged: (@MainActor () -> Void)?

    private var calendars: [CalendarItem]
    private var storedEvents: [CalendarEvent]
    private let referenceDate: Date
    private let fixtureCalendar: Calendar

    init(
        calendars: [CalendarItem]? = nil,
        events: [CalendarEvent]? = nil,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) {
        self.calendars = calendars ?? SampleCalendarData.calendars
        self.referenceDate = referenceDate
        self.fixtureCalendar = calendar
        self.storedEvents = events ?? SampleCalendarData.makeEvents(relativeTo: referenceDate, calendar: calendar)
    }

    var hasReadAccess: Bool {
        authorizationStatus == .fullAccess
    }

    @discardableResult
    func requestAccess() async -> Bool {
        true
    }

    // MARK: - Calendars & Filtering

    var allCalendars: [CalendarItem] {
        calendars.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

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

    var defaultCalendar: CalendarItem? {
        writableCalendars.first { $0.id == SampleCalendarData.workCalendar.id } ?? writableCalendars.first
    }

    func isCalendarEnabled(_ calendarIdentifier: String) -> Bool {
        !disabledCalendarIdentifiers.contains(calendarIdentifier)
    }

    func setCalendar(_ calendarIdentifier: String, enabled: Bool) {
        if enabled {
            disabledCalendarIdentifiers.remove(calendarIdentifier)
        } else {
            disabledCalendarIdentifiers.insert(calendarIdentifier)
        }
        notifyChange()
    }

    func setAllCalendars(enabled: Bool) {
        if enabled {
            disabledCalendarIdentifiers.removeAll()
        } else {
            disabledCalendarIdentifiers = Set(allCalendars.map(\.id))
        }
        notifyChange()
    }

    // MARK: - Fetching & Search

    func fetchEvents(from startDate: Date, to endDate: Date) -> [CalendarEvent] {
        guard startDate < endDate else { return [] }
        let enabledIDs = Set(enabledCalendars.map(\.id))

        return storedEvents.filter { event in
            if let calID = event.calendarIdentifier, !enabledIDs.contains(calID) {
                return false
            }
            if event.isAllDay {
                return event.startDate < endDate && event.endDate >= startDate
            }
            if event.startDate == event.endDate {
                return event.startDate >= startDate && event.startDate < endDate
            }
            return event.startDate < endDate && event.endDate > startDate
        }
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

    // MARK: - Mutations

    func saveEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String?,
        reminder: EventReminder,
        recurrence: EventRecurrence = .never,
        calendar: Calendar = .current
    ) throws {
        let targetCalendar = resolveWritableCalendar(identifier: calendarIdentifier)
        let eventID = "sample-\(UUID().uuidString)"
        let clampedEnd = max(startDate, endDate)

        let created = CalendarEvent(
            id: "\(eventID)_\(startDate.timeIntervalSince1970)",
            eventIdentifier: eventID,
            title: title,
            startDate: startDate,
            endDate: clampedEnd,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            calendarIdentifier: targetCalendar?.id,
            calendarTitle: targetCalendar?.title ?? "Calendar",
            calendarColor: targetCalendar?.color ?? .blue,
            reminder: reminder,
            recurrence: recurrence,
            isHoliday: targetCalendar?.isHolidayCalendar ?? false
        )

        storedEvents.append(created)
        notifyChange()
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
        recurrence: EventRecurrence = .never,
        span: EKSpan,
        calendar: Calendar = .current
    ) throws {
        guard let existingEvent = storedEvents.first(where: { $0.id == originalEvent.id }) else {
            throw CalendarServiceError.eventNotFound
        }

        guard !isReadOnlyCalendar(identifier: existingEvent.calendarIdentifier) else {
            throw CalendarServiceError.readOnlyCalendar
        }

        let targetCalendar = resolveWritableCalendar(identifier: calendarIdentifier)
        let clampedEnd = max(startDate, endDate)

        if span == .futureEvents, let sharedIdentifier = originalEvent.eventIdentifier {
            let startShift = startDate.timeIntervalSince(originalEvent.startDate)
            let newDuration = clampedEnd.timeIntervalSince(startDate)

            for index in storedEvents.indices {
                let candidate = storedEvents[index]
                guard candidate.eventIdentifier == sharedIdentifier,
                      candidate.startDate >= originalEvent.startDate else {
                    continue
                }
                let updatedStart = candidate.startDate.addingTimeInterval(startShift)
                let updatedEnd = updatedStart.addingTimeInterval(newDuration)
                let resolvedRecurrence = recurrence.isUnsupportedExisting ? candidate.recurrence : recurrence
                storedEvents[index] = CalendarEvent(
                    id: "\(sharedIdentifier)_\(updatedStart.timeIntervalSince1970)",
                    eventIdentifier: sharedIdentifier,
                    title: title,
                    startDate: updatedStart,
                    endDate: updatedEnd,
                    isAllDay: isAllDay,
                    location: location,
                    notes: notes,
                    calendarIdentifier: targetCalendar?.id ?? candidate.calendarIdentifier,
                    calendarTitle: targetCalendar?.title ?? candidate.calendarTitle,
                    calendarColor: targetCalendar?.color ?? candidate.calendarColor,
                    reminder: reminder,
                    recurrence: resolvedRecurrence,
                    isHoliday: targetCalendar?.isHolidayCalendar ?? candidate.isHoliday
                )
            }
        } else if let index = storedEvents.firstIndex(where: { $0.id == originalEvent.id }) {
            let existing = storedEvents[index]
            let resolvedRecurrence = recurrence.isUnsupportedExisting ? existing.recurrence : recurrence
            storedEvents[index] = CalendarEvent(
                id: existing.id,
                eventIdentifier: existing.eventIdentifier,
                title: title,
                startDate: startDate,
                endDate: clampedEnd,
                isAllDay: isAllDay,
                location: location,
                notes: notes,
                calendarIdentifier: targetCalendar?.id ?? existing.calendarIdentifier,
                calendarTitle: targetCalendar?.title ?? existing.calendarTitle,
                calendarColor: targetCalendar?.color ?? existing.calendarColor,
                reminder: reminder,
                recurrence: resolvedRecurrence,
                isHoliday: targetCalendar?.isHolidayCalendar ?? existing.isHoliday
            )
        }

        notifyChange()
    }

    func deleteEvent(_ event: CalendarEvent, span: EKSpan = .thisEvent) throws {
        guard let existingEvent = storedEvents.first(where: { $0.id == event.id }) else {
            throw CalendarServiceError.eventNotFound
        }

        guard !isReadOnlyCalendar(identifier: existingEvent.calendarIdentifier) else {
            throw CalendarServiceError.readOnlyCalendar
        }

        if span == .futureEvents, let sharedIdentifier = event.eventIdentifier {
            storedEvents.removeAll {
                $0.eventIdentifier == sharedIdentifier && $0.startDate >= event.startDate
            }
        } else {
            storedEvents.removeAll { $0.id == event.id }
        }
        notifyChange()
    }

    func resetToSampleData() {
        disabledCalendarIdentifiers.removeAll()
        calendars = SampleCalendarData.calendars
        storedEvents = SampleCalendarData.makeEvents(relativeTo: referenceDate, calendar: fixtureCalendar)
        notifyChange()
    }

    // MARK: - Private Helpers

    private func isReadOnlyCalendar(identifier: String?) -> Bool {
        guard let identifier,
              let matched = calendars.first(where: { $0.id == identifier }) else {
            return false
        }
        return !matched.allowsContentModifications
    }

    private func resolveWritableCalendar(identifier: String?) -> CalendarItem? {
        if let identifier,
           let matched = writableCalendars.first(where: { $0.id == identifier }) {
            return matched
        }
        return defaultCalendar
    }

    private func notifyChange() {
        storeChangeToken = UUID()
        onStoreChanged?()
    }
}
