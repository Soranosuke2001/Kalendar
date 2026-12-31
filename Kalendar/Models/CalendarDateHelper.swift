//
//  CalendarDateHelper.swift
//  Kalendar
//

import Foundation

struct CalendarDay: Identifiable, Hashable {
    let date: Date
    let isCurrentMonth: Bool

    var id: Date { date }
}

enum CalendarDateHelper {
    static func formatStyle(for calendar: Calendar) -> Date.FormatStyle {
        Date.FormatStyle(
            locale: calendar.locale ?? .autoupdatingCurrent,
            calendar: calendar,
            timeZone: calendar.timeZone
        )
    }

    static func weekdaySymbols(calendar: Calendar) -> [String] {
        let symbols = calendar.shortWeekdaySymbols
        let firstWeekdayIndex = calendar.firstWeekday - 1
        return Array(symbols[firstWeekdayIndex...]) + Array(symbols[..<firstWeekdayIndex])
    }

    static func daysInMonthGrid(for month: Date, calendar: Calendar) -> [CalendarDay] {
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

    static func monthWeekRow(
        for date: Date,
        in month: Date,
        calendar: Calendar
    ) -> Int? {
        let days = daysInMonthGrid(for: month, calendar: calendar)
        guard let index = days.firstIndex(where: {
            $0.isCurrentMonth && calendar.isDate($0.date, inSameDayAs: date)
        }) else {
            return nil
        }
        return index / 7
    }

    static func monthWindow(
        centeredOn anchor: Date,
        radius: Int = 24,
        calendar: Calendar
    ) -> [Date] {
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

    static func yearWindow(
        centeredOn anchorYear: Int,
        radius: Int = 10
    ) -> [Int] {
        let clampedAnchor = max(1, anchorYear)
        let clampedRadius = max(0, radius)
        let lower = max(1, clampedAnchor - clampedRadius)
        let upper = clampedAnchor + clampedRadius
        return Array(lower...upper)
    }

    static func monthsInYear(_ year: Int, calendar: Calendar) -> [Date] {
        guard year >= 1 else { return [] }
        return (1...12).compactMap { month in
            guard let rawDate = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else {
                return nil
            }
            return calendar.dateInterval(of: .month, for: rawDate)?.start ?? rawDate
        }
    }

    static func shortMonthLabel(for monthStart: Date, calendar: Calendar) -> String {
        monthStart.formatted(formatStyle(for: calendar).month(.abbreviated))
    }

    static func wideMonthLabel(for monthStart: Date, calendar: Calendar) -> String {
        monthStart.formatted(formatStyle(for: calendar).month(.wide))
    }

    static func weekStart(for date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func weekWindow(
        centeredOn anchor: Date,
        radius: Int = 12,
        calendar: Calendar
    ) -> [Date] {
        let anchorStart = weekStart(for: anchor, calendar: calendar)
        let clampedRadius = max(0, radius)
        return (-clampedRadius...clampedRadius).compactMap { offset in
            guard let shifted = calendar.date(byAdding: .weekOfYear, value: offset, to: anchorStart) else {
                return nil
            }
            return weekStart(for: shifted, calendar: calendar)
        }
    }

    static func dayWindow(
        centeredOn anchor: Date,
        radius: Int = 21,
        calendar: Calendar
    ) -> [Date] {
        let anchorDay = calendar.startOfDay(for: anchor)
        let clampedRadius = max(0, radius)
        return (-clampedRadius...clampedRadius).compactMap { offset in
            guard let shifted = calendar.date(byAdding: .day, value: offset, to: anchorDay) else {
                return nil
            }
            return calendar.startOfDay(for: shifted)
        }
    }

    static func daysInWeek(containing date: Date, calendar: Calendar) -> [Date] {
        guard let weekInterval = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return [date]
        }

        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: weekInterval.start)
        }
    }

    static func headerMonthLabel(
        displayMode: CalendarDisplayMode,
        displayedMonth: Date,
        selectedDate: Date,
        calendar: Calendar
    ) -> String {
        let style = formatStyle(for: calendar)
        switch displayMode {
        case .year:
            return ""
        case .month:
            return displayedMonth.formatted(style.month(.wide))
        case .week:
            return selectedDate.formatted(style.month(.wide))
        }
    }

    static func headerDayLabel(
        displayMode: CalendarDisplayMode,
        selectedDate: Date,
        calendar: Calendar
    ) -> String {
        switch displayMode {
        case .year, .month:
            return ""
        case .week:
            return String(calendar.component(.day, from: selectedDate))
        }
    }

    static func headerYearLabel(
        displayMode: CalendarDisplayMode,
        displayedYear: Int,
        selectedDate: Date,
        calendar: Calendar
    ) -> String {
        switch displayMode {
        case .year, .month:
            return String(displayedYear)
        case .week:
            return String(calendar.component(.year, from: selectedDate))
        }
    }

    static func dateRangeChunks(
        from startDate: Date,
        to endDate: Date,
        maxYears: Int = 3,
        calendar: Calendar = .current
    ) -> [(start: Date, end: Date)] {
        guard startDate < endDate else { return [] }
        let stepYears = max(1, maxYears)
        var chunks: [(start: Date, end: Date)] = []
        var currentStart = startDate

        while currentStart < endDate {
            let nextBoundary = calendar.date(byAdding: .year, value: stepYears, to: currentStart) ?? endDate
            let chunkEnd = nextBoundary > currentStart ? min(nextBoundary, endDate) : endDate
            chunks.append((start: currentStart, end: chunkEnd))
            currentStart = chunkEnd
        }

        return chunks
    }
}
