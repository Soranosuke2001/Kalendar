//
//  CalendarViewModel.swift
//  Kalendar
//

import EventKit
import Observation
import SwiftUI

struct CalendarDay: Identifiable, Hashable {
    let date: Date
    let isCurrentMonth: Bool

    var id: Date { date }
}

struct TimelineEventLayout: Identifiable, Hashable {
    let event: CalendarEvent
    let clampedStartDate: Date
    let clampedEndDate: Date
    let columnIndex: Int
    let columnCount: Int

    var id: String { event.id }
}

struct SearchResultSection: Identifiable {
    let date: Date
    let events: [CalendarEvent]

    var id: Date { date }
}

@Observable
final class CalendarViewModel {
    var displayMode: CalendarDisplayMode = .month {
        didSet {
            guard oldValue != displayMode else { return }
            if displayMode == .month,
               let monthStart = calendar.dateInterval(of: .month, for: selectedDate)?.start {
                displayedMonth = monthStart
            }
            loadEventsForVisibleRange()
        }
    }

    var displayedMonth: Date
    var selectedDate: Date
    var events: [CalendarEvent] = []
    var isShowingAddEvent = false
    var isShowingSearch = false
    var isShowingCalendarFilter = false
    var isShowingSettings = false
    var editingEvent: CalendarEvent?
    var pendingDetailEventAfterSearch: CalendarEvent?
    var errorMessage: String?

    private let baseCalendar: Calendar
    let calendarService: CalendarService
    let settings: AppSettings

    var calendar: Calendar {
        settings.weekStart.configuredCalendar(from: baseCalendar)
    }

    @ObservationIgnored private let isPreviewMode: Bool

    init(
        referenceDate: Date = .now,
        calendar: Calendar = .current,
        calendarService: CalendarService = CalendarService(),
        settings: AppSettings? = nil,
        previewEvents: [CalendarEvent]? = nil
    ) {
        let resolvedSettings = settings ?? (previewEvents != nil ? AppSettings(inMemory: true) : AppSettings())
        self.baseCalendar = calendar
        self.calendarService = calendarService
        self.settings = resolvedSettings
        self.isPreviewMode = previewEvents != nil
        self.displayMode = resolvedSettings.defaultLaunchView

        let effectiveCalendar = resolvedSettings.weekStart.configuredCalendar(from: calendar)
        let today = effectiveCalendar.startOfDay(for: referenceDate)
        self.selectedDate = today
        self.displayedMonth = effectiveCalendar.dateInterval(of: .month, for: today)?.start ?? today

        if let previewEvents {
            self.events = previewEvents
        }

        self.calendarService.onStoreChanged = { [weak self] in
            self?.loadEventsForVisibleRange()
        }
    }

    // MARK: - Authorization & Loading

    var authorizationStatus: EKAuthorizationStatus {
        calendarService.authorizationStatus
    }

    var hasCalendarAccess: Bool {
        isPreviewMode || calendarService.hasReadAccess
    }

    func requestAccessAndLoad() async {
        guard !isPreviewMode else { return }
        let granted = await calendarService.requestAccess()
        if granted {
            loadEventsForVisibleRange()
        } else {
            events = []
        }
    }

    func loadEventsForVisibleRange() {
        guard !isPreviewMode else { return }
        guard calendarService.hasReadAccess else {
            events = []
            return
        }

        let range = visibleDateRange
        events = calendarService.fetchEvents(from: range.start, to: range.end)
    }

    var visibleDateRange: (start: Date, end: Date) {
        switch displayMode {
        case .month:
            let gridDays = daysInMonthGrid
            if let first = gridDays.first?.date,
               let last = gridDays.last?.date,
               let endExclusive = calendar.date(byAdding: .day, value: 1, to: last) {
                return (first, endExclusive)
            }
            let fallbackStart = calendar.dateInterval(of: .month, for: displayedMonth)?.start ?? displayedMonth
            let fallbackEnd = calendar.dateInterval(of: .month, for: displayedMonth)?.end ?? fallbackStart
            return (fallbackStart, fallbackEnd)

        case .week:
            if let weekInterval = calendar.dateInterval(of: .weekOfYear, for: selectedDate) {
                return (weekInterval.start, weekInterval.end)
            }
            let start = calendar.startOfDay(for: selectedDate)
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
            return (start, end)

        case .day:
            let start = calendar.startOfDay(for: selectedDate)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
            return (start, end)
        }
    }

    // MARK: - Formatting

