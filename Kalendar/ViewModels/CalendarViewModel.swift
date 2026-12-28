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

@MainActor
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
    var scrollToDisplayedMonthTrigger = 0
    var events: [CalendarEvent] = [] {
        didSet {
            rebuildEventIndex()
        }
    }
    var isShowingAddEvent = false
    var isShowingSearch = false
    var isShowingCalendarFilter = false
    var isShowingSettings = false
    var editingEvent: CalendarEvent?
    var pendingDetailEventAfterSearch: CalendarEvent?
    var errorMessage: String?

    private let baseCalendar: Calendar
    private let liveCalendarService: any CalendarServicing
    @ObservationIgnored private var _mockCalendarService: MockCalendarService?
    @ObservationIgnored private let initialReferenceDate: Date
    @ObservationIgnored private var isPerformingMutation = false
    @ObservationIgnored private var eventsByDay: [Date: [CalendarEvent]] = [:]
    let settings: AppSettings

    var calendar: Calendar {
        settings.weekStart.configuredCalendar(from: baseCalendar)
    }

    @ObservationIgnored private let isPreviewMode: Bool

    var isSampleDataModeActive: Bool {
        #if DEBUG
        return !isPreviewMode && settings.useSampleData
        #else
        return false
        #endif
    }

    private var mockCalendarService: MockCalendarService {
        if let existing = _mockCalendarService {
            return existing
        }
        let created = MockCalendarService(
            referenceDate: initialReferenceDate,
            calendar: baseCalendar
        )
        created.onStoreChanged = { [weak self] in
            self?.handleStoreChanged()
        }
        _mockCalendarService = created
        return created
    }

    var calendarService: any CalendarServicing {
        if isPreviewMode || isSampleDataModeActive {
            return mockCalendarService
        }
        return liveCalendarService
    }

    init(
        referenceDate: Date = .now,
        calendar: Calendar = .current,
        calendarService: (any CalendarServicing)? = nil,
        mockCalendarService: MockCalendarService? = nil,
        settings: AppSettings? = nil,
        previewEvents: [CalendarEvent]? = nil
    ) {
        let resolvedSettings = settings ?? (previewEvents != nil ? AppSettings(inMemory: true) : AppSettings())
        let isPreview = previewEvents != nil
        let initialMock: MockCalendarService?
        if let mockCalendarService {
            initialMock = mockCalendarService
        } else if isPreview {
            initialMock = MockCalendarService(
                events: previewEvents,
                referenceDate: referenceDate,
                calendar: calendar
            )
        } else {
            initialMock = nil
        }

        let resolvedLive: any CalendarServicing = calendarService ?? initialMock ?? CalendarService()

        self.baseCalendar = calendar
        self.initialReferenceDate = referenceDate
        self.liveCalendarService = resolvedLive
        self._mockCalendarService = initialMock
        self.settings = resolvedSettings
        self.isPreviewMode = isPreview
        self.displayMode = resolvedSettings.defaultLaunchView

        let effectiveCalendar = resolvedSettings.weekStart.configuredCalendar(from: calendar)
        let today = effectiveCalendar.startOfDay(for: referenceDate)
        self.selectedDate = today
        self.displayedMonth = effectiveCalendar.dateInterval(of: .month, for: today)?.start ?? today

        self.liveCalendarService.onStoreChanged = { [weak self] in
            self?.handleStoreChanged()
        }
        self._mockCalendarService?.onStoreChanged = { [weak self] in
            self?.handleStoreChanged()
        }

        if isPreviewMode || isSampleDataModeActive || liveCalendarService.hasReadAccess {
            loadEventsForVisibleRange()
        }
    }

    // MARK: - Authorization & Loading

    var authorizationStatus: EKAuthorizationStatus {
        calendarService.authorizationStatus
    }

    var hasCalendarAccess: Bool {
        calendarService.hasReadAccess
    }

    var canRequestCalendarAccess: Bool {
        authorizationStatus == .notDetermined
    }

    func requestAccessAndLoad() async {
        let granted = await calendarService.requestAccess()
        if granted {
            loadEventsForVisibleRange()
        } else {
            events = []
        }
    }

    func loadEventsForVisibleRange() {
        guard calendarService.hasReadAccess else {
            events = []
            return
        }

        let range = visibleDateRange
        events = calendarService.fetchEvents(from: range.start, to: range.end)
    }

    func resetSampleData() {
        mockCalendarService.resetToSampleData()
        loadEventsForVisibleRange()
    }

    var visibleDateRange: (start: Date, end: Date) {
        switch displayMode {
        case .month:
            let previousMonth = calendar.date(byAdding: .month, value: -1, to: displayedMonth) ?? displayedMonth
            let nextMonth = calendar.date(byAdding: .month, value: 1, to: displayedMonth) ?? displayedMonth
            let previousGrid = daysInMonthGrid(for: previousMonth)
            let nextGrid = daysInMonthGrid(for: nextMonth)
            if let first = previousGrid.first?.date,
               let last = nextGrid.last?.date,
               let endExclusive = calendar.date(byAdding: .day, value: 1, to: last) {
                return (first, endExclusive)
            }
            let fallbackStart = calendar.dateInterval(of: .month, for: previousMonth)?.start ?? displayedMonth
            let fallbackEnd = calendar.dateInterval(of: .month, for: nextMonth)?.end ?? fallbackStart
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

    var activeHeaderDate: Date {
        switch displayMode {
        case .month:
            return displayedMonth
        case .week, .day:
            return selectedDate
        }
    }

    var displayedMonthNumber: Int {
        calendar.component(.month, from: activeHeaderDate)
    }

    var displayedYear: Int {
        calendar.component(.year, from: activeHeaderDate)
    }

    var monthNames: [String] {
        calendar.standaloneMonthSymbols
    }

    func selectableYears(radius: Int = 50) -> [Int] {
        let center = displayedYear
        let lower = max(1, center - radius)
        let upper = center + radius
        return Array(lower...upper)
    }

    var headerMonthLabel: String {
        switch displayMode {
        case .month:
            return displayedMonth.formatted(calendarFormatStyle.month(.wide))
        case .week:
            let weekDays = daysInSelectedWeek
            guard let first = weekDays.first, let last = weekDays.last else {
                return selectedDate.formatted(calendarFormatStyle.month(.wide))
            }
            if calendar.isDate(first, equalTo: last, toGranularity: .month) {
                return first.formatted(calendarFormatStyle.month(.wide))
            }
            let startMonth = first.formatted(calendarFormatStyle.month(.abbreviated))
            let endMonth = last.formatted(calendarFormatStyle.month(.abbreviated))
            return "\(startMonth) – \(endMonth)"
        case .day:
            return selectedDate.formatted(calendarFormatStyle.month(.abbreviated))
        }
    }

    var headerYearLabel: String {
        switch displayMode {
        case .month, .day:
            return String(displayedYear)
        case .week:
            let weekDays = daysInSelectedWeek
            guard let first = weekDays.first, let last = weekDays.last else {
                return String(displayedYear)
            }
            if calendar.isDate(first, equalTo: last, toGranularity: .year) {
                return String(calendar.component(.year, from: first))
            }
            let startYear = calendar.component(.year, from: first)
            let endYear = calendar.component(.year, from: last)
            return "\(startYear) – \(endYear)"
        }
    }

    var dayHeaderWeekdayLabel: String {
        selectedDate.formatted(calendarFormatStyle.weekday(.wide))
    }

    var dayHeaderDayLabel: String {
        String(calendar.component(.day, from: selectedDate))
    }

    var selectedDateTitle: String {
        selectedDate.formatted(calendarFormatStyle.weekday(.wide).month(.abbreviated).day())
    }

    var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let firstWeekdayIndex = calendar.firstWeekday - 1
        return Array(symbols[firstWeekdayIndex...]) + Array(symbols[..<firstWeekdayIndex])
    }

    // MARK: - Date Collections

    func daysInMonthGrid(for month: Date) -> [CalendarDay] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: month),
            let monthFirstWeek = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start),
            let lastDayOfMonth = calendar.date(byAdding: .day, value: -1, to: monthInterval.end),
            let monthLastWeek = calendar.dateInterval(of: .weekOfMonth, for: lastDayOfMonth)
        else {
            return []
        }

        var days: [CalendarDay] = []
        var current = monthFirstWeek.start

        while current < monthLastWeek.end {
            let isCurrentMonth = calendar.isDate(current, equalTo: month, toGranularity: .month)
            days.append(CalendarDay(date: current, isCurrentMonth: isCurrentMonth))
            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else { break }
            current = next
        }

        return days
    }

    func monthWindow(centeredOn anchor: Date, radius: Int = 24) -> [Date] {
        guard let anchorStart = calendar.dateInterval(of: .month, for: anchor)?.start else {
            return [anchor]
        }
        return (-radius...radius).compactMap { offset in
            guard let shifted = calendar.date(byAdding: .month, value: offset, to: anchorStart) else {
                return nil
            }
            return calendar.dateInterval(of: .month, for: shifted)?.start
        }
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

    func canModifyEvent(_ event: CalendarEvent) -> Bool {
        guard hasCalendarAccess else { return false }
        guard let calendarID = event.calendarIdentifier else { return true }
        if let matched = calendarService.allCalendars.first(where: { $0.id == calendarID }) {
            return matched.allowsContentModifications
        }
        return true
    }

    func events(for date: Date) -> [CalendarEvent] {
        eventsByDay[calendar.startOfDay(for: date)] ?? []
    }

    func allDayEvents(for date: Date) -> [CalendarEvent] {
        events(for: date).filter(\.isAllDay)
    }

    func eventColors(for date: Date) -> [Color] {
        let dayEvents = events(for: date)
        let theme = settings.theme
        var colors: [Color] = []

        for event in dayEvents {
            let color = theme.resolvedEventColor(for: event)
            if !colors.contains(color) {
                colors.append(color)
                if colors.count == 3 {
                    break
                }
            }
        }

        return colors
    }

    func isHoliday(_ date: Date) -> Bool {
        events(for: date).contains(where: \.isHoliday)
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
        date.formatted(calendarFormatStyle.weekday(.abbreviated))
    }

    // MARK: - Navigation Actions

    func selectDate(_ date: Date) {
        selectDate(date, reloadIfNeeded: true)
    }

    private func selectDate(_ date: Date, reloadIfNeeded: Bool) {
        let normalized = calendar.startOfDay(for: date)
        let previousSelected = selectedDate
        let previousDisplayedMonth = displayedMonth
        selectedDate = normalized

        if !calendar.isDate(normalized, equalTo: displayedMonth, toGranularity: .month),
           let newMonth = calendar.dateInterval(of: .month, for: normalized)?.start {
            displayedMonth = newMonth
        }

        guard reloadIfNeeded else { return }

        switch displayMode {
        case .month:
            if !calendar.isDate(previousDisplayedMonth, equalTo: displayedMonth, toGranularity: .month) {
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
        scrollToDisplayedMonthTrigger += 1
        loadEventsForVisibleRange()
    }

    func setDisplayedMonth(_ month: Date) {
        guard let monthStart = calendar.dateInterval(of: .month, for: month)?.start else {
            return
        }
        guard !calendar.isDate(monthStart, equalTo: displayedMonth, toGranularity: .month) else {
            return
        }
        displayedMonth = monthStart
        loadEventsForVisibleRange()
    }

    func selectMonth(_ month: Int) {
        guard (1...12).contains(month) else { return }
        jumpTo(month: month, year: displayedYear)
    }

    func selectYear(_ year: Int) {
        guard year >= 1 else { return }
        jumpTo(month: displayedMonthNumber, year: year)
    }

    private func jumpTo(month: Int, year: Int) {
        guard let rawMonthStart = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let targetMonthStart = calendar.dateInterval(of: .month, for: rawMonthStart)?.start else {
            return
        }

        switch displayMode {
        case .month:
            setDisplayedMonth(targetMonthStart)
            scrollToDisplayedMonthTrigger += 1

        case .week, .day:
            let currentDay = calendar.component(.day, from: selectedDate)
            let daysInTargetMonth = calendar.range(of: .day, in: .month, for: targetMonthStart)?.count ?? 28
            let clampedDay = min(currentDay, daysInTargetMonth)
            guard let targetDate = calendar.date(from: DateComponents(year: year, month: month, day: clampedDay)) else {
                return
            }
            let normalized = calendar.startOfDay(for: targetDate)
            selectedDate = normalized
            displayedMonth = targetMonthStart
            scrollToDisplayedMonthTrigger += 1
            loadEventsForVisibleRange()
        }
    }

    // MARK: - Search & Filtering

    func groupedSearchResults(
        query: String,
        window: EventSearchWindow = .oneYear,
        referenceDate: Date = .now
    ) -> [SearchResultSection] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let range = window.dateRange(around: referenceDate, calendar: calendar)
        let matches = calendarService.searchEvents(matching: trimmed, from: range.start, to: range.end)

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
        scrollToDisplayedMonthTrigger += 1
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
        performMutation(selectAfter: startDate) {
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
        guard canModifyEvent(originalEvent) else {
            errorMessage = CalendarServiceError.readOnlyCalendar.errorDescription
            return
        }

        performMutation(selectAfter: startDate) {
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
        }
    }

    func deleteEvent(_ event: CalendarEvent, span: EKSpan = .thisEvent) {
        guard canModifyEvent(event) else {
            errorMessage = CalendarServiceError.readOnlyCalendar.errorDescription
            return
        }

        performMutation {
            try calendarService.deleteEvent(event, span: span)
        }
    }

    func deleteSelectedDayEvents(at offsets: IndexSet) {
        let dayEvents = selectedDayEvents
        let targets = offsets.compactMap { index -> CalendarEvent? in
            guard dayEvents.indices.contains(index) else { return nil }
            return dayEvents[index]
        }

        isPerformingMutation = true
        defer {
            isPerformingMutation = false
            loadEventsForVisibleRange()
        }

        for event in targets {
            guard canModifyEvent(event) else {
                errorMessage = CalendarServiceError.readOnlyCalendar.errorDescription
                continue
            }
            do {
                try calendarService.deleteEvent(event)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Private Helpers

    private var calendarFormatStyle: Date.FormatStyle {
        Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
    }

    private func handleStoreChanged() {
        guard !isPerformingMutation else { return }
        loadEventsForVisibleRange()
    }

    private func performMutation(selectAfter targetDate: Date? = nil, _ work: () throws -> Void) {
        isPerformingMutation = true
        defer { isPerformingMutation = false }

        do {
            try work()
            if let targetDate {
                selectDate(targetDate, reloadIfNeeded: false)
            }
            loadEventsForVisibleRange()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func rebuildEventIndex() {
        guard !events.isEmpty else {
            eventsByDay = [:]
            return
        }

        let range = visibleDateRange
        let rangeStart = calendar.startOfDay(for: range.start)
        let rangeEnd = range.end
        var index: [Date: [CalendarEvent]] = [:]

        for event in events {
            let eventStartDay = calendar.startOfDay(for: event.startDate)
            if event.isAllDay {
                let eventEndDay = calendar.startOfDay(for: max(event.startDate, event.endDate))
                var day = max(eventStartDay, rangeStart)
                while day <= eventEndDay && day < rangeEnd {
                    index[day, default: []].append(event)
                    guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                    day = next
                }
            } else if event.startDate == event.endDate {
                index[eventStartDay, default: []].append(event)
            } else {
                var day = max(eventStartDay, rangeStart)
                while day < event.endDate && day < rangeEnd {
                    index[day, default: []].append(event)
                    guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                    day = next
                }
            }
        }

        for day in index.keys {
            index[day]?.sort { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay {
                    return lhs.isAllDay
                }
                if lhs.startDate != rhs.startDate {
                    return lhs.startDate < rhs.startDate
                }
                return lhs.endDate > rhs.endDate
            }
        }

        eventsByDay = index
    }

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
