//
//  CalendarViewModel.swift
//  Kalendar
//

import EventKit
import Observation
import SwiftUI

struct SearchResultSection: Identifiable {
    let date: Date
    let events: [CalendarEvent]

    var id: Date { date }
}

enum CalendarActiveSheet: Identifiable, Equatable {
    case addEvent
    case editEvent(CalendarEvent)
    case search
    case settings

    var id: String {
        switch self {
        case .addEvent:
            return "addEvent"
        case .editEvent(let event):
            return "editEvent-\(event.id)"
        case .search:
            return "search"
        case .settings:
            return "settings"
        }
    }
}

@MainActor
@Observable
final class CalendarViewModel {
    var displayMode: CalendarDisplayMode = .month {
        didSet {
            guard oldValue != displayMode else { return }
            if (displayMode == .month || displayMode == .year) && oldValue == .week,
               let monthStart = calendar.dateInterval(of: .month, for: selectedDate)?.start {
                displayedMonth = monthStart
            }
            loadEventsForVisibleRange()
        }
    }

    var displayedMonth: Date
    var selectedDate: Date
    var scrollToDisplayedMonthTrigger = 0
    var todayRefreshToken = 0
    var events: [CalendarEvent] = [] {
        didSet {
            rebuildEventIndex()
        }
    }
    var activeSheet: CalendarActiveSheet?
    var pendingDetailEventAfterSearch: CalendarEvent?
    var errorMessage: String?

    private let baseCalendar: Calendar
    private let liveCalendarService: any CalendarServicing
    @ObservationIgnored private var _mockCalendarService: MockCalendarService?
    @ObservationIgnored private let initialReferenceDate: Date
    @ObservationIgnored private var isPerformingMutation = false
    @ObservationIgnored private var eventsByDay: [Date: [CalendarEvent]] = [:]
    @ObservationIgnored private var cachedCalendarModifiability: (
        serviceID: ObjectIdentifier,
        status: EKAuthorizationStatus,
        token: UUID,
        byID: [String: Bool]
    )?
    let settings: AppSettings

