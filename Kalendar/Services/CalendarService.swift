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
        calendarIdentifier: String?
    ) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        let ekEvent = EKEvent(eventStore: eventStore)
        ekEvent.title = title
        ekEvent.startDate = startDate
        ekEvent.endDate = isAllDay ? max(startDate, endDate) : max(startDate, endDate)
        ekEvent.isAllDay = isAllDay
        ekEvent.location = location
        ekEvent.notes = notes

        if let calendarIdentifier,
           let selectedCalendar = eventStore.calendar(withIdentifier: calendarIdentifier) {
            ekEvent.calendar = selectedCalendar
        } else {
            ekEvent.calendar = eventStore.defaultCalendarForNewEvents
        }

        try eventStore.save(ekEvent, span: .thisEvent, commit: true)
    }

    func deleteEvent(identifier: String) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        guard let ekEvent = eventStore.event(withIdentifier: identifier) else {
            return
        }

        try eventStore.remove(ekEvent, span: .thisEvent, commit: true)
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

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Calendar access is required to save or modify events."
        }
    }
}
