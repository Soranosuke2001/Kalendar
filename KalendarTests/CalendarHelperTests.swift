//
//  CalendarHelperTests.swift
//  KalendarTests
//

import CoreGraphics
import Foundation
import Testing
@testable import Kalendar

@MainActor
struct CalendarHelperTests {
    @Test func headerLabelsCoverYearMonthAndSelectedDayVariants() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)

        // Same-month date (Jun 15, 2026)
        let june15 = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let juneMonth = TestFixtures.date(2026, 6, 1, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .month,
            displayedMonth: juneMonth,
            selectedDate: june15,
            calendar: calendar
        ) == "June")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .month,
            selectedDate: june15,
            calendar: calendar
        ) == "")
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: juneMonth,
            selectedDate: june15,
            calendar: calendar
        ) == "June")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .week,
            selectedDate: june15,
            calendar: calendar
        ) == "15")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2026,
            selectedDate: june15,
            calendar: calendar
        ) == "2026")

        // Cross-month same-year week (Jun 28 – Jul 4, 2026): reflects selected date (Jul 1, 2026)
        let july1 = TestFixtures.date(2026, 7, 1, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: TestFixtures.date(2026, 7, 1, calendar: calendar),
            selectedDate: july1,
            calendar: calendar
        ) == "July")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .week,
            selectedDate: july1,
            calendar: calendar
        ) == "1")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2026,
            selectedDate: july1,
            calendar: calendar
        ) == "2026")

        // Cross-year week (Dec 27, 2026 – Jan 2, 2027): reflects selected date on either side of rollover
        let dec30 = TestFixtures.date(2026, 12, 30, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: TestFixtures.date(2026, 12, 1, calendar: calendar),
            selectedDate: dec30,
            calendar: calendar
        ) == "December")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .week,
            selectedDate: dec30,
            calendar: calendar
        ) == "30")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2026,
            selectedDate: dec30,
            calendar: calendar
        ) == "2026")

        let jan1 = TestFixtures.date(2027, 1, 1, calendar: calendar)
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: TestFixtures.date(2027, 1, 1, calendar: calendar),
            selectedDate: jan1,
            calendar: calendar
        ) == "January")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .week,
            selectedDate: jan1,
            calendar: calendar
        ) == "1")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .week,
            displayedYear: 2027,
            selectedDate: jan1,
            calendar: calendar
        ) == "2027")

        // Year mode omits month and day labels and shows the single year
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .year,
            displayedMonth: juneMonth,
            selectedDate: june15,
            calendar: calendar
        ) == "")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .year,
            selectedDate: june15,
            calendar: calendar
        ) == "")
        #expect(CalendarDateHelper.headerYearLabel(
            displayMode: .year,
            displayedYear: 2026,
            selectedDate: june15,
            calendar: calendar
        ) == "2026")
    }

    @Test func japaneseLanguageFormatsHeaderMonthAndWeekdaysInJapanese() {
        let base = TestFixtures.calendar(firstWeekday: 1)
        let japaneseCalendar = AppLanguage.japanese.configuredCalendar(from: base)
        let june15 = TestFixtures.date(2026, 6, 15, calendar: japaneseCalendar)
        let juneMonth = TestFixtures.date(2026, 6, 1, calendar: japaneseCalendar)

        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .month,
            displayedMonth: juneMonth,
            selectedDate: june15,
            calendar: japaneseCalendar
        ) == "6月")
        #expect(CalendarDateHelper.headerMonthLabel(
            displayMode: .week,
            displayedMonth: juneMonth,
            selectedDate: june15,
            calendar: japaneseCalendar
        ) == "6月")
        #expect(CalendarDateHelper.headerDayLabel(
            displayMode: .week,
            selectedDate: june15,
            calendar: japaneseCalendar
        ) == "15")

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

    @Test func weekAndDayWindowsGenerateContiguousDatesAcrossYearRollover() {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let dec31 = TestFixtures.date(2026, 12, 31, hour: 15, calendar: calendar)

        // Week containing Thu Dec 31, 2026 starts Sun Dec 27, 2026.
        let weekStart = CalendarDateHelper.weekStart(for: dec31, calendar: calendar)
        #expect(weekStart == TestFixtures.date(2026, 12, 27, calendar: calendar))

        let weeks = CalendarDateHelper.weekWindow(centeredOn: dec31, radius: 1, calendar: calendar)
        #expect(weeks == [
            TestFixtures.date(2026, 12, 20, calendar: calendar),
            TestFixtures.date(2026, 12, 27, calendar: calendar),
            TestFixtures.date(2027, 1, 3, calendar: calendar)
        ])

        let days = CalendarDateHelper.dayWindow(centeredOn: dec31, radius: 1, calendar: calendar)
        #expect(days == [
            TestFixtures.date(2026, 12, 30, calendar: calendar),
            TestFixtures.date(2026, 12, 31, calendar: calendar),
            TestFixtures.date(2027, 1, 1, calendar: calendar)
        ])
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

    @Test func timelineLayoutEngineFiltersOutOfDayEvents() {
        let calendar = TestFixtures.calendar()
        let day = TestFixtures.date(2026, 6, 15, calendar: calendar)

        let endedAtStart = TestFixtures.event(
            id: "ended-at-start",
            title: "Ended Midnight",
            start: TestFixtures.date(2026, 6, 14, hour: 22, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 0, calendar: calendar)
        )
        let startedAtEnd = TestFixtures.event(
            id: "started-at-end",
            title: "Starts Tomorrow",
            start: TestFixtures.date(2026, 6, 16, hour: 0, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 1, calendar: calendar)
        )
        let zeroTomorrow = TestFixtures.event(
            id: "zero-tomorrow",
            title: "Zero Tomorrow",
            start: TestFixtures.date(2026, 6, 16, hour: 0, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 0, calendar: calendar)
        )
        let inDay = TestFixtures.event(
            id: "in-day",
            title: "In Day",
            start: TestFixtures.date(2026, 6, 15, hour: 10, calendar: calendar),
            end: TestFixtures.date(2026, 6, 15, hour: 11, calendar: calendar)
        )

        let layouts = TimelineLayoutEngine.layout(
            events: [endedAtStart, startedAtEnd, zeroTomorrow, inDay],
            for: day,
            calendar: calendar
        )
        #expect(layouts.map(\.id) == ["in-day"])
    }

    @Test func timelineLayoutEngineHandlesDSTSpringForwardAndFallBackHeights() {
        let pacific = TestFixtures.calendar(timeZoneIdentifier: "America/Los_Angeles", firstWeekday: 1)
        let hourHeight: CGFloat = 60

        // Spring-forward day (2026-03-08): 1:00 AM -> 4:00 AM visually spans 3 grid hours (180pt - 2pt).
        let springDay = TestFixtures.date(2026, 3, 8, calendar: pacific)
        let springStart = TestFixtures.date(2026, 3, 8, hour: 1, calendar: pacific)
        let springEnd = TestFixtures.date(2026, 3, 8, hour: 4, calendar: pacific)
        #expect(TimelineLayoutEngine.yOffset(for: springStart, on: springDay, calendar: pacific, hourHeight: hourHeight) == 60)
        #expect(TimelineLayoutEngine.yOffset(for: springEnd, on: springDay, calendar: pacific, hourHeight: hourHeight) == 240)
        #expect(TimelineLayoutEngine.blockHeight(start: springStart, end: springEnd, on: springDay, calendar: pacific, hourHeight: hourHeight) == 178)

        // Fall-back day (2026-11-01): 1:00 AM -> 3:00 AM visually spans 2 grid hours (120pt - 2pt), not 3 elapsed hours.
        let fallDay = TestFixtures.date(2026, 11, 1, calendar: pacific)
        let fallStart = TestFixtures.date(2026, 11, 1, hour: 1, calendar: pacific)
        let fallEnd = TestFixtures.date(2026, 11, 1, hour: 3, calendar: pacific)
        #expect(TimelineLayoutEngine.yOffset(for: fallStart, on: fallDay, calendar: pacific, hourHeight: hourHeight) == 60)
        #expect(TimelineLayoutEngine.yOffset(for: fallEnd, on: fallDay, calendar: pacific, hourHeight: hourHeight) == 180)
        #expect(TimelineLayoutEngine.blockHeight(start: fallStart, end: fallEnd, on: fallDay, calendar: pacific, hourHeight: hourHeight) == 118)
    }

    @Test func dateRangeChunksSplitsMultiYearRangesWithinCap() {
        let calendar = TestFixtures.calendar()
        let start = TestFixtures.date(2024, 6, 15, hour: 12, calendar: calendar)
        let end = TestFixtures.date(2028, 6, 15, hour: 12, calendar: calendar)

        // Empty or reversed ranges produce no chunks.
        #expect(CalendarDateHelper.dateRangeChunks(from: end, to: start, maxYears: 3, calendar: calendar).isEmpty)
        #expect(CalendarDateHelper.dateRangeChunks(from: start, to: start, maxYears: 3, calendar: calendar).isEmpty)

        // 4-year range (±2 Years search window) splits into [2024..2027, 2027..2028].
        let chunks = CalendarDateHelper.dateRangeChunks(from: start, to: end, maxYears: 3, calendar: calendar)
        #expect(chunks.count == 2)
        #expect(chunks[0].start == start)
        #expect(chunks[0].end == TestFixtures.date(2027, 6, 15, hour: 12, calendar: calendar))
        #expect(chunks[1].start == chunks[0].end)
        #expect(chunks[1].end == end)

        // Short range stays a single chunk.
        let shortEnd = TestFixtures.date(2025, 6, 15, hour: 12, calendar: calendar)
        let singleChunk = CalendarDateHelper.dateRangeChunks(from: start, to: shortEnd, maxYears: 3, calendar: calendar)
        #expect(singleChunk.count == 1)
        #expect(singleChunk[0].start == start)
        #expect(singleChunk[0].end == shortEnd)
    }

    @Test func timelineTransitionDirectionAndOffsetsMatchChronologyAndReduceMotion() {
        let calendar = TestFixtures.calendar()
        let dec31Morning = TestFixtures.date(2026, 12, 31, hour: 9, calendar: calendar)
        let dec31Evening = TestFixtures.date(2026, 12, 31, hour: 21, calendar: calendar)
        let nextWeek = TestFixtures.date(2027, 1, 7, hour: 9, calendar: calendar)
        let prevWeek = TestFixtures.date(2026, 12, 24, hour: 9, calendar: calendar)

        #expect(TimelineTransitionDirection.between(from: dec31Morning, to: dec31Evening, calendar: calendar) == nil)
        #expect(TimelineTransitionDirection.between(from: dec31Morning, to: nextWeek, calendar: calendar) == .forward)
        #expect(TimelineTransitionDirection.between(from: dec31Morning, to: prevWeek, calendar: calendar) == .backward)

        // Forward: incoming enters from trailing (+32 -> 0); outgoing exits toward leading (0 -> -32).
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 0, isIncoming: true, slideDistance: 32, reduceMotion: false) == 32)
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 0.5, isIncoming: true, slideDistance: 32, reduceMotion: false) == 16)
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 1, isIncoming: true, slideDistance: 32, reduceMotion: false) == 0)
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 0, isIncoming: false, slideDistance: 32, reduceMotion: false) == 0)
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 0.5, isIncoming: false, slideDistance: 32, reduceMotion: false) == -16)
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 1, isIncoming: false, slideDistance: 32, reduceMotion: false) == -32)

        // Backward: incoming enters from leading (-32 -> 0); outgoing exits toward trailing (0 -> +32).
        #expect(TimelineTransitionDirection.backward.horizontalOffset(progress: 0, isIncoming: true, slideDistance: 32, reduceMotion: false) == -32)
        #expect(TimelineTransitionDirection.backward.horizontalOffset(progress: 1, isIncoming: true, slideDistance: 32, reduceMotion: false) == 0)
        #expect(TimelineTransitionDirection.backward.horizontalOffset(progress: 0, isIncoming: false, slideDistance: 32, reduceMotion: false) == 0)
        #expect(TimelineTransitionDirection.backward.horizontalOffset(progress: 1, isIncoming: false, slideDistance: 32, reduceMotion: false) == 32)

        // Reduce motion disables horizontal translation completely while preserving opacity crossfade.
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 0, isIncoming: true, slideDistance: 32, reduceMotion: true) == 0)
        #expect(TimelineTransitionDirection.backward.horizontalOffset(progress: 1, isIncoming: false, slideDistance: 32, reduceMotion: true) == 0)

        // Clamping and opacity crossfade.
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: -0.5, isIncoming: true, slideDistance: 32, reduceMotion: false) == 32)
        #expect(TimelineTransitionDirection.forward.horizontalOffset(progress: 1.5, isIncoming: false, slideDistance: 32, reduceMotion: false) == -32)
        #expect(TimelineTransitionDirection.opacity(progress: 0, isIncoming: true) == 0)
        #expect(TimelineTransitionDirection.opacity(progress: 1, isIncoming: true) == 1)
        #expect(TimelineTransitionDirection.opacity(progress: 0, isIncoming: false) == 1)
        #expect(TimelineTransitionDirection.opacity(progress: 1, isIncoming: false) == 0)
        #expect(TimelineTransitionDirection.opacity(progress: 1.5, isIncoming: true) == 1)
        #expect(TimelineTransitionDirection.opacity(progress: -0.5, isIncoming: false) == 1)
    }

    @Test func timelineLayoutEngineInitialScrollHourCoversTodayEarliestEventAndFallback() {
        let calendar = TestFixtures.calendar()
        let today = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let tomorrow = TestFixtures.date(2026, 6, 16, calendar: calendar)

        // Today scrolls to one hour before referenceNow, clamped at 0.
        let afternoonNow = TestFixtures.date(2026, 6, 15, hour: 14, minute: 30, calendar: calendar)
        #expect(TimelineLayoutEngine.initialScrollHour(for: today, layouts: [], calendar: calendar, referenceNow: afternoonNow) == 13)

        let midnightNow = TestFixtures.date(2026, 6, 15, hour: 0, minute: 20, calendar: calendar)
        #expect(TimelineLayoutEngine.initialScrollHour(for: today, layouts: [], calendar: calendar, referenceNow: midnightNow) == 0)

        // Non-today with timed events scrolls to one hour before the earliest event.
        let morningEvent = TestFixtures.event(
            id: "morning",
            title: "Standup",
            start: TestFixtures.date(2026, 6, 16, hour: 11, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 12, calendar: calendar)
        )
        let afternoonEvent = TestFixtures.event(
            id: "afternoon",
            title: "Demo",
            start: TestFixtures.date(2026, 6, 16, hour: 15, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 16, calendar: calendar)
        )
        let layouts = TimelineLayoutEngine.layout(
            events: [afternoonEvent, morningEvent],
            for: tomorrow,
            calendar: calendar
        )
        #expect(TimelineLayoutEngine.initialScrollHour(for: tomorrow, layouts: layouts, calendar: calendar, referenceNow: afternoonNow) == 10)

        // Overnight event clamped to midnight clamps initial scroll hour to 0.
        let overnight = TestFixtures.event(
            id: "overnight",
            title: "Red-Eye",
            start: TestFixtures.date(2026, 6, 15, hour: 23, calendar: calendar),
            end: TestFixtures.date(2026, 6, 16, hour: 2, calendar: calendar)
        )
        let overnightLayouts = TimelineLayoutEngine.layout(events: [overnight], for: tomorrow, calendar: calendar)
        #expect(TimelineLayoutEngine.initialScrollHour(for: tomorrow, layouts: overnightLayouts, calendar: calendar, referenceNow: afternoonNow) == 0)

        // Empty non-today defaults to 8 AM.
        #expect(TimelineLayoutEngine.initialScrollHour(for: tomorrow, layouts: [], calendar: calendar, referenceNow: afternoonNow) == 8)
    }
}
