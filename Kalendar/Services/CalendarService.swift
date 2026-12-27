//
//  CalendarService.swift
//  Kalendar
//

import EventKit
import Observation
import SwiftUI

@Observable
final class CalendarService {
    private let eventStore = EKEventStore()
    @ObservationIgnored private nonisolated(unsafe) var storeChangedObserver: NSObjectProtocol?

    private(set) var authorizationStatus: EKAuthorizationStatus
    private(set) var storeChangeToken = UUID()

    var onStoreChanged: (() -> Void)?

    init() {
        self.authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        observeEventStoreChanges()
    }

    deinit {
        if let observer = storeChangedObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Authorization

    var hasReadAccess: Bool {
        authorizationStatus == .fullAccess
    }

    func refreshAuthorizationStatus() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
    }

    @discardableResult
    func requestAccess() async -> Bool {
        refreshAuthorizationStatus()

        if authorizationStatus == .fullAccess {
            return true
        }

        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            refreshAuthorizationStatus()
            return granted
        } catch {
            refreshAuthorizationStatus()
            return false
        }
    }

    // MARK: - Calendars

    var writableCalendars: [EKCalendar] {
        guard hasReadAccess else { return [] }
        return eventStore
            .calendars(for: .event)
            .filter(\.allowsContentModifications)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var defaultCalendar: EKCalendar? {
        guard hasReadAccess else { return nil }
        return eventStore.defaultCalendarForNewEvents ?? writableCalendars.first
    }

    // MARK: - Fetching

    func fetchEvents(from startDate: Date, to endDate: Date) -> [CalendarEvent] {
        guard hasReadAccess, startDate < endDate else {
            return []
        }

        let predicate = eventStore.predicateForEvents(
            withStart: startDate,
            end: endDate,
            calendars: nil
        )

        return eventStore
            .events(matching: predicate)
            .map(CalendarEvent.init(ekEvent:))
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
        reminder: EventReminderOption
    ) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        let ekEvent = EKEvent(eventStore: eventStore)
        apply(
            title: title,
            startDate: startDate,
            endDate: endDate,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            calendarIdentifier: calendarIdentifier,
            reminder: reminder,
            to: ekEvent
        )

        try eventStore.save(ekEvent, span: .thisEvent, commit: true)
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
        reminder: EventReminderOption,
        span: EKSpan
    ) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        guard let ekEvent = resolveEKEvent(for: originalEvent) else {
            throw CalendarServiceError.eventNotFound
        }

        apply(
            title: title,
            startDate: startDate,
            endDate: endDate,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            calendarIdentifier: calendarIdentifier,
            reminder: reminder,
            to: ekEvent
        )

        try eventStore.save(ekEvent, span: span, commit: true)
    }

    func deleteEvent(_ event: CalendarEvent, span: EKSpan = .thisEvent) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        guard let ekEvent = resolveEKEvent(for: event) else {
            return
        }

        try eventStore.remove(ekEvent, span: span, commit: true)
    }

    // MARK: - Private Helpers

    private func apply(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String?,
        reminder: EventReminderOption,
        to ekEvent: EKEvent
    ) {
        ekEvent.title = title
        ekEvent.startDate = startDate
        ekEvent.endDate = max(startDate, endDate)
        ekEvent.isAllDay = isAllDay
        ekEvent.location = location
        ekEvent.notes = notes

        if let calendarIdentifier,
           let selectedCalendar = eventStore.calendar(withIdentifier: calendarIdentifier) {
            ekEvent.calendar = selectedCalendar
        } else if ekEvent.calendar == nil {
            ekEvent.calendar = eventStore.defaultCalendarForNewEvents
        }

        if let alarm = reminder.makeEKAlarm() {
            ekEvent.alarms = [alarm]
        } else {
            ekEvent.alarms = nil
        }
    }

    private func resolveEKEvent(for event: CalendarEvent) -> EKEvent? {
        guard let identifier = event.eventIdentifier else {
            return nil
        }

        // Look up the exact occurrence first so recurring edits/deletes target the tapped instance.
        let searchStart = event.startDate.addingTimeInterval(-60)
        let searchEnd = event.startDate.addingTimeInterval(60)
        let predicate = eventStore.predicateForEvents(
            withStart: searchStart,
            end: searchEnd,
            calendars: nil
        )
        let matches = eventStore.events(matching: predicate)
        if let occurrence = matches.first(where: {
            $0.eventIdentifier == identifier && $0.startDate == event.startDate
        }) {
            return occurrence
        }

        return eventStore.event(withIdentifier: identifier)
    }

    // MARK: - Store Change Observation

    private func observeEventStoreChanges() {
        storeChangedObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refreshAuthorizationStatus()
                self.storeChangeToken = UUID()
                self.onStoreChanged?()
            }
        }
    }
}

enum CalendarServiceError: LocalizedError {
    case accessDenied
    case eventNotFound

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Calendar access is required to save or modify events."
        case .eventNotFound:
            return "The selected event could not be found in Calendar."
        }
    }
}
