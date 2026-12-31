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

    var defaultCalendar: CalendarItem? {
        writableCalendars.first { $0.id == SampleCalendarData.workCalendar.id } ?? writableCalendars.first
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
        guard let targetCalendar = resolveWritableCalendar(identifier: calendarIdentifier) else {
            throw CalendarServiceError.readOnlyCalendar
        }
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
            calendarIdentifier: targetCalendar.id,
            calendarTitle: targetCalendar.title,
            calendarColor: targetCalendar.color,
            reminder: reminder,
            recurrence: recurrence,
            isHoliday: targetCalendar.isHolidayCalendar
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

        guard !isReadOnlyCalendar(identifier: existingEvent.calendarIdentifier),
              !isReadOnlyCalendar(identifier: calendarIdentifier) else {
            throw CalendarServiceError.readOnlyCalendar
        }

        let targetCalendar = resolveWritableCalendar(identifier: calendarIdentifier)
        let clampedEnd = max(startDate, endDate)

        if span == .futureEvents, let sharedIdentifier = originalEvent.eventIdentifier {
            let originalStartDay = calendar.startOfDay(for: originalEvent.startDate)
            let newStartDay = calendar.startOfDay(for: startDate)
            let dayDelta = calendar.dateComponents([.day], from: originalStartDay, to: newStartDay).day ?? 0
            let newTime = calendar.dateComponents([.hour, .minute, .second], from: startDate)
            let newDuration = clampedEnd.timeIntervalSince(startDate)
            let allDaySpanDays = max(
                0,
                calendar.dateComponents(
                    [.day],
                    from: newStartDay,
                    to: calendar.startOfDay(for: clampedEnd)
                ).day ?? 0
            )

            for index in storedEvents.indices {
                let candidate = storedEvents[index]
                guard candidate.eventIdentifier == sharedIdentifier,
                      candidate.startDate >= originalEvent.startDate else {
                    continue
                }
                let candidateDay = calendar.startOfDay(for: candidate.startDate)
                let shiftedDay = calendar.date(byAdding: .day, value: dayDelta, to: candidateDay) ?? candidateDay
                let updatedStart: Date
                let updatedEnd: Date
                if isAllDay {
                    updatedStart = shiftedDay
                    let shiftedEndDay = calendar.date(byAdding: .day, value: allDaySpanDays, to: shiftedDay) ?? shiftedDay
                    updatedEnd = calendar.date(bySettingHour: 23, minute: 59, second: 59, of: shiftedEndDay) ?? shiftedEndDay
                } else {
                    updatedStart = calendar.date(
                        bySettingHour: newTime.hour ?? 0,
                        minute: newTime.minute ?? 0,
                        second: newTime.second ?? 0,
                        of: shiftedDay
                    ) ?? shiftedDay
                    updatedEnd = updatedStart.addingTimeInterval(newDuration)
                }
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