    var calendar: Calendar {
        settings.configuredCalendar(from: baseCalendar)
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

        let effectiveCalendar = resolvedSettings.configuredCalendar(from: calendar)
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

    func handleSceneDidBecomeActive() {
        let hadAccess = hasCalendarAccess
        calendarService.refreshAuthorizationStatus()
        todayRefreshToken += 1
        if hasCalendarAccess {
            if !hadAccess || events.isEmpty {
                loadEventsForVisibleRange()
            }
        } else if hadAccess {
            events = []
        }
    }

    func handleSignificantTimeChange() {
        todayRefreshToken += 1
        loadEventsForVisibleRange()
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
        case .year:
            let startYear = max(1, displayedYear - 1)
            let endYear = displayedYear + 2
            let start = calendar.date(from: DateComponents(year: startYear, month: 1, day: 1))
                .map { calendar.startOfDay(for: $0) }
                ?? calendar.startOfDay(for: displayedMonth)
            let end = calendar.date(from: DateComponents(year: endYear, month: 1, day: 1))
                .map { calendar.startOfDay(for: $0) }
                ?? calendar.date(byAdding: .year, value: 3, to: start)
                ?? start
            return (start, end)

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
                let start = calendar.date(byAdding: .day, value: -7, to: weekInterval.start) ?? weekInterval.start
                let end = calendar.date(byAdding: .day, value: 7, to: weekInterval.end) ?? weekInterval.end
                return (start, end)
            }
            let start = calendar.date(byAdding: .day, value: -7, to: calendar.startOfDay(for: selectedDate))
                ?? calendar.startOfDay(for: selectedDate)
            let end = calendar.date(byAdding: .day, value: 21, to: start) ?? start
            return (start, end)
        }
    }

    // MARK: - Formatting

    func activeHeaderDate(for mode: CalendarDisplayMode) -> Date {
        switch mode {
        case .year, .month:
            return displayedMonth
        case .week:
            return selectedDate
        }
    }

    var activeHeaderDate: Date {
        activeHeaderDate(for: displayMode)
    }

    func displayedMonthNumber(for mode: CalendarDisplayMode) -> Int {
        calendar.component(.month, from: activeHeaderDate(for: mode))
    }

    var displayedMonthNumber: Int {
        displayedMonthNumber(for: displayMode)
    }

    func displayedYear(for mode: CalendarDisplayMode) -> Int {
        calendar.component(.year, from: activeHeaderDate(for: mode))
    }

    var displayedYear: Int {
        displayedYear(for: displayMode)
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

    func headerMonthLabel(for mode: CalendarDisplayMode) -> String {
        CalendarDateHelper.headerMonthLabel(
            displayMode: mode,
            displayedMonth: displayedMonth,
            selectedDate: selectedDate,
            calendar: calendar
        )
    }

    var headerMonthLabel: String {
        headerMonthLabel(for: displayMode)
    }

    func headerDayLabel(for mode: CalendarDisplayMode) -> String {
        CalendarDateHelper.headerDayLabel(
            displayMode: mode,
            selectedDate: selectedDate,
            calendar: calendar
        )
    }

    var headerDayLabel: String {
        headerDayLabel(for: displayMode)
    }

    func headerYearLabel(for mode: CalendarDisplayMode) -> String {
        CalendarDateHelper.headerYearLabel(
            displayMode: mode,
            displayedYear: displayedYear(for: mode),
            selectedDate: selectedDate,
            calendar: calendar
        )
    }

    var headerYearLabel: String {
        headerYearLabel(for: displayMode)
    }

    var selectedDateTitle: String {
        selectedDate.formatted(calendarFormatStyle.weekday(.wide).month(.abbreviated).day())
    }

    var weekdaySymbols: [String] {
        CalendarDateHelper.weekdaySymbols(calendar: calendar)
    }

    // MARK: - Date Collections

    func daysInMonthGrid(for month: Date) -> [CalendarDay] {
        CalendarDateHelper.daysInMonthGrid(for: month, calendar: calendar)
    }

    func monthWindow(centeredOn anchor: Date, radius: Int = 24) -> [Date] {
        CalendarDateHelper.monthWindow(centeredOn: anchor, radius: radius, calendar: calendar)
    }

    func yearWindow(centeredOn anchorYear: Int, radius: Int = 10) -> [Int] {
        CalendarDateHelper.yearWindow(centeredOn: anchorYear, radius: radius)
    }

    func monthsInYear(_ year: Int) -> [Date] {
        CalendarDateHelper.monthsInYear(year, calendar: calendar)
    }

    func shortMonthLabel(for monthStart: Date) -> String {
        CalendarDateHelper.shortMonthLabel(for: monthStart, calendar: calendar)
    }

    func wideMonthLabel(for monthStart: Date) -> String {
        CalendarDateHelper.wideMonthLabel(for: monthStart, calendar: calendar)
    }

    func isCurrentMonth(_ monthStart: Date) -> Bool {
        _ = todayRefreshToken
        return calendar.isDate(monthStart, equalTo: .now, toGranularity: .month)
    }

    func isCurrentYear(_ year: Int, referenceNow: Date = .now) -> Bool {
        _ = todayRefreshToken
        return calendar.component(.year, from: referenceNow) == year
    }

    func weekStart(for date: Date) -> Date {
        CalendarDateHelper.weekStart(for: date, calendar: calendar)
    }

    func weekWindow(centeredOn anchor: Date, radius: Int = 12) -> [Date] {
        CalendarDateHelper.weekWindow(centeredOn: anchor, radius: radius, calendar: calendar)
    }

    func dayWindow(centeredOn anchor: Date, radius: Int = 21) -> [Date] {
        CalendarDateHelper.dayWindow(centeredOn: anchor, radius: radius, calendar: calendar)
    }

    func daysInWeek(containing date: Date) -> [Date] {
        CalendarDateHelper.daysInWeek(containing: date, calendar: calendar)
    }

    var daysInSelectedWeek: [Date] {
        daysInWeek(containing: selectedDate)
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
        _ = todayRefreshToken
        return calendar.isDateInToday(selectedDate)
    }

    var isOnTodayForCurrentMode: Bool {
        _ = todayRefreshToken
        switch displayMode {
        case .year:
            return calendar.isDate(displayedMonth, equalTo: .now, toGranularity: .year)
        case .month:
            return isSelectedDateToday && calendar.isDate(displayedMonth, equalTo: .now, toGranularity: .month)
        case .week:
            return isSelectedDateToday
        }
    }

    func canModifyEvent(_ event: CalendarEvent) -> Bool {
        guard hasCalendarAccess else { return false }
        guard let calendarID = event.calendarIdentifier else { return true }
        let modifiabilityByID = resolvedCalendarModifiabilityByID()
        if let allowsModifications = modifiabilityByID[calendarID] {
            return allowsModifications
        }
        return true
    }

    private func resolvedCalendarModifiabilityByID() -> [String: Bool] {
        let service = calendarService
        let serviceID = ObjectIdentifier(service)
        let status = service.authorizationStatus
        let token = service.storeChangeToken
        if let cached = cachedCalendarModifiability,
           cached.serviceID == serviceID,
           cached.status == status,
           cached.token == token {
            return cached.byID
        }
        let byID = Dictionary(
            service.allCalendars.map { ($0.id, $0.allowsContentModifications) },
            uniquingKeysWith: { first, _ in first }
        )
        cachedCalendarModifiability = (serviceID, status, token, byID)
        return byID
    }

    func events(for date: Date) -> [CalendarEvent] {
        _ = events.count
        return eventsByDay[calendar.startOfDay(for: date)] ?? []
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
        TimelineLayoutEngine.layout(
            events: events(for: date),
            for: date,
            calendar: calendar
        )
    }

    func isToday(_ date: Date) -> Bool {
        _ = todayRefreshToken
        return calendar.isDateInToday(date)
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
        case .year:
            if !calendar.isDate(previousDisplayedMonth, equalTo: displayedMonth, toGranularity: .year) {
                loadEventsForVisibleRange()
            }
        case .month:
            if !calendar.isDate(previousDisplayedMonth, equalTo: displayedMonth, toGranularity: .month) {
                loadEventsForVisibleRange()
            }
        case .week:
            if !calendar.isDate(weekStart(for: previousSelected), inSameDayAs: weekStart(for: normalized)) {
                loadEventsForVisibleRange()
            }
        }
    }

    func goToPrevious() {
        switch displayMode {
        case .year:
            shiftYear(by: -1)
        case .month:
            shiftMonth(by: -1)
        case .week:
            shiftSelectedDate(by: -7)
        }
    }

    func goToNext() {
        switch displayMode {
        case .year:
            shiftYear(by: 1)
        case .month:
            shiftMonth(by: 1)
        case .week:
            shiftSelectedDate(by: 7)
        }
    }

    func selectWeek(startingAt targetWeekStart: Date) {
        let normalizedTarget = weekStart(for: targetWeekStart)
        let currentWeekStart = weekStart(for: selectedDate)
        guard !calendar.isDate(normalizedTarget, inSameDayAs: currentWeekStart) else {
            return
        }
        let weekdayOffset = max(
            0,
            min(6, calendar.dateComponents([.day], from: currentWeekStart, to: selectedDate).day ?? 0)
        )
        let targetDate = calendar.date(byAdding: .day, value: weekdayOffset, to: normalizedTarget) ?? normalizedTarget
        selectDate(targetDate)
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

    func setDisplayedYear(_ year: Int) {
        guard year >= 1, year != displayedYear else { return }
        guard let rawYearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let yearStart = calendar.dateInterval(of: .month, for: rawYearStart)?.start else {
            return
        }
        displayedMonth = yearStart
        loadEventsForVisibleRange()
    }

    func openMonthFromYear(_ monthStart: Date, referenceNow: Date = .now) {
        guard let normalizedMonth = calendar.dateInterval(of: .month, for: monthStart)?.start else {
            return
        }
        if calendar.isDate(normalizedMonth, equalTo: referenceNow, toGranularity: .month) {
            selectedDate = calendar.startOfDay(for: referenceNow)
        } else {
            selectedDate = normalizedMonth
        }
        displayedMonth = normalizedMonth
        if displayMode == .month {
            loadEventsForVisibleRange()
        } else {
            displayMode = .month
        }
        scrollToDisplayedMonthTrigger += 1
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
        case .year:
            setDisplayedYear(year)
            scrollToDisplayedMonthTrigger += 1

        case .month:
            setDisplayedMonth(targetMonthStart)
            scrollToDisplayedMonthTrigger += 1

        case .week:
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
        activeSheet = nil
    }

    func presentPendingSearchEventIfNeeded() {
        guard let event = pendingDetailEventAfterSearch else { return }
        pendingDetailEventAfterSearch = nil
        activeSheet = .editEvent(event)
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
        recurrence: EventRecurrence? = nil,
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
                recurrence: recurrence ?? originalEvent.recurrence,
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
        CalendarDateHelper.formatStyle(for: calendar)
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
                if eventStartDay >= rangeStart && eventStartDay < rangeEnd {
                    index[eventStartDay, default: []].append(event)
                }
            } else {
                var day = max(eventStartDay, rangeStart)
                while day < event.endDate && day < rangeEnd {
                    index[day, default: []].append(event)
                    guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                    day = next
                }
            }
        }

        if displayMode != .year {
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
        }

        eventsByDay = index
    }

    private func shiftYear(by value: Int) {
        guard let nextYearDate = calendar.date(byAdding: .year, value: value, to: displayedMonth),
              let monthStart = calendar.dateInterval(of: .month, for: nextYearDate)?.start else {
            return
        }
        displayedMonth = monthStart
        loadEventsForVisibleRange()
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
