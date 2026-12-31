//
//  CalendarService.swift
//  Kalendar
//

import EventKit
import Observation
import SwiftUI

enum EventSearchWindow: String, CaseIterable, Identifiable, Hashable {
    case sixMonths = "±6 Months"
    case oneYear = "±1 Year"
    case twoYears = "±2 Years"

    var id: String { rawValue }

    var localizedTitle: LocalizedStringKey {
        LocalizedStringKey(rawValue)
    }

    func localizedTitle(locale: Locale) -> String {
        switch self {
        case .sixMonths:
            return String(localizedResource: "±6 Months", locale: locale)
        case .oneYear:
            return String(localizedResource: "±1 Year", locale: locale)
        case .twoYears:
            return String(localizedResource: "±2 Years", locale: locale)
        }
    }

    func dateRange(around referenceDate: Date = .now, calendar: Calendar = .current) -> (start: Date, end: Date) {
        let monthsOffset: Int
        switch self {
        case .sixMonths: monthsOffset = 6
        case .oneYear: monthsOffset = 12
        case .twoYears: monthsOffset = 24
        }

        let start = calendar.date(byAdding: .month, value: -monthsOffset, to: referenceDate) ?? referenceDate
        let end = calendar.date(byAdding: .month, value: monthsOffset, to: referenceDate) ?? referenceDate
        return (start, end)
    }
}

@MainActor
@Observable
final class CalendarService: CalendarServicing {
    private let eventStore = EKEventStore()
    private let userDefaults: UserDefaults
    private let disabledCalendarsKey = "disabledCalendarIdentifiers"
    @ObservationIgnored private nonisolated(unsafe) var storeChangedObserver: NSObjectProtocol?

    private(set) var authorizationStatus: EKAuthorizationStatus
    private(set) var storeChangeToken = UUID()
    private(set) var disabledCalendarIdentifiers: Set<String>

    var onStoreChanged: (@MainActor () -> Void)?

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        let savedDisabled = userDefaults.stringArray(forKey: disabledCalendarsKey) ?? []
        self.disabledCalendarIdentifiers = Set(savedDisabled)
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
        let updatedStatus = EKEventStore.authorizationStatus(for: .event)
        if updatedStatus != authorizationStatus {
            authorizationStatus = updatedStatus
            storeChangeToken = UUID()
        }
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

    // MARK: - Calendars & Filtering

