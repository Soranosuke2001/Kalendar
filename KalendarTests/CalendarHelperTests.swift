//
//  CalendarHelperTests.swift
//  KalendarTests
//

import Foundation
import Testing
@testable import Kalendar

@MainActor
struct CalendarHelperTests {
    @Test func headerLabelsCoverYearMonthAndWeekSpanVariants() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)

        // Same-month week (Jun 14 – Jun 20, 2026)
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let juneMonth = TestFixtures.date(2026, 6, 1, calendar: calendar)
        let sameMonthWeek = CalendarDateHelper.daysInWeek(containing: june15, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .month,
            displayedMonth: juneMonth,
            selectedDate: june15,
            weekDays: sameMonthWeek,
            calendar: calendar
        ) == "June")
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: juneMonth,
            selectedDate: june15,
            weekDays: sameMonthWeek,
            calendar: calendar
        ) == "June")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2026,
            weekDays: sameMonthWeek,
            calendar: calendar
        ) == "2026")

        // Cross-month same-year week (Jun 28 – Jul 4, 2026)
        let july1 = TestFixtures.date(2026, 7, 1, calendar: calendar)
        let crossMonthWeek = CalendarDateHelper.daysInWeek(containing: july1, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: TestFixtures.date(2026, 7, 1, calendar: calendar),
            selectedDate: july1,
            weekDays: crossMonthWeek,
            calendar: calendar
        ) == "Jun – Jul")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2026,
            weekDays: crossMonthWeek,
            calendar: calendar
        ) == "2026")

        // Cross-year week (Dec 27, 2026 – Jan 2, 2027)
        let dec30 = TestFixtures.date(2026, 12, 30, calendar: calendar)
        let crossYearWeek = CalendarDateHelper.daysInWeek(containing: dec30, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: TestFixtures.date(2026, 12, 1, calendar: calendar),
            selectedDate: dec30,
            weekDays: crossYearWeek,
            calendar: calendar
        ) == "Dec – Jan")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2026,
            weekDays: crossYearWeek,
            calendar: calendar
        ) == "2026 – 2027")

        // Year mode omits the month label and shows the single year
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .year,
            displayedMonth: juneMonth,
            selectedDate: june15,
            weekDays: sameMonthWeek,
            calendar: calendar
        ) == "")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .year,
            displayedYear: 2026,
            weekDays: sameMonthWeek,
            calendar: calendar
        ) == "2026")
    }

    @Test func japaneseLanguageFormatsHeaderMonthAndWeekdaysInJapanese() {
        let base = TestFixtures.calendar(firstWeekday: 1)
        let japaneseCalendar = AppLanguage.japanese.configuredCalendar(from: base)
        let june15 = TestFixtures.date(2026, 6, 15, calendar: japaneseCalendar)
        let juneMonth = TestFixtures.date(2026, 6, 1, calendar: japaneseCalendar)
        let week = CalendarDateHelper.daysInWeek(containing: june15, calendar: japaneseCalendar)

        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .month,
            displayedMonth: juneMonth,
            selectedDate: june15,
            weekDays: week,
            calendar: japaneseCalendar
        ) == "6月")

        let weekdays = CalendarDateHelper.weekdaySymbols(calendar: japaneseCalendar)
        #expect(weekdays.count == 7)
        #expect(weekdays.first == "日")
        #expect(weekdays.last == "土")
    }

    @Test func monthsInYearAndMonthLabels() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)

        let months2028 = CalendarDateHelper.monthsInYear(2028, calendar: calendar)
        #expect(months2028.count == 12)
        #expect(months2028.first == TestFixtures.date(2028, 1, 1, calendar: calendar))
        #expect(months2028[1] == TestFixtures.date(2028, 2, 1, calendar: calendar))
        #expect(months2028.last == TestFixtures.date(2028, 12, 1, calendar: calendar))
        #expect(CalendarDateHelper.monthsInYear(0, calendar: calendar).isEmpty)

        #expect(CalendarDateHelper.shortMonthLabel(for: months2028[0], calendar: calendar) == "Jan")
        #expect(CalendarDateHelper.wideMonthLabel(for: months2028[0], calendar: calendar) == "January")
    }

    @Test func yearWindowGeneratesContiguousYearsAndClampsLowerBound() {
        #expect(CalendarDateHelper.yearWindow(centeredOn: 2026, radius: 2) == [2024, 2025, 2026, 2027, 2028])
        #expect(CalendarDateHelper.yearWindow(centeredOn: 2, radius: 5) == [1, 2, 3, 4, 5, 6, 7])
        #expect(CalendarDateHelper.yearWindow(centeredOn: 0, radius: 2) == [1, 2, 3])
        #expect(CalendarDateHelper.yearWindow(centeredOn: 2026, radius: -3) == [2026])
    }

    @Test func timelineLayoutEngineAssignsColumnsClampsMidnightAndIgnoresAllDay() {
        let calendar = TestFixtures.calendar()
        let day = TestFixtures.date(2026, 6, 15, calendar: calendar)

        let allDay = TestFixtures.event(
            id: "all-day",
            title: "All Day",
            start: day,
            end: TestFixtures.date(2026, 6, 15, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true
        )
        let overnight = TestFixtures.event(
            id: "overnight",
            title: "Overnight",
            start: TestFixtures.date(2026, 6, 14, hour: 23, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 2, calendar: calendar)
        )
        let clusterA = TestFixtures.event(
            id: "a",
            title: "A",
            start: TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )
        let clusterB = TestFixtures.event(
            id: "b",
            title: "B",
            start: TestFixtures.date(2026, 6, 15, hour: 9, minute: 30, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        )
        let clusterC = TestFixtures.event(
            id: "c",
            title: "C",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 10, minute: 30, calendar: calendar)
        )

        let layouts = TimelineLayoutEngine.layout(
            events: [allDay, overnight, clusterA, clusterB, clusterC],
            for: day,
            calendar: calendar
        )
        let byID = Dictionary(uniqueKeysWithValues: layouts.map { ($0.id, $0) })

        #expect(byID["all-day"] == nil)

        // Overnight event is clamped to start of day in its own 1-column cluster.
        #expect(byID["overnight"]?.clampedStartDate == day)
        #expect(byID["overnight"]?.columnCount == 1)

        // Cluster A/B/C shares 2 columns; C reuses B's column after 10:00.
        #expect(byID["a"]?.columnCount == 2)
        #expect(byID["a"]?.columnIndex == 0)
        #expect(byID["b"]?.columnCount == 2)
        #expect(byID["b"]?.columnIndex == 1)
        #expect(byID["c"]?.columnCount == 2)
        #expect(byID["c"]?.columnIndex == 1)
    }

    @Test func slideDirectionComparesNormalizedCalendarDays() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let morning = TestFixtures.date(2026, 6, 15, hour: 8, minute: 0, calendar: calendar)
        let evening = TestFixtures.date(2026, 6, 15, hour: 22, minute: 30, calendar: calendar)
        let nextDay = TestFixtures.date(2026, 6, 16, hour: 0, minute: 15, calendar: calendar)
        let previousDay = TestFixtures.date(2026, 6, 14, hour: 23, minute: 45, calendar: calendar)
        let nextWeek = TestFixtures.date(2026, 6, 22, calendar: calendar)
        let previousYear = TestFixtures.date(2025, 12, 31, calendar: calendar)

        #expect(CalendarDateHelper.slideDirection(from: morning, to: evening, calendar: calendar) == nil)
        #expect(CalendarDateHelper.slideDirection(from: evening, to: morning, calendar: calendar) == nil)
        #expect(CalendarDateHelper.slideDirection(from: evening, to: nextDay, calendar: calendar) == .forward)
        #expect(CalendarDateHelper.slideDirection(from: morning, to: previousDay, calendar: calendar) == .backward)
        #expect(CalendarDateHelper.slideDirection(from: morning, to: nextWeek, calendar: calendar) == .forward)
        #expect(CalendarDateHelper.slideDirection(from: morning, to: previousYear, calendar: calendar) == .backward)
    }

    @Test func weekStartGroupsSameWeekDaysAndRespectsFirstWeekday() {
        let sundayCalendar = TestFixtures.calendar(firstWeekday: 1)
        let mondayCalendar = TestFixtures.calendar(firstWeekday: 2)

        // June 14, 2026 is a Sunday; June 15 is Monday; June 20 is Saturday.
        let sunday = TestFixtures.date(2026, 6, 14, hour: 12, calendar: sundayCalendar)
        let monday = TestFixtures.date(2026, 6, 15, hour: 9, calendar: sundayCalendar)
        let saturday = TestFixtures.date(2026, 6, 20, hour: 18, calendar: sundayCalendar)
        let nextSunday = TestFixtures.date(2026, 6, 21, hour: 10, calendar: sundayCalendar)

        let expectedSundayWeekStart = TestFixtures.date(2026, 6, 14, calendar: sundayCalendar)
        #expect(CalendarDateHelper.weekStart(for: sunday, calendar: sundayCalendar) == expectedSundayWeekStart)
        #expect(CalendarDateHelper.weekStart(for: monday, calendar: sundayCalendar) == expectedSundayWeekStart)
        #expect(CalendarDateHelper.weekStart(for: saturday, calendar: sundayCalendar) == expectedSundayWeekStart)
        #expect(CalendarDateHelper.weekStart(for: nextSunday, calendar: sundayCalendar) == TestFixtures.date(2026, 6, 21, calendar: sundayCalendar))

        // Under Monday-start calendar, Sunday Jun 14 belongs to the week starting Mon Jun 8,
        // while Mon Jun 15 and Sun Jun 21 belong to the week starting Mon Jun 15.
        #expect(CalendarDateHelper.weekStart(for: sunday, calendar: mondayCalendar) == TestFixtures.date(2026, 6, 8, calendar: mondayCalendar))
        #expect(CalendarDateHelper.weekStart(for: monday, calendar: mondayCalendar) == TestFixtures.date(2026, 6, 15, calendar: mondayCalendar))
        #expect(CalendarDateHelper.weekStart(for: nextSunday, calendar: mondayCalendar) == TestFixtures.date(2026, 6, 15, calendar: mondayCalendar))
    }
}
