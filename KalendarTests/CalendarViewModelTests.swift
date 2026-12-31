//
//  CalendarViewModelTests.swift
//  KalendarTests
//

import EventKit
import Foundation
import SwiftUI
import Testing
@testable import Kalendar

@MainActor
struct CalendarViewModelTests {
    // MARK: - Date Grids, Weeks & Visible Ranges

    @Test func monthGridAndWeekdaySymbolsRespectWeekStartAndLeapYear() {
        let baseCalendar = TestFixtures.calendar(firstWeekday: 1)
        let june15 = TestFixtures.date(2026, 6, 15, hour: 9, calendar: baseCalendar)
        let settings = AppSettings(inMemory: true)
        settings.weekStart = .sunday

        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: baseCalendar, settings: settings)

        // June 2026 starts on Monday; Sunday-first grid begins May 31 and spans 5 weeks (35 days).
        let sundayGrid = viewModel.daysInMonthGrid(for: viewModel.displayedMonth)
        #expect(sundayGrid.count == 35)
        #expect(sundayGrid.first?.date == TestFixtures.date(2026, 5, 31, calendar: baseCalendar))
        #expect(sundayGrid.first?.isCurrentMonth == false)
        #expect(sundayGrid.filter(\.isCurrentMonth).count == 30)
        #expect(viewModel.weekdaySymbols == ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"])

        // Switching to Monday-first starts the grid on June 1 and rotates weekday symbols.
        settings.weekStart = .monday
        let mondayGrid = viewModel.daysInMonthGrid(for: viewModel.displayedMonth)
        #expect(mondayGrid.first?.date == TestFixtures.date(2026, 6, 1, calendar: baseCalendar))
        #expect(mondayGrid.first?.isCurrentMonth == true)
        #expect(viewModel.weekdaySymbols.first == "Mon")
        #expect(viewModel.weekdaySymbols.last == "Sun")