    private var allEKCalendars: [EKCalendar] {
        guard hasReadAccess else { return [] }
        return eventStore
            .calendars(for: .event)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    private var enabledEKCalendars: [EKCalendar] {
        allEKCalendars.filter { !disabledCalendarIdentifiers.contains($0.calendarIdentifier) }
    }

    var allCalendars: [CalendarItem] {
        allEKCalendars.map { CalendarItem(ekCalendar: $0) }
    }

    var defaultCalendar: CalendarItem? {
        guard hasReadAccess else { return nil }
        if let defaultEKCalendar = eventStore.defaultCalendarForNewEvents,
           defaultEKCalendar.allowsContentModifications {
            return CalendarItem(ekCalendar: defaultEKCalendar)
        }
        return writableCalendars.first
    }

    func setCalendar(_ calendarIdentifier: String, enabled: Bool) {
        if enabled {
            disabledCalendarIdentifiers.remove(calendarIdentifier)
        } else {
            disabledCalendarIdentifiers.insert(calendarIdentifier)
        }
        persistDisabledCalendars()
        storeChangeToken = UUID()
        onStoreChanged?()
    }

    func setAllCalendars(enabled: Bool) {
        if enabled {
            disabledCalendarIdentifiers.removeAll()
        } else {
            disabledCalendarIdentifiers = Set(allCalendars.map(\.id))
        }
        persistDisabledCalendars()
        storeChangeToken = UUID()
        onStoreChanged?()
    }

    private func persistDisabledCalendars() {
        userDefaults.set(Array(disabledCalendarIdentifiers).sorted(), forKey: disabledCalendarsKey)
    }

    // MARK: - Fetching & Search

    func fetchEvents(from startDate: Date, to endDate: Date) -> [CalendarEvent] {
        guard hasReadAccess, startDate < endDate else {
            return []
        }

        let activeCalendars = enabledEKCalendars
        guard !activeCalendars.isEmpty else {
            return []
        }

        let chunks = CalendarDateHelper.dateRangeChunks(from: startDate, to: endDate, maxYears: 3)
        var results: [CalendarEvent] = []
        var seenIDs: Set<String> = []

        for chunk in chunks {
            let predicate = eventStore.predicateForEvents(
                withStart: chunk.start,
                end: chunk.end,
                calendars: activeCalendars
            )
            for ekEvent in eventStore.events(matching: predicate) {
                let mapped = CalendarEvent(ekEvent: ekEvent)
                if seenIDs.insert(mapped.id).inserted {
                    results.append(mapped)
                }
            }
        }

        return results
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
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        let targetCalendar = try resolveWritableTargetCalendar(identifier: calendarIdentifier, fallback: nil)
        let ekEvent = EKEvent(eventStore: eventStore)
        apply(
            title: title,
            startDate: startDate,
            endDate: endDate,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            targetCalendar: targetCalendar,
            reminder: reminder,
            recurrence: recurrence,
            originalEvent: nil,
            span: .futureEvents,
            calendar: calendar,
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
        reminder: EventReminder,
        recurrence: EventRecurrence = .never,
        span: EKSpan,
        calendar: Calendar = .current
    ) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        guard let ekEvent = resolveEKEvent(for: originalEvent) else {
            throw CalendarServiceError.eventNotFound
        }

        guard ekEvent.calendar?.allowsContentModifications != false else {
            throw CalendarServiceError.readOnlyCalendar
        }

        let targetCalendar = try resolveWritableTargetCalendar(
            identifier: calendarIdentifier,
            fallback: ekEvent.calendar
        )

        apply(
            title: title,
            startDate: startDate,
            endDate: endDate,
            isAllDay: isAllDay,
            location: location,
            notes: notes,
            targetCalendar: targetCalendar,
            reminder: reminder,
            recurrence: recurrence,
            originalEvent: originalEvent,
            span: span,
            calendar: calendar,
            to: ekEvent
        )

        try eventStore.save(ekEvent, span: span, commit: true)
    }

    func deleteEvent(_ event: CalendarEvent, span: EKSpan = .thisEvent) throws {
        guard hasReadAccess else {
            throw CalendarServiceError.accessDenied
        }

        guard let ekEvent = resolveEKEvent(for: event) else {
            throw CalendarServiceError.eventNotFound
        }

        guard ekEvent.calendar?.allowsContentModifications != false else {
            throw CalendarServiceError.readOnlyCalendar
        }

        try eventStore.remove(ekEvent, span: span, commit: true)
    }

    // MARK: - Private Helpers

    private func resolveWritableTargetCalendar(
        identifier: String?,
        fallback: EKCalendar?
    ) throws -> EKCalendar {
        if let identifier,
           let selectedCalendar = eventStore.calendar(withIdentifier: identifier) {
            guard selectedCalendar.allowsContentModifications else {
                throw CalendarServiceError.readOnlyCalendar
            }
            return selectedCalendar
        }

        if let fallback {
            guard fallback.allowsContentModifications else {
                throw CalendarServiceError.readOnlyCalendar
            }
            return fallback
        }

        if let defaultCalendar = eventStore.defaultCalendarForNewEvents,
           defaultCalendar.allowsContentModifications {
            return defaultCalendar
        }

        if let firstWritable = allEKCalendars.first(where: \.allowsContentModifications) {
            return firstWritable
        }

        throw CalendarServiceError.readOnlyCalendar
    }

    private func apply(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        targetCalendar: EKCalendar,
        reminder: EventReminder,
        recurrence: EventRecurrence,
        originalEvent: CalendarEvent?,
        span: EKSpan,
        calendar: Calendar,
        to ekEvent: EKEvent
    ) {
        ekEvent.title = title
        ekEvent.startDate = startDate
        ekEvent.endDate = max(startDate, endDate)
        ekEvent.isAllDay = isAllDay
        ekEvent.location = location
        ekEvent.notes = notes
        ekEvent.calendar = targetCalendar

        // Preserve existing alarms (such as secondary or location-based alarms) when reminder is unchanged.
        let shouldUpdateAlarms = originalEvent == nil || reminder != originalEvent?.reminder
        if shouldUpdateAlarms {
            if let alarm = reminder.makeEKAlarm() {
                ekEvent.alarms = [alarm]
            } else {
                ekEvent.alarms = nil
            }
        }

        // Never overwrite recurrence rules when editing a single occurrence of an existing series.
        let isSingleOccurrenceEdit = (originalEvent?.isRecurring == true) && span == .thisEvent
        let shouldUpdateRecurrence = !isSingleOccurrenceEdit && (originalEvent == nil || recurrence != originalEvent?.recurrence)
        if shouldUpdateRecurrence {
            switch recurrence {
            case .unsupportedExisting:
                break
            case .never:
                ekEvent.recurrenceRules = nil
            default:
                if let rule = recurrence.makeEKRecurrenceRule(calendar: calendar) {
                    ekEvent.recurrenceRules = [rule]
                }
            }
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
    case readOnlyCalendar

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Calendar access is required to save or modify events."
        case .eventNotFound:
            return "The selected event could not be found in Calendar."
        case .readOnlyCalendar:
            return "Events on read-only calendars cannot be modified or deleted."
        }
    }
}