    var headerTitle: String {
        switch displayMode {
        case .month:
            return displayedMonth.formatted(.dateTime.month(.wide).year())
        case .week:
            return weekRangeTitle
        case .day:
            return selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())
        }
    }

    var selectedDateTitle: String {
        selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let firstWeekdayIndex = calendar.firstWeekday - 1
        return Array(symbols[firstWeekdayIndex...]) + Array(symbols[..<firstWeekdayIndex])
    }

    private var weekRangeTitle: String {
        let weekDays = daysInSelectedWeek
        guard let first = weekDays.first, let last = weekDays.last else {
            return selectedDate.formatted(.dateTime.month(.wide).year())
        }

        if calendar.isDate(first, equalTo: last, toGranularity: .month) {
            return first.formatted(.dateTime.month(.wide).year())
        } else if calendar.isDate(first, equalTo: last, toGranularity: .year) {
            let startMonth = first.formatted(.dateTime.month(.abbreviated))
            let endMonthYear = last.formatted(.dateTime.month(.abbreviated).year())
            return "\(startMonth) – \(endMonthYear)"
        } else {
            let startText = first.formatted(.dateTime.month(.abbreviated).year())
            let endText = last.formatted(.dateTime.month(.abbreviated).year())
            return "\(startText) – \(endText)"
        }
    }

    // MARK: - Date Collections

    var daysInMonthGrid: [CalendarDay] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: displayedMonth),
            let monthFirstWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start),
            let lastDayOfMonth = calendar.date(byAdding: .day, value: -1, to: monthInterval.end),
            let monthLastWeek = calendar.dateInterval(of: .weekOfMonth, for: lastDayOfMonth)
        else {
            return []
        }

        var days: [CalendarDay] = []
        var current = monthFirstWeek.start

        while current < monthLastWeek.end {
            let isCurrentMonth = calendar.isDate(current, equalTo: displayedMonth, toGranularity: .month)
            days.append(CalendarDay(date: current, isCurrentMonth: isCurrentMonth))
            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else { break }
            current = next
        }

        return days
    }

    var daysInSelectedWeek: [Date] {
        guard let weekInterval = calendar.dateInterval(of: .weekOfYear, for: selectedDate) else {
            return [selectedDate]
        }

        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: weekInterval.start)
        }
    }

    // MARK: - Event Queries

    var selectedDayEvents: [CalendarEvent] {
        events(for: selectedDate)
    }

    var selectedDayAllDayEvents: [CalendarEvent] {
        allDayEvents(for: selectedDate)
    }

    var selectedDayTimedLayouts: [TimelineEventLayout] {
        timelineLayout(for: selectedDate)
    }

    var isSelectedDateToday: Bool {
        calendar.isDateInToday(selectedDate)
    }

    var isOnTodayForCurrentMode: Bool {
        switch displayMode {
        case .month:
            return isSelectedDateToday && calendar.isDate(displayedMonth, equalTo: .now, toGranularity: .month)
        case .week, .day:
            return isSelectedDateToday
        }
    }

    func events(for date: Date) -> [CalendarEvent] {
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            return []
        }

        return events
            .filter { event in
                if event.isAllDay {
                    return event.startDate < dayEnd && event.endDate >= dayStart
                }
                if event.startDate == event.endDate {
                    return calendar.isDate(event.startDate, inSameDayAs: date)
                }
                return event.startDate < dayEnd && event.endDate > dayStart
            }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay {
                    return lhs.isAllDay
                }
                if lhs.startDate != rhs.startDate {
                    return lhs.startDate < rhs.startDate
                }
                return lhs.endDate > rhs.endDate
            }
    }

    func allDayEvents(for date: Date) -> [CalendarEvent] {
        events(for: date).filter(\.isAllDay)
    }

    func eventColors(for date: Date) -> [Color] {
        let dayEvents = events(for: date)
        var colors: [Color] = []

        for event in dayEvents {
            if !colors.contains(event.calendarColor) {
                colors.append(event.calendarColor)
                if colors.count == 3 {
                    break
                }
            }
        }

        return colors
    }

    func timelineLayout(for date: Date) -> [TimelineEventLayout] {
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            return []
        }

        struct ClampedEvent {
            let event: CalendarEvent
            let start: Date
            let end: Date
        }

        let timedEvents: [ClampedEvent] = events(for: date)
            .filter { !$0.isAllDay }
            .map { event in
                let clampedStart = max(event.startDate, dayStart)
                let rawEnd = min(event.endDate, dayEnd)
                let clampedEnd = max(rawEnd, clampedStart.addingTimeInterval(15 * 60))
                return ClampedEvent(event: event, start: clampedStart, end: min(clampedEnd, dayEnd))
            }
            .sorted { lhs, rhs in
                if lhs.start != rhs.start {
                    return lhs.start < rhs.start
                }
                return lhs.end > rhs.end
            }

        guard !timedEvents.isEmpty else { return [] }

        // Group overlapping events into connected clusters via sweep line.
        var clusters: [[ClampedEvent]] = []
        var currentCluster: [ClampedEvent] = []
        var clusterEnd: Date = .distantPast

        for item in timedEvents {
            if currentCluster.isEmpty {
                currentCluster = [item]
                clusterEnd = item.end
            } else if item.start < clusterEnd {
                currentCluster.append(item)
                clusterEnd = max(clusterEnd, item.end)
            } else {
                clusters.append(currentCluster)
                currentCluster = [item]
                clusterEnd = item.end
            }
        }
        if !currentCluster.isEmpty {
            clusters.append(currentCluster)
        }

        // Assign non-overlapping columns within each cluster.
        var layouts: [TimelineEventLayout] = []
        for cluster in clusters {
            var columnEndDates: [Date] = []
            var placed: [(item: ClampedEvent, column: Int)] = []

            for item in cluster {
                if let reusableColumn = columnEndDates.firstIndex(where: { $0 <= item.start }) {
                    columnEndDates[reusableColumn] = item.end
                    placed.append((item, reusableColumn))
                } else {
                    let newColumn = columnEndDates.count
                    columnEndDates.append(item.end)
                    placed.append((item, newColumn))
                }
            }

            let totalColumns = max(columnEndDates.count, 1)
            for entry in placed {
                layouts.append(
                    TimelineEventLayout(
                        event: entry.item.event,
                        clampedStartDate: entry.item.start,
                        clampedEndDate: entry.item.end,
                        columnIndex: entry.column,
                        columnCount: totalColumns
                    )
                )
            }
        }

        return layouts
    }

    func isToday(_ date: Date) -> Bool {
        calendar.isDateInToday(date)
    }

    func isSelected(_ date: Date) -> Bool {
        calendar.isDate(date, inSameDayAs: selectedDate)
    }

    func dayNumber(for date: Date) -> String {
        String(calendar.component(.day, from: date))
    }

    func shortWeekday(for date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated))
    }

    // MARK: - Navigation Actions

    func selectDate(_ date: Date) {
        let normalized = calendar.startOfDay(for: date)
        let previousSelected = selectedDate
        selectedDate = normalized

        if !calendar.isDate(normalized, equalTo: displayedMonth, toGranularity: .month),
           let newMonth = calendar.dateInterval(of: .month, for: normalized)?.start {
            displayedMonth = newMonth
        }

        switch displayMode {
        case .month:
            if !calendar.isDate(previousSelected, equalTo: normalized, toGranularity: .month) {
                loadEventsForVisibleRange()
            }
        case .week:
            if !calendar.isDate(previousSelected, equalTo: normalized, toGranularity: .weekOfYear) {
                loadEventsForVisibleRange()
            }
        case .day:
            if !calendar.isDate(previousSelected, inSameDayAs: normalized) {
                loadEventsForVisibleRange()
            }
        }
    }

    func goToPrevious() {
        switch displayMode {
        case .month:
            shiftMonth(by: -1)
        case .week:
            shiftSelectedDate(by: -7)
        case .day:
            shiftSelectedDate(by: -1)
        }
    }

    func goToNext() {
        switch displayMode {
        case .month:
            shiftMonth(by: 1)
        case .week:
            shiftSelectedDate(by: 7)
        case .day:
            shiftSelectedDate(by: 1)
        }
    }

    func goToToday() {
        let today = calendar.startOfDay(for: .now)
        selectedDate = today
        if let currentMonth = calendar.dateInterval(of: .month, for: today)?.start {
            displayedMonth = currentMonth
        }
        loadEventsForVisibleRange()
    }

    // MARK: - Search & Filtering

    func groupedSearchResults(
        query: String,
        window: EventSearchWindow = .oneYear
    ) -> [SearchResultSection] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let matches: [CalendarEvent]
        if isPreviewMode {
            matches = events.filter { event in
                event.title.localizedCaseInsensitiveContains(trimmed)
                    || (event.location?.localizedCaseInsensitiveContains(trimmed) ?? false)
                    || (event.notes?.localizedCaseInsensitiveContains(trimmed) ?? false)
            }
        } else {
            let range = window.dateRange(around: .now, calendar: calendar)
            matches = calendarService.searchEvents(matching: trimmed, from: range.start, to: range.end)
        }

        let grouped = Dictionary(grouping: matches) { event in
            calendar.startOfDay(for: event.startDate)
        }

        return grouped
            .map { day, dayEvents in
                let sorted = dayEvents.sorted { lhs, rhs in
                    if lhs.isAllDay != rhs.isAllDay {
                        return lhs.isAllDay
                    }
                    return lhs.startDate < rhs.startDate
                }
                return SearchResultSection(date: day, events: sorted)
            }
            .sorted { $0.date < $1.date }
    }

    func navigateToSearchResult(_ event: CalendarEvent) {
        let targetDay = calendar.startOfDay(for: event.startDate)
        selectedDate = targetDay
        if let monthStart = calendar.dateInterval(of: .month, for: targetDay)?.start {
            displayedMonth = monthStart
        }
        loadEventsForVisibleRange()
        pendingDetailEventAfterSearch = event
        isShowingSearch = false
    }

    func presentPendingSearchEventIfNeeded() {
        guard let event = pendingDetailEventAfterSearch else { return }
        pendingDetailEventAfterSearch = nil
        editingEvent = event
    }

    // MARK: - Event Mutations

    func createEvent(
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        location: String?,
        notes: String?,
        calendarIdentifier: String?,
        reminder: EventReminder,
        recurrence: EventRecurrence = .never
    ) {
        if isPreviewMode {
            let previewEvent = CalendarEvent(
                title: title,
                startDate: startDate,
                endDate: endDate,
                isAllDay: isAllDay,
                location: location,
                notes: notes,
                calendarIdentifier: calendarIdentifier,
                reminder: reminder,
                recurrence: recurrence
            )
            events.append(previewEvent)
            selectDate(startDate)
            return
        }

        do {
            try calendarService.saveEvent(
                title: title,
                startDate: startDate,
                endDate: endDate,
                isAllDay: isAllDay,
                location: location,
                notes: notes,
                calendarIdentifier: calendarIdentifier,
                reminder: reminder,
                recurrence: recurrence,
                calendar: calendar
            )
            selectDate(startDate)
            loadEventsForVisibleRange()
        } catch {
            errorMessage = error.localizedDescription
        }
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
        span: EKSpan
    ) {
        if isPreviewMode {
            if let index = events.firstIndex(where: { $0.id == originalEvent.id }) {
                events[index] = CalendarEvent(
                    id: originalEvent.id,
                    eventIdentifier: originalEvent.eventIdentifier,
                    title: title,
                    startDate: startDate,
                    endDate: endDate,
                    isAllDay: isAllDay,
                    location: location,
                    notes: notes,
                    calendarIdentifier: calendarIdentifier,
                    calendarTitle: originalEvent.calendarTitle,
                    calendarColor: originalEvent.calendarColor,
                    reminder: reminder,
                    recurrence: recurrence
                )
            }
            selectDate(startDate)
            return
        }

        do {
            try calendarService.updateEvent(
                originalEvent: originalEvent,
                title: title,
                startDate: startDate,
                endDate: endDate,
                isAllDay: isAllDay,
                location: location,
                notes: notes,
                calendarIdentifier: calendarIdentifier,
                reminder: reminder,
                recurrence: recurrence,
                span: span,
                calendar: calendar
            )
            selectDate(startDate)
            loadEventsForVisibleRange()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteSelectedDayEvents(at offsets: IndexSet) {
        let dayEvents = selectedDayEvents

        if isPreviewMode {
            let idsToDelete = Set(offsets.map { dayEvents[$0].id })
            events.removeAll { idsToDelete.contains($0.id) }
            return
        }

        for index in offsets {
            do {
                try calendarService.deleteEvent(dayEvents[index])
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        loadEventsForVisibleRange()
    }

    // MARK: - Private Helpers

    private func shiftMonth(by value: Int) {
        guard let nextMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth),
              let monthStart = calendar.dateInterval(of: .month, for: nextMonth)?.start else {
            return
        }
        displayedMonth = monthStart
        loadEventsForVisibleRange()
    }

    private func shiftSelectedDate(by days: Int) {
        guard let target = calendar.date(byAdding: .day, value: days, to: selectedDate) else {
            return
        }
        selectedDate = calendar.startOfDay(for: target)
        if let newMonth = calendar.dateInterval(of: .month, for: selectedDate)?.start {
            displayedMonth = newMonth
        }
        loadEventsForVisibleRange()
    }
}