        // Leap month (Feb 2028) includes Feb 29.
        let leapDay = TestFixtures.date(2028, 2, 29, calendar: baseCalendar)
        viewModel.selectDate(leapDay)
        let febGrid = viewModel.daysInMonthGrid(for: viewModel.displayedMonth)
        #expect(febGrid.filter(\.isCurrentMonth).count == 29)
        #expect(febGrid.contains { $0.date == leapDay && $0.isCurrentMonth })
    }

    @Test func visibleDateRangeAndSelectedWeekMatchDisplayMode() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let wednesday = TestFixtures.date(2026, 6, 17, hour: 10, calendar: calendar)
        let viewModel = TestFixtures.viewModel(referenceDate: wednesday, calendar: calendar)

        // Month mode pre-fetches previous, current, and next month grids:
        // May 2026 Sunday-first grid begins Apr 26; July 2026 ends Aug 1 -> exclusive end Aug 2.
        viewModel.displayMode = .month
        let monthRange = viewModel.visibleDateRange
        #expect(monthRange.start == TestFixtures.date(2026, 4, 26, calendar: calendar))
        #expect(monthRange.end == TestFixtures.date(2026, 8, 2, calendar: calendar))

        // Week mode pre-fetches previous, current, and next weeks:
        // Sunday Jun 7 -> Sunday Jun 28 (exclusive).
        viewModel.displayMode = .week
        let weekDays = viewModel.daysInSelectedWeek
        #expect(weekDays.count == 7)
        #expect(weekDays.first == TestFixtures.date(2026, 6, 14, calendar: calendar))
        #expect(weekDays.last == TestFixtures.date(2026, 6, 20, calendar: calendar))
        let weekRange = viewModel.visibleDateRange
        #expect(weekRange.start == TestFixtures.date(2026, 6, 7, calendar: calendar))
        #expect(weekRange.end == TestFixtures.date(2026, 6, 28, calendar: calendar))
    }

    @Test func monthModePrefetchesAdjacentMonthEvents() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let june15 = TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        let may10 = TestFixtures.date(2026, 5, 10, hour: 9, calendar: calendar)
        let july20 = TestFixtures.date(2026, 7, 20, hour: 14, calendar: calendar)
        let april10 = TestFixtures.date(2026, 4, 10, hour: 9, calendar: calendar)

        let events = [
            TestFixtures.event(id: "apr", title: "April", start: april10, end: april10.addingTimeInterval(3600), calendarColor: .gray),
            TestFixtures.event(id: "may", title: "May", start: may10, end: may10.addingTimeInterval(3600), calendarColor: .green),
            TestFixtures.event(id: "jun", title: "June", start: june15, end: june15.addingTimeInterval(3600), calendarColor: .blue),
            TestFixtures.event(id: "jul", title: "July", start: july20, end: july20.addingTimeInterval(3600), calendarColor: .orange)
        ]

        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar, events: events)
        viewModel.displayMode = .month

        #expect(viewModel.events(for: may10).map(\.id) == ["may"])
        #expect(viewModel.events(for: june15).map(\.id) == ["jun"])
        #expect(viewModel.events(for: july20).map(\.id) == ["jul"])
        #expect(viewModel.eventColors(for: july20) == [.orange])
        #expect(viewModel.events(for: april10).isEmpty)
    }

    @Test func yearModeFetchesAdjacentYearsRangeAndHolidays() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let june15 = TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        let holiday2024 = TestFixtures.date(2024, 12, 25, calendar: calendar)
        let holiday2025 = TestFixtures.date(2025, 12, 25, calendar: calendar)
        let holiday2026 = TestFixtures.date(2026, 1, 1, calendar: calendar)
        let holiday2027 = TestFixtures.date(2027, 7, 4, calendar: calendar)
        let holiday2028 = TestFixtures.date(2028, 7, 4, calendar: calendar)

        let events = [
            TestFixtures.event(id: "h24", title: "Christmas 2024", start: holiday2024, end: holiday2024, isAllDay: true, isHoliday: true),
            TestFixtures.event(id: "h25", title: "Christmas 2025", start: holiday2025, end: holiday2025, isAllDay: true, isHoliday: true),
            TestFixtures.event(id: "h26", title: "New Year 2026", start: holiday2026, end: holiday2026, isAllDay: true, isHoliday: true),
            TestFixtures.event(id: "h27", title: "Independence Day 2027", start: holiday2027, end: holiday2027, isAllDay: true, isHoliday: true),
            TestFixtures.event(id: "h28", title: "Independence Day 2028", start: holiday2028, end: holiday2028, isAllDay: true, isHoliday: true)
        ]

        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar, events: events)
        viewModel.displayMode = .year

        let range = viewModel.visibleDateRange
        #expect(range.start == TestFixtures.date(2025, 1, 1, calendar: calendar))
        #expect(range.end == TestFixtures.date(2028, 1, 1, calendar: calendar))

        #expect(!viewModel.isHoliday(holiday2024))
        #expect(viewModel.isHoliday(holiday2025))
        #expect(viewModel.isHoliday(holiday2026))
        #expect(viewModel.isHoliday(holiday2027))
        #expect(!viewModel.isHoliday(holiday2028))

        // Helper checks for Year scrolling UI.
        #expect(viewModel.yearWindow(centeredOn: 2026, radius: 2) == [2024, 2025, 2026, 2027, 2028])
        #expect(viewModel.isCurrentYear(2026, referenceNow: june15))
        #expect(!viewModel.isCurrentYear(2027, referenceNow: june15))

        // Picking another year updates the 3-year window, loads its holidays, and triggers scroll alignment.
        let triggerBeforeJump = viewModel.scrollToDisplayedMonthTrigger
        viewModel.selectYear(2028)
        #expect(viewModel.scrollToDisplayedMonthTrigger == triggerBeforeJump + 1)
        let range2028 = viewModel.visibleDateRange
        #expect(range2028.start == TestFixtures.date(2027, 1, 1, calendar: calendar))
        #expect(range2028.end == TestFixtures.date(2030, 1, 1, calendar: calendar))
        #expect(!viewModel.isHoliday(holiday2026))
        #expect(viewModel.isHoliday(holiday2027))
        #expect(viewModel.isHoliday(holiday2028))

        // Re-selecting the same year still triggers scroll realignment to the top of that year.
        viewModel.selectYear(2028)
        #expect(viewModel.scrollToDisplayedMonthTrigger == triggerBeforeJump + 2)

        // Year 1 clamps the lower bound without underflowing to year 0.
        viewModel.setDisplayedYear(1)
        let rangeYear1 = viewModel.visibleDateRange
        #expect(rangeYear1.start == TestFixtures.date(1, 1, 1, calendar: calendar))
        #expect(rangeYear1.end == TestFixtures.date(3, 1, 1, calendar: calendar))
    }

    @Test func yearModeNavigationSetDisplayedYearAndOpenMonthFromYear() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let june15 = TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar)
        let settings = AppSettings(inMemory: true)
        settings.defaultLaunchView = .year

        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar, settings: settings)
        #expect(CalendarDisplayMode.allCases == [.year, .month, .week])
        #expect(CalendarDisplayMode.allCases.map(\.displayName) == ["Year", "Month", "Day"])
        #expect(viewModel.displayMode == .year)
        #expect(viewModel.displayedYear == 2026)
        #expect(viewModel.headerYearLabel == "2026")
        #expect(viewModel.headerMonthLabel == "")

        // Next / Previous shift by one year
        viewModel.goToNext()
        #expect(viewModel.displayedYear == 2027)
        viewModel.goToPrevious()
        #expect(viewModel.displayedYear == 2026)

        // setDisplayedYear updates year and ignores invalid or unchanged values
        viewModel.setDisplayedYear(2029)
        #expect(viewModel.displayedYear == 2029)
        #expect(viewModel.displayedMonth == TestFixtures.date(2029, 1, 1, calendar: calendar))
        viewModel.setDisplayedYear(0)
        #expect(viewModel.displayedYear == 2029)

        // selectYear in .year mode updates displayedYear without mutating selectedDate
        viewModel.selectYear(2030)
        #expect(viewModel.displayedYear == 2030)
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 6, 15, calendar: calendar))

        // Tapping a non-current month switches to .month and selects the 1st of that month
        let oct2030 = TestFixtures.date(2030, 10, 1, calendar: calendar)
        viewModel.openMonthFromYear(oct2030, referenceNow: june15)
        #expect(viewModel.displayMode == .month)
        #expect(viewModel.displayedMonth == oct2030)
        #expect(viewModel.selectedDate == oct2030)

        // Switching from .month to .year and back to .month preserves displayedMonth/displayedYear
        let march2028 = TestFixtures.date(2028, 3, 1, calendar: calendar)
        viewModel.setDisplayedMonth(march2028)
        viewModel.displayMode = .year
        #expect(viewModel.displayedYear == 2028)
        viewModel.displayMode = .month
        #expect(viewModel.displayedMonth == march2028)
        viewModel.displayMode = .year
        viewModel.selectYear(2029)
        viewModel.displayMode = .month
        #expect(viewModel.displayedYear == 2029)

        // Tapping the current month switches to .month and selects referenceNow (start of day)
        viewModel.displayMode = .year
        let june2026 = TestFixtures.date(2026, 6, 1, calendar: calendar)
        viewModel.openMonthFromYear(june2026, referenceNow: june15)
        #expect(viewModel.displayMode == .month)
        #expect(viewModel.displayedMonth == june2026)
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 6, 15, calendar: calendar))

        // Switching from .week to .year aligns displayedYear with selectedDate
        viewModel.displayMode = .week
        viewModel.selectDate(TestFixtures.date(2027, 4, 20, calendar: calendar))
        viewModel.displayMode = .year
        #expect(viewModel.displayedYear == 2027)
    }

    @Test func monthWindowGeneratesContiguousMonthStartsAcrossYearBoundary() {
        let calendar = TestFixtures.calendar()
        let dec15 = TestFixtures.date(2026, 12, 15, calendar: calendar)
        let viewModel = TestFixtures.viewModel(referenceDate: dec15, calendar: calendar)

        let window = viewModel.monthWindow(centeredOn: dec15, radius: 2)
        #expect(window == [
            TestFixtures.date(2026, 10, 1, calendar: calendar),
            TestFixtures.date(2026, 11, 1, calendar: calendar),
            TestFixtures.date(2026, 12, 1, calendar: calendar),
            TestFixtures.date(2027, 1, 1, calendar: calendar),
            TestFixtures.date(2027, 2, 1, calendar: calendar)
        ])
    }

    @Test func setDisplayedMonthNormalizesAndSelectMonthYearClampsDays() {
        let calendar = TestFixtures.calendar()
        let jan31 = TestFixtures.date(2026, 1, 31, hour: 9, calendar: calendar)
        let viewModel = TestFixtures.viewModel(referenceDate: jan31, calendar: calendar)

        // Month mode: setDisplayedMonth normalizes mid-month date to the 1st of that month.
        viewModel.displayMode = .month
        viewModel.setDisplayedMonth(TestFixtures.date(2026, 8, 19, calendar: calendar))
        #expect(viewModel.displayedMonth == TestFixtures.date(2026, 8, 1, calendar: calendar))
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 1, 31, calendar: calendar))

        // Month mode: selectMonth & selectYear update displayedMonth without mutating selectedDate.
        viewModel.selectMonth(2)
        #expect(viewModel.displayedMonth == TestFixtures.date(2026, 2, 1, calendar: calendar))
        viewModel.selectYear(2028)
        #expect(viewModel.displayedMonth == TestFixtures.date(2028, 2, 1, calendar: calendar))
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 1, 31, calendar: calendar))

        // Invalid month/year values are ignored.
        viewModel.selectMonth(0)
        viewModel.selectMonth(13)
        viewModel.selectYear(0)
        #expect(viewModel.displayedMonth == TestFixtures.date(2028, 2, 1, calendar: calendar))

        // Week mode: Jan 31 -> selectMonth(2) clamps to Feb 28 in non-leap year 2026.
        viewModel.displayMode = .week
        viewModel.selectDate(jan31)
        viewModel.selectMonth(2)
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 2, 28, calendar: calendar))
        #expect(viewModel.displayedMonth == TestFixtures.date(2026, 2, 1, calendar: calendar))

        // Week mode: Feb 29, 2028 -> selectYear(2027) clamps to Feb 28, 2027.
        viewModel.selectDate(TestFixtures.date(2028, 2, 29, calendar: calendar))
        viewModel.selectYear(2027)
        #expect(viewModel.selectedDate == TestFixtures.date(2027, 2, 28, calendar: calendar))
        #expect(viewModel.displayedMonth == TestFixtures.date(2027, 2, 1, calendar: calendar))
    }

    @Test func headerMonthDayAndYearLabelsCoverYearMonthAndDayModes() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar)

        #expect(viewModel.monthNames.count == 12)
        #expect(viewModel.selectableYears(radius: 50).count == 101)
        #expect(viewModel.displayedMonthNumber == 6)
        #expect(viewModel.displayedYear == 2026)
        #expect(viewModel.headerMonthLabel == "June")
        #expect(viewModel.headerDayLabel.isEmpty)
        #expect(viewModel.headerYearLabel == "2026")

        // Day (.week) mode shows the selected date's full month, day, and year.
        viewModel.displayMode = .week
        #expect(viewModel.headerMonthLabel == "June")
        #expect(viewModel.headerDayLabel == "15")
        #expect(viewModel.headerYearLabel == "2026")

        // Cross-month same-year week (Jun 28 – Jul 4): shows selected date (July 1, 2026).
        viewModel.selectDate(TestFixtures.date(2026, 7, 1, calendar: calendar))
        #expect(viewModel.headerMonthLabel == "July")
        #expect(viewModel.headerDayLabel == "1")
        #expect(viewModel.headerYearLabel == "2026")

        // Cross-year week (Dec 27, 2026 – Jan 2, 2027): updates to selected date on each side.
        viewModel.selectDate(TestFixtures.date(2026, 12, 30, calendar: calendar))
        #expect(viewModel.headerMonthLabel == "December")
        #expect(viewModel.headerDayLabel == "30")
        #expect(viewModel.headerYearLabel == "2026")

        viewModel.selectDate(TestFixtures.date(2027, 1, 1, calendar: calendar))
        #expect(viewModel.headerMonthLabel == "January")
        #expect(viewModel.headerDayLabel == "1")
        #expect(viewModel.headerYearLabel == "2027")

        // Year mode: empty month and day labels, single year.
        viewModel.displayMode = .year
        #expect(viewModel.headerMonthLabel.isEmpty)
        #expect(viewModel.headerDayLabel.isEmpty)
        #expect(viewModel.headerYearLabel == "2027")
    }

    // MARK: - Navigation & Formatting

    @Test func navigationAdvancesAndRetreatsAcrossModesAndYearRollover() {
        let calendar = TestFixtures.calendar()
        let dec15 = TestFixtures.date(2026, 12, 15, hour: 9, calendar: calendar)
        let viewModel = TestFixtures.viewModel(referenceDate: dec15, calendar: calendar)

        // Month mode: Dec 2026 -> Jan 2027 -> Dec 2026
        viewModel.displayMode = .month
        viewModel.goToNext()
        #expect(viewModel.displayedMonth == TestFixtures.date(2027, 1, 1, calendar: calendar))
        viewModel.goToPrevious()
        #expect(viewModel.displayedMonth == TestFixtures.date(2026, 12, 1, calendar: calendar))

        // Week mode: ±7 days across year rollover and returning to month aligns displayedMonth with selectedDate.
        viewModel.displayMode = .week
        viewModel.selectDate(TestFixtures.date(2026, 12, 31, hour: 18, calendar: calendar))
        viewModel.goToNext()
        #expect(viewModel.selectedDate == TestFixtures.date(2027, 1, 7, calendar: calendar))
        #expect(viewModel.displayedMonth == TestFixtures.date(2027, 1, 1, calendar: calendar))
        viewModel.goToPrevious()
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 12, 31, calendar: calendar))
        #expect(viewModel.isSelected(TestFixtures.date(2026, 12, 31, hour: 23, calendar: calendar)))
        #expect(viewModel.dayNumber(for: viewModel.selectedDate) == "31")

        viewModel.displayedMonth = TestFixtures.date(2026, 1, 1, calendar: calendar)
        viewModel.displayMode = .month
        #expect(viewModel.displayedMonth == TestFixtures.date(2026, 12, 1, calendar: calendar))
    }

    @Test func selectingDaysAcrossWeekAndYearBoundariesUpdatesHeaderWeekAndEvents() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let dec31 = TestFixtures.date(2026, 12, 31, calendar: calendar)
        let jan3Event = TestFixtures.event(
            id: "jan3",
            title: "New Week Event",
            start: TestFixtures.date(2027, 1, 3, hour: 10, calendar: calendar),
            end: TestFixtures.date(2027, 1, 3, hour: 11, calendar: calendar)
        )
        let viewModel = TestFixtures.viewModel(
            referenceDate: dec31,
            calendar: calendar,
            events: [jan3Event]
        )
        viewModel.displayMode = .week

        // Select next day across year rollover within the same week (Thu Dec 31, 2026 -> Fri Jan 1, 2027).
        let jan1 = TestFixtures.date(2027, 1, 1, calendar: calendar)
        viewModel.selectDate(jan1)
        #expect(viewModel.selectedDate == jan1)
        #expect(viewModel.displayedMonth == jan1)
        #expect(viewModel.headerMonthLabel == "January")
        #expect(viewModel.headerDayLabel == "1")
        #expect(viewModel.headerYearLabel == "2027")

        // Select across Saturday -> Sunday week boundary; loads events for the new week.
        let jan2 = TestFixtures.date(2027, 1, 2, calendar: calendar)
        viewModel.selectDate(jan2)
        #expect(viewModel.selectedDate == jan2)
        #expect(viewModel.selectedDayEvents.isEmpty)

        let jan3 = TestFixtures.date(2027, 1, 3, calendar: calendar)
        viewModel.selectDate(jan3)
        #expect(viewModel.selectedDate == jan3)
        #expect(viewModel.daysInSelectedWeek.first == jan3)
        #expect(viewModel.selectedDayEvents.map(\.id) == ["jan3"])

        // Select backward across week boundary (Sun Jan 3 -> Sat Jan 2).
        viewModel.selectDate(jan2)
        #expect(viewModel.selectedDate == jan2)
        #expect(viewModel.daysInSelectedWeek.last == jan2)
    }

    @Test func selectWeekPreservesWeekdayOffsetAndPrefetchesAdjacentWeeks() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let wednesday = TestFixtures.date(2026, 6, 17, calendar: calendar) // Wed (offset 3 from Sun Jun 14)
        let nextWeekEvent = TestFixtures.event(
            id: "next-week",
            title: "Next Week Sync",
            start: TestFixtures.date(2026, 6, 24, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 24, hour: 11, calendar: calendar)
        )
        let viewModel = TestFixtures.viewModel(
            referenceDate: wednesday,
            calendar: calendar,
            events: [nextWeekEvent]
        )
        viewModel.displayMode = .week

        // Adjacent next-week event is already prefetched before paging completes.
        #expect(viewModel.events(for: TestFixtures.date(2026, 6, 24, calendar: calendar)).map(\.id) == ["next-week"])

        // Paging the week strip to Sunday Jun 21 preserves Wednesday (Jun 24).
        viewModel.selectWeek(startingAt: TestFixtures.date(2026, 6, 21, calendar: calendar))
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 6, 24, calendar: calendar))
        #expect(viewModel.selectedDayEvents.map(\.id) == ["next-week"])

        // Paging back to Sunday Jun 14 returns to Wednesday Jun 17.
        viewModel.selectWeek(startingAt: TestFixtures.date(2026, 6, 14, calendar: calendar))
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 6, 17, calendar: calendar))
    }

    @Test func weekVisibleDateRangeHandlesDSTSpringForwardAndFallBack() {
        let pacific = TestFixtures.calendar(timeZoneIdentifier: "America/Los_Angeles", firstWeekday: 1)
        let cases: [(Int, Int, Int, Int, Int, Int, TimeInterval)] = [
            // US DST spring-forward week (Mar 8 = 167h) + adjacent weeks (168h each) = 503h
            (2026, 3, 8, 2026, 3, 1, 503 * 3600),
            // US DST fall-back week (Nov 1 = 169h) + adjacent weeks (168h each) = 505h
            (2026, 11, 1, 2026, 10, 25, 505 * 3600)
        ]

        for (year, month, day, startYear, startMonth, startDay, expectedSeconds) in cases {
            let ref = TestFixtures.date(year, month, day, hour: 12, calendar: pacific)
            let viewModel = TestFixtures.viewModel(referenceDate: ref, calendar: pacific)
            viewModel.displayMode = .week

            let range = viewModel.visibleDateRange
            #expect(range.start == TestFixtures.date(startYear, startMonth, startDay, calendar: pacific))
            #expect(range.end.timeIntervalSince(range.start) == expectedSeconds)
        }
    }

    // MARK: - Event Queries & Color Indicators

    @Test func eventsForDateHandlesAllDayZeroDurationMidnightSpansAndSorting() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)

        let multiDayAllDay = TestFixtures.event(
            id: "allday",
            title: "Offsite",
            start: TestFixtures.date(2026, 6, 14, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true
        )
        let midnightSpan = TestFixtures.event(
            id: "midnight",
            title: "Deploy",
            start: TestFixtures.date(2026, 6, 14, hour: 23, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 1, calendar: calendar)
        )
        let shorterNineAM = TestFixtures.event(
            id: "short-9",
            title: "Standup",
            start: TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 9, minute: 30, calendar: calendar)
        )
        let longerNineAM = TestFixtures.event(
            id: "long-9",
            title: "Workshop",
            start: TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )
        let zeroDuration = TestFixtures.event(
            id: "zero",
            title: "Ping",
            start: TestFixtures.date(2026, 6, 15, hour: 12, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 12, calendar: calendar)
        )
        let endsAtMidnight = TestFixtures.event(
            id: "prev-boundary",
            title: "Yesterday Late",
            start: TestFixtures.date(2026, 6, 14, hour: 22, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 0, calendar: calendar)
        )
        let startsNextMidnight = TestFixtures.event(
            id: "next-boundary",
            title: "Tomorrow Early",
            start: TestFixtures.date(2026, 6, 16, hour: 0, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 1, calendar: calendar)
        )

        let viewModel = TestFixtures.viewModel(
            referenceDate: june15,
            calendar: calendar,
            events: [shorterNineAM, startsNextMidnight, zeroDuration, endsAtMidnight, longerNineAM, midnightSpan, multiDayAllDay]
        )

        let ids = viewModel.events(for: june15).map(\.id)
        #expect(ids == ["allday", "midnight", "long-9", "short-9", "zero"])
        #expect(viewModel.allDayEvents(for: june15).map(\.id) == ["allday"])
    }

    @Test func eventColorsDeduplicatesAndCapsAtThree() {
        let calendar = TestFixtures.calendar()
        let day = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let colors: [Color] = [.blue, .blue, .green, .orange, .red]

        let events = colors.enumerated().map { index, color in
            TestFixtures.event(
                id: "ev-\(index)",
                title: "Event \(index)",
                start: TestFixtures.date(2026, 6, 15, hour: 9 + index, calendar: calendar),
                end: TestFixtures.date(2026, 6, 15, hour: 10 + index, calendar: calendar),
                calendarColor: color
            )
        }

        let viewModel = TestFixtures.viewModel(referenceDate: day, calendar: calendar, events: events)
        #expect(viewModel.eventColors(for: day) == [.blue, .green, .orange])
    }

    // MARK: - Timeline Layout

    @Test func timelineLayoutReusesColumnsSeparatesClustersAndClampsBoundaries() throws {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let june16Start = TestFixtures.date(2026, 6, 16, calendar: calendar)

        // All-day event should be excluded from timeline layout.
        let allDay = TestFixtures.event(
            id: "allday",
            title: "Holiday",
            start: june15,
            end: TestFixtures.date(2026, 6, 15, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true
        )
        // Midnight-crossing event from previous day -> clamps start to 00:00.
        let overnight = TestFixtures.event(
            id: "overnight",
            title: "Overnight",
            start: TestFixtures.date(2026, 6, 14, hour: 23, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 1, calendar: calendar)
        )
        // Cluster with column reuse: A (9–11), B (9–10), C (10–11) -> 2 columns total, C reuses col 1.
        let eventA = TestFixtures.event(
            id: "A",
            title: "A",
            start: TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )
        let eventB = TestFixtures.event(
            id: "B",
            title: "B",
            start: TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        )
        let eventC = TestFixtures.event(
            id: "C",
            title: "C",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )
        // Zero-duration event -> expands to 15-minute minimum height.
        let zeroDuration = TestFixtures.event(
            id: "zero",
            title: "Zero",
            start: TestFixtures.date(2026, 6, 15, hour: 14, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 14, calendar: calendar)
        )
        // Near-midnight short event -> clamped end does not exceed next day's midnight.
        let lateNight = TestFixtures.event(
            id: "late",
            title: "Late",
            start: TestFixtures.date(2026, 6, 15, hour: 23, minute: 55, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 23, minute: 57, calendar: calendar)
        )

        let viewModel = TestFixtures.viewModel(
            referenceDate: june15,
            calendar: calendar,
            events: [allDay, overnight, eventA, eventB, eventC, zeroDuration, lateNight]
        )

        let layouts = Dictionary(uniqueKeysWithValues: viewModel.timelineLayout(for: june15).map { ($0.id, $0) })
        #expect(layouts["allday"] == nil)

        let overnightLayout = try #require(layouts["overnight"])
        #expect(overnightLayout.clampedStartDate == june15)
        #expect(overnightLayout.clampedEndDate == TestFixtures.date(2026, 6, 15, hour: 1, calendar: calendar))
        #expect(overnightLayout.columnCount == 1)

        let layoutA = try #require(layouts["A"])
        let layoutB = try #require(layouts["B"])
        let layoutC = try #require(layouts["C"])
        #expect(layoutA.columnCount == 2 && layoutA.columnIndex == 0)
        #expect(layoutB.columnCount == 2 && layoutB.columnIndex == 1)
        #expect(layoutC.columnCount == 2 && layoutC.columnIndex == 1)

        let zeroLayout = try #require(layouts["zero"])
        #expect(zeroLayout.clampedEndDate == TestFixtures.date(2026, 6, 15, hour: 14, minute: 15, calendar: calendar))
        #expect(zeroLayout.columnCount == 1)

        let lateLayout = try #require(layouts["late"])
        #expect(lateLayout.clampedEndDate == june16Start)
    }

    // MARK: - Search & Result Navigation

    @Test func groupedSearchResultsAndResultNavigationFlow() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)

        let timedLater = TestFixtures.event(
            id: "timed",
            title: "Sync Meeting",
            start: TestFixtures.date(2026, 6, 20, hour: 14, calendar: calendar),
            end: TestFixtures.date(2026, 6, 20, hour: 15, calendar: calendar)
        )
        let allDaySameDay = TestFixtures.event(
            id: "allday",
            title: "Sync Summit",
            start: TestFixtures.date(2026, 6, 20, calendar: calendar),
            end: TestFixtures.date(2026, 6, 20, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true
        )
        let earlierDay = TestFixtures.event(
            id: "earlier",
            title: "Sync Kickoff",
            start: TestFixtures.date(2026, 6, 18, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 18, hour: 10, calendar: calendar)
        )

        let viewModel = TestFixtures.viewModel(
            referenceDate: june15,
            calendar: calendar,
            events: [timedLater, allDaySameDay, earlierDay]
        )

        #expect(viewModel.groupedSearchResults(query: "   ", referenceDate: june15).isEmpty)

        let sections = viewModel.groupedSearchResults(query: "sync", window: .sixMonths, referenceDate: june15)
        #expect(sections.count == 2)
        #expect(sections[0].date == TestFixtures.date(2026, 6, 18, calendar: calendar))
        #expect(sections[1].date == TestFixtures.date(2026, 6, 20, calendar: calendar))
        #expect(sections[1].events.map(\.id) == ["allday", "timed"])

        // Navigate to search result and present detail editor.
        viewModel.activeSheet = .search
        viewModel.navigateToSearchResult(timedLater)
        #expect(viewModel.activeSheet == nil)
        #expect(viewModel.selectedDate == TestFixtures.date(2026, 6, 20, calendar: calendar))
        #expect(viewModel.pendingDetailEventAfterSearch == timedLater)

        viewModel.presentPendingSearchEventIfNeeded()
        #expect(viewModel.pendingDetailEventAfterSearch == nil)
        #expect(viewModel.activeSheet == .editEvent(timedLater))
    }

    // MARK: - Deletion, Authorization & Error Handling

    @Test func deleteSelectedDayEventsRemovesMatchingEvent() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let first = TestFixtures.event(
            id: "first",
            title: "Morning",
            start: TestFixtures.date(2026, 6, 15, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        )
        let second = TestFixtures.event(
            id: "second",
            title: "Afternoon",
            start: TestFixtures.date(2026, 6, 15, hour: 14, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 15, calendar: calendar)
        )

        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar, events: [first, second])
        #expect(viewModel.selectedDayEvents.map(\.id) == ["first", "second"])

        viewModel.deleteSelectedDayEvents(at: IndexSet(integer: 0))
        #expect(viewModel.selectedDayEvents.map(\.id) == ["second"])
    }

    @Test func requestAccessAndMutationErrorsUpdateViewModelState() async {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let sample = TestFixtures.event(
            id: "stub-1",
            title: "Stubbed",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )
        let stub = StubCalendarService(
            authorizationStatus: .denied,
            requestAccessResult: false,
            fetchedEvents: [sample],
            mutationError: CalendarServiceError.accessDenied
        )

        let viewModel = CalendarViewModel(
            referenceDate: june15,
            calendar: calendar,
            calendarService: stub,
            settings: AppSettings(inMemory: true)
        )

        #expect(viewModel.hasCalendarAccess == false)
        #expect(viewModel.events.isEmpty)

        // Denied access keeps events empty.
        await viewModel.requestAccessAndLoad()
        #expect(viewModel.events.isEmpty)

        // Granted access loads events.
        stub.requestAccessResult = true
        await viewModel.requestAccessAndLoad()
        #expect(viewModel.hasCalendarAccess == true)
        #expect(viewModel.events.map(\.id) == ["stub-1"])

        // Mutation errors populate errorMessage.
        viewModel.createEvent(
            title: "Fail",
            startDate: sample.startDate,
            endDate: sample.endDate,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: nil,
            reminder: .none
        )
        #expect(viewModel.errorMessage == CalendarServiceError.accessDenied.errorDescription)

        viewModel.errorMessage = nil
        viewModel.updateEvent(
            originalEvent: sample,
            title: "Fail Update",
            startDate: sample.startDate,
            endDate: sample.endDate,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: nil,
            reminder: .none,
            span: .thisEvent
        )
        #expect(viewModel.errorMessage == CalendarServiceError.accessDenied.errorDescription)

        viewModel.errorMessage = nil
        viewModel.deleteSelectedDayEvents(at: IndexSet(integer: 0))
        #expect(viewModel.errorMessage == CalendarServiceError.accessDenied.errorDescription)
    }

    @Test func isHolidayDetectsHolidayEventsAndRespectsCalendarFilter() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar)
        let june16 = TestFixtures.date(2026, 6, 16, hour: 10, calendar: calendar)
        let june17 = TestFixtures.date(2026, 6, 17, hour: 10, calendar: calendar)
        let june18 = TestFixtures.date(2026, 6, 18, hour: 10, calendar: calendar)

        let holidayEvent = TestFixtures.event(
            id: "hol-1",
            title: "Public Holiday",
            start: TestFixtures.date(2026, 6, 16, hour: 0, calendar: calendar),
            end: TestFixtures.date(2026, 6, 17, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true,
            calendarIdentifier: SampleCalendarData.holidaysCalendar.id,
            calendarTitle: SampleCalendarData.holidaysCalendar.title,
            calendarColor: SampleCalendarData.holidaysCalendar.color,
            isHoliday: true
        )
        let workEvent = TestFixtures.event(
            id: "work-1",
            title: "Standup",
            start: TestFixtures.date(2026, 6, 18, hour: 9, calendar: calendar),
            end: TestFixtures.date(2026, 6, 18, hour: 10, calendar: calendar),
            isHoliday: false
        )

        let settings = AppSettings(inMemory: true)
        let customHolidayColor = ThemeColor(red: 0.52, green: 0.24, blue: 0.68)
        settings.holidayDateTextColor = customHolidayColor

        let mock = MockCalendarService(
            events: [holidayEvent, workEvent],
            referenceDate: june15,
            calendar: calendar
        )
        let viewModel = CalendarViewModel(
            referenceDate: june15,
            calendar: calendar,
            calendarService: mock,
            mockCalendarService: mock,
            settings: settings
        )

        #expect(viewModel.isHoliday(june15) == false)
        #expect(viewModel.isHoliday(june16) == true)
        #expect(viewModel.isHoliday(june17) == true)
        #expect(viewModel.isHoliday(june18) == false)

        // When synced (default), holiday event dot matches the custom holiday date color.
        #expect(viewModel.eventColors(for: june16) == [customHolidayColor.color])
        #expect(viewModel.eventColors(for: june18) == [SampleCalendarData.workCalendar.color])

        // When unlinked, holiday event dot falls back to the calendar's original color.
        settings.syncHolidayCalendarColor = false
        #expect(viewModel.eventColors(for: june16) == [SampleCalendarData.holidaysCalendar.color])

        // Disabling the Holidays calendar removes holiday status from those dates.
        mock.setCalendar(SampleCalendarData.holidaysCalendar.id, enabled: false)
        #expect(viewModel.isHoliday(june16) == false)
        #expect(viewModel.isHoliday(june17) == false)
    }

    @Test func readOnlyCalendarEventsCannotBeModifiedOrDeleted() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let holiday = TestFixtures.event(
            id: "holiday-1",
            eventIdentifier: "holiday-1",
            title: "Public Holiday",
            start: june15,
            end: TestFixtures.date(2026, 6, 15, hour: 23, minute: 59, calendar: calendar),
            isAllDay: true,
            calendarIdentifier: SampleCalendarData.holidaysCalendar.id,
            calendarTitle: SampleCalendarData.holidaysCalendar.title
        )

        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar, events: [holiday])
        #expect(viewModel.canModifyEvent(holiday) == false)

        viewModel.updateEvent(
            originalEvent: holiday,
            title: "Edited Holiday",
            startDate: holiday.startDate,
            endDate: holiday.endDate,
            isAllDay: true,
            location: nil,
            notes: nil,
            calendarIdentifier: holiday.calendarIdentifier,
            reminder: .none,
            span: .thisEvent
        )
        #expect(viewModel.errorMessage == CalendarServiceError.readOnlyCalendar.errorDescription)
        #expect(viewModel.selectedDayEvents.first?.title == "Public Holiday")

        viewModel.errorMessage = nil
        viewModel.deleteEvent(holiday)
        #expect(viewModel.errorMessage == CalendarServiceError.readOnlyCalendar.errorDescription)
        #expect(viewModel.selectedDayEvents.count == 1)
    }

    @Test func selectDateReloadsEventsWhenDisplayedMonthDivergedFromSelectedDate() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let juneEvent = TestFixtures.event(
            id: "jun-event",
            title: "June Event",
            start: TestFixtures.date(2026, 6, 20, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 20, hour: 11, calendar: calendar)
        )
        let viewModel = TestFixtures.viewModel(referenceDate: june15, calendar: calendar, events: [juneEvent])
        viewModel.displayMode = .month

        // Scroll far away so June is no longer in the 3-month prefetch window.
        viewModel.setDisplayedMonth(TestFixtures.date(2026, 10, 1, calendar: calendar))
        #expect(viewModel.events(for: TestFixtures.date(2026, 6, 20, calendar: calendar)).isEmpty)

        // Selecting a date in June (same month as previous selectedDate) must reload June's events.
        viewModel.selectDate(TestFixtures.date(2026, 6, 20, calendar: calendar))
        #expect(viewModel.displayedMonth == TestFixtures.date(2026, 6, 1, calendar: calendar))
        #expect(viewModel.events(for: TestFixtures.date(2026, 6, 20, calendar: calendar)).map(\.id) == ["jun-event"])
    }

    @Test func handleSceneDidBecomeActiveRefreshesAuthorizationAndEvents() {
        let calendar = TestFixtures.calendar()
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let sample = TestFixtures.event(
            id: "fg-1",
            title: "Foreground Event",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )
        let stub = StubCalendarService(
            authorizationStatus: .denied,
            requestAccessResult: false,
            fetchedEvents: [sample]
        )
        let viewModel = CalendarViewModel(
            referenceDate: june15,
            calendar: calendar,
            calendarService: stub,
            settings: AppSettings(inMemory: true)
        )

        #expect(viewModel.hasCalendarAccess == false)
        #expect(viewModel.events.isEmpty)

        // Simulates user granting Full Access in iOS Settings and returning to Kalendar.
        let tokenBefore = viewModel.todayRefreshToken
        stub.pendingAuthorizationStatus = .fullAccess
        viewModel.handleSceneDidBecomeActive()
        #expect(viewModel.hasCalendarAccess == true)
        #expect(viewModel.events.map(\.id) == ["fg-1"])
        #expect(viewModel.todayRefreshToken == tokenBefore + 1)

        // Simulates user revoking access in iOS Settings and returning to Kalendar.
        stub.pendingAuthorizationStatus = .denied
        viewModel.handleSceneDidBecomeActive()
        #expect(viewModel.hasCalendarAccess == false)
        #expect(viewModel.events.isEmpty)
    }

    @Test func selectDateInCrossYearSameWeekDoesNotReloadEvents() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let dec31 = TestFixtures.date(2026, 12, 31, calendar: calendar)
        let jan1 = TestFixtures.date(2027, 1, 1, calendar: calendar)
        let jan3 = TestFixtures.date(2027, 1, 3, calendar: calendar)

        let stub = StubCalendarService(authorizationStatus: .fullAccess, requestAccessResult: true)
        let settings = AppSettings(inMemory: true)
        settings.defaultLaunchView = .week

        let viewModel = CalendarViewModel(
            referenceDate: dec31,
            calendar: calendar,
            calendarService: stub,
            settings: settings
        )

        let fetchesAfterInit = stub.fetchEventsCallCount
        // Dec 31, 2026 and Jan 1, 2027 share the same week (Dec 27, 2026 – Jan 2, 2027).
        viewModel.selectDate(jan1)
        #expect(stub.fetchEventsCallCount == fetchesAfterInit)

        // Jan 3, 2027 starts the next week and must trigger a reload.
        viewModel.selectDate(jan3)
        #expect(stub.fetchEventsCallCount == fetchesAfterInit + 1)
    }
}
