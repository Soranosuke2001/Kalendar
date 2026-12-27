//
//  CalendarViewModel.swift
//  Kalendar
//

import Observation
import SwiftUI

struct CalendarDay: Identifiable, Hashable {
    let date: Date
    let isCurrentMonth: Bool

    var id: Date { date }
}

@Observable
final class CalendarViewModel {
    var displayedMonth: Date
    var selectedDate: Date
    var events: [CalendarEvent]
    var isShowingAddEvent = false

    let calendar: Calendar

    init(
        referenceDate: Date = .now,
        calendar: Calendar = .current,
        events: [CalendarEvent]? = nil
    ) {
        self.calendar = calendar
        let today = calendar.startOfDay(for: referenceDate)
        self.selectedDate = today
        self.displayedMonth = calendar.dateInterval(of: .month, for: today)?.start ?? today
        self.events = events ?? CalendarEvent.mockEvents(relativeTo: referenceDate, calendar: calendar)
    }

    // MARK: - Formatting

    var monthYearTitle: String {
        displayedMonth.formatted(.dateTime.month(.wide).year())
    }

    var selectedDateTitle: String {
        selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let firstWeekdayIndex = calendar.firstWeekday - 1
        return Array(symbols[firstWeekdayIndex...]) + Array(symbols[..<firstWeekdayIndex])
    }

    // MARK: - Grid Generation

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

    // MARK: - Queries

    var selectedDayEvents: [CalendarEvent] {
        events(for: selectedDate)
    }

    var isSelectedDateToday: Bool {
        calendar.isDateInToday(selectedDate)
    }

    func events(for date: Date) -> [CalendarEvent] {
        events
            .filter { calendar.isDate($0.startDate, inSameDayAs: date) }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay {
                    return lhs.isAllDay
                }
                return lhs.startDate < rhs.startDate
            }
    }

    func eventColors(for date: Date) -> [Color] {
        let dayEvents = events(for: date)
        var seenCategories: Set<EventCategory> = []
        var colors: [Color] = []

        for event in dayEvents {
            if seenCategories.insert(event.category).inserted {
                colors.append(event.category.color)
                if colors.count == 3 {
                    break
                }
            }
        }

        return colors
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

    // MARK: - Actions

    func selectDate(_ date: Date) {
        let normalized = calendar.startOfDay(for: date)
        selectedDate = normalized

        if !calendar.isDate(normalized, equalTo: displayedMonth, toGranularity: .month),
           let newMonth = calendar.dateInterval(of: .month, for: normalized)?.start {
            displayedMonth = newMonth
        }
    }

    func goToPreviousMonth() {
        shiftMonth(by: -1)
    }

    func goToNextMonth() {
        shiftMonth(by: 1)
    }

    func goToToday() {
        let today = calendar.startOfDay(for: .now)
        selectedDate = today
        if let currentMonth = calendar.dateInterval(of: .month, for: today)?.start {
            displayedMonth = currentMonth
        }
    }

    func addEvent(_ event: CalendarEvent) {
        events.append(event)
        selectDate(event.startDate)
    }

    func deleteSelectedDayEvents(at offsets: IndexSet) {
        let dayEvents = selectedDayEvents
        let idsToDelete = Set(offsets.map { dayEvents[$0].id })
        events.removeAll { idsToDelete.contains($0.id) }
    }

    private func shiftMonth(by value: Int) {
        guard let nextMonth = calendar.date(byAdding: .month, value: value, to: displayedMonth),
              let monthStart = calendar.dateInterval(of: .month, for: nextMonth)?.start else {
            return
        }
        displayedMonth = monthStart
    }
}
