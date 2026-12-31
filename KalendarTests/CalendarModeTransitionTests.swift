//
//  CalendarModeTransitionTests.swift
//  KalendarTests
//

import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import Kalendar

@MainActor
struct CalendarModeTransitionTests {
    @Test func displayModeHierarchyOrdersYearMonthDay() {
        #expect(CalendarDisplayMode.year.hierarchyDepth == 0)
        #expect(CalendarDisplayMode.month.hierarchyDepth == 1)
        #expect(CalendarDisplayMode.week.hierarchyDepth == 2)
    }

    @Test func resolveReturnsNilWhenModesMatch() {
        let calendar = TestFixtures.calendar()
        let date = TestFixtures.date(2026, 12, 31, calendar: calendar)
        let monthStart = TestFixtures.date(2026, 12, 1, calendar: calendar)

        for mode in CalendarDisplayMode.allCases {
            let spec = CalendarModeTransitionSpec.resolve(
                from: mode,
                to: mode,
                displayedMonth: monthStart,
                selectedDate: date,
                calendar: calendar
            )
            #expect(spec == nil)
        }
    }

    @Test func resolveDeterminesDirectionAndStyleForAllModePairs() throws {
        let calendar = TestFixtures.calendar()
        let date = TestFixtures.date(2026, 6, 15, calendar: calendar)
        let monthStart = TestFixtures.date(2026, 6, 1, calendar: calendar)

        let expected: [(CalendarDisplayMode, CalendarDisplayMode, CalendarZoomDirection, CalendarTransitionStyle)] = [
            (.year, .month, .zoomIn, .yearGridZoom),
            (.month, .year, .zoomOut, .yearGridZoom),
            (.month, .week, .zoomIn, .monthWeekZoom),
            (.week, .month, .zoomOut, .monthWeekZoom),
            (.year, .week, .zoomIn, .yearGridZoom),
            (.week, .year, .zoomOut, .yearGridZoom)
        ]

        for (from, to, expectedDirection, expectedStyle) in expected {
            let spec = try #require(
                CalendarModeTransitionSpec.resolve(
                    from: from,
                    to: to,
                    displayedMonth: monthStart,
                    selectedDate: date,
                    calendar: calendar
                )
            )
            #expect(spec.direction == expectedDirection)
            #expect(spec.style == expectedStyle)
        }
    }

    @Test func monthWeekRowMatchesVisibleRowAndHonorsWeekStart() {
        // December 2026 starts on Tuesday (Dec 1 = Tue).
        // Sunday-first grid:
        // Row 0: Nov 29, Nov 30, Dec 1..5
        // Row 1: Dec 6..12
        // Row 2: Dec 13..19
        // Row 3: Dec 20..26
        // Row 4: Dec 27..31, Jan 1, Jan 2
        let sundayCalendar = TestFixtures.calendar(firstWeekday: 1)
        let decMonth = TestFixtures.date(2026, 12, 1, calendar: sundayCalendar)

        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2026, 12, 1, calendar: sundayCalendar),
            in: decMonth,
            calendar: sundayCalendar
        ) == 0)
        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2026, 12, 6, calendar: sundayCalendar),
            in: decMonth,
            calendar: sundayCalendar
        ) == 1)
        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2026, 12, 31, calendar: sundayCalendar),
            in: decMonth,
            calendar: sundayCalendar
        ) == 4)

        // Padding dates outside the month are not rendered as visible cells and return nil.
        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2026, 11, 30, calendar: sundayCalendar),
            in: decMonth,
            calendar: sundayCalendar
        ) == nil)
        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2027, 1, 1, calendar: sundayCalendar),
            in: decMonth,
            calendar: sundayCalendar
        ) == nil)

        // Monday-first grid: Dec 6 (Sunday) stays in Row 0 (Nov 30, Dec 1..6) instead of Row 1.
        let mondayCalendar = TestFixtures.calendar(firstWeekday: 2)
        let decMonthMonday = TestFixtures.date(2026, 12, 1, calendar: mondayCalendar)
        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2026, 12, 6, calendar: mondayCalendar),
            in: decMonthMonday,
            calendar: mondayCalendar
        ) == 0)
        #expect(CalendarDateHelper.monthWeekRow(
            for: TestFixtures.date(2026, 12, 7, calendar: mondayCalendar),
            in: decMonthMonday,
            calendar: mondayCalendar
        ) == 1)
    }

    @Test func yearGridAnchorsProgressAcrossColumnsAndRows() {
        let janRect = CalendarModeTransitionSpec.defaultYearCellRect(forMonthNumber: 1)
        let febRect = CalendarModeTransitionSpec.defaultYearCellRect(forMonthNumber: 2)
        let marRect = CalendarModeTransitionSpec.defaultYearCellRect(forMonthNumber: 3)
        let decRect = CalendarModeTransitionSpec.defaultYearCellRect(forMonthNumber: 12)

        // Row 0 shares minY and increases horizontally from Jan -> Feb -> Mar.
        #expect(abs(janRect.minY - febRect.minY) < 0.0001)
        #expect(abs(febRect.minY - marRect.minY) < 0.0001)
        #expect(janRect.midX < febRect.midX)
        #expect(febRect.midX < marRect.midX)
        #expect(abs(febRect.midX - 0.5) < 0.0001)

        // Mar and Dec share column 2 while Dec sits on row 3 below Mar.
        #expect(abs(marRect.midX - decRect.midX) < 0.0001)
        #expect(decRect.midY > marRect.midY)

        // Fixed-point anchor for center column stays centered at x = 0.5.
        let centerAnchor = CalendarModeTransitionSpec.fixedPointAnchor(
            forCellCenter: CGPoint(x: febRect.midX, y: febRect.midY),
            miniScale: febRect.width
        )
        #expect(abs(centerAnchor.x - 0.5) < 0.0001)
    }

    @Test func yearToMonthAndMonthToYearTransformsAreExactReverses() throws {
        let calendar = TestFixtures.calendar()
        let augMonth = TestFixtures.date(2026, 8, 1, calendar: calendar)
        let aug15 = TestFixtures.date(2026, 8, 15, calendar: calendar)

        let forward = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .year,
                to: .month,
                displayedMonth: augMonth,
                selectedDate: aug15,
                calendar: calendar
            )
        )
        let reverse = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .month,
                to: .year,
                displayedMonth: augMonth,
                selectedDate: aug15,
                calendar: calendar
            )
        )

        #expect(forward.yearGridAnchor == reverse.yearGridAnchor)
        #expect(forward.yearMiniScale == reverse.yearMiniScale)

        let forwardOutgoingEnd = forward.transform(for: .outgoing, isComplete: true, containerHeight: 700, reduceMotion: false)
        let forwardIncomingStart = forward.transform(for: .incoming, isComplete: false, containerHeight: 700, reduceMotion: false)
        let reverseOutgoingEnd = reverse.transform(for: .outgoing, isComplete: true, containerHeight: 700, reduceMotion: false)
        let reverseIncomingStart = reverse.transform(for: .incoming, isComplete: false, containerHeight: 700, reduceMotion: false)

        // Forward: Year expands (> 1), Month grows from miniScale (< 1).
        #expect(forwardOutgoingEnd.scale > 2.0)
        #expect(forwardIncomingStart.scale < 0.5)
        #expect(abs(forwardOutgoingEnd.scale * forwardIncomingStart.scale - 1.0) < 0.0001)

        // Reverse: Month shrinks to forwardIncomingStart.scale; Year shrinks from forwardOutgoingEnd.scale.
        #expect(abs(reverseOutgoingEnd.scale - forwardIncomingStart.scale) < 0.0001)
        #expect(abs(reverseIncomingStart.scale - forwardOutgoingEnd.scale) < 0.0001)
        #expect(reverseOutgoingEnd.anchor == forwardIncomingStart.anchor)
        #expect(reverseIncomingStart.anchor == forwardOutgoingEnd.anchor)
    }

    @Test func monthToDayAndDayToMonthTransformsAreExactReversesAnchoredOnSelectedWeek() throws {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let decMonth = TestFixtures.date(2026, 12, 1, calendar: calendar)
        let dec31 = TestFixtures.date(2026, 12, 31, calendar: calendar) // Row 4

        let forward = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .month,
                to: .week,
                displayedMonth: decMonth,
                selectedDate: dec31,
                calendar: calendar
            )
        )
        let reverse = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .week,
                to: .month,
                displayedMonth: TestFixtures.date(2026, 1, 1, calendar: calendar), // Day -> Month aligns to selectedDate's month
                selectedDate: dec31,
                calendar: calendar
            )
        )

        #expect(forward.weekRowIndex == 4)
        #expect(reverse.weekRowIndex == 4)

        let expectedCenterY = CalendarModeTransitionSpec.monthRowZeroCenterY
            + 4 * CalendarModeTransitionSpec.monthRowPitch
        let expectedDelta = expectedCenterY - CalendarModeTransitionSpec.defaultDayWeekStripCenterY
        let containerHeight: CGFloat = 700

        let forwardOutgoingEnd = forward.transform(for: .outgoing, isComplete: true, containerHeight: containerHeight, reduceMotion: false)
        let forwardIncomingStart = forward.transform(for: .incoming, isComplete: false, containerHeight: containerHeight, reduceMotion: false)
        let forwardIncomingEnd = forward.transform(for: .incoming, isComplete: true, containerHeight: containerHeight, reduceMotion: false)
        let reverseOutgoingEnd = reverse.transform(for: .outgoing, isComplete: true, containerHeight: containerHeight, reduceMotion: false)
        let reverseIncomingStart = reverse.transform(for: .incoming, isComplete: false, containerHeight: containerHeight, reduceMotion: false)

        // Month -> Day: Month zooms 2x into row 4 and lifts upward by -expectedDelta;
        // Day emerges scaled down (0.5x) at +expectedDelta clipped strictly to its week strip.
        #expect(abs(forwardOutgoingEnd.offsetY - (-expectedDelta)) < 0.0001)
        #expect(abs(forwardIncomingStart.offsetY - expectedDelta) < 0.0001)
        #expect(abs(forwardOutgoingEnd.scale - 2.0) < 0.0001)
        #expect(abs(forwardIncomingStart.scale - 0.5) < 0.0001)
        #expect(abs(forwardIncomingStart.clipTopInset - CalendarModeTransitionSpec.defaultDayWeekStripTop) < 0.0001)
        #expect(abs(forwardIncomingStart.clipBottomInset - (containerHeight - CalendarModeTransitionSpec.defaultDayWeekStripBottom)) < 0.0001)
        #expect(forwardIncomingEnd.clipTopInset == 0)
        #expect(forwardIncomingEnd.clipBottomInset == 0)

        // Day -> Month: Exact reverse geometry including aperture clip insets.
        #expect(abs(reverseOutgoingEnd.offsetY - forwardIncomingStart.offsetY) < 0.0001)
        #expect(abs(reverseIncomingStart.offsetY - forwardOutgoingEnd.offsetY) < 0.0001)
        #expect(abs(reverseOutgoingEnd.scale - forwardIncomingStart.scale) < 0.0001)
        #expect(abs(reverseIncomingStart.scale - forwardOutgoingEnd.scale) < 0.0001)
        #expect(abs(reverseOutgoingEnd.clipTopInset - forwardIncomingStart.clipTopInset) < 0.0001)
        #expect(abs(reverseOutgoingEnd.clipBottomInset - forwardIncomingStart.clipBottomInset) < 0.0001)
        #expect(reverseOutgoingEnd.anchor == forwardIncomingStart.anchor)
        #expect(reverseIncomingStart.anchor == forwardOutgoingEnd.anchor)
    }

    @Test func monthToDayUsesMeasuredRowCenterAndDayWeekStripFrame() throws {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let decMonth = TestFixtures.date(2026, 12, 1, calendar: calendar)
        let dec15 = TestFixtures.date(2026, 12, 15, calendar: calendar)
        let measuredStrip = CGRect(x: 0, y: 40, width: 390, height: 80) // midY = 80, maxY = 120

        let spec = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .month,
                to: .week,
                displayedMonth: decMonth,
                selectedDate: dec15,
                calendar: calendar,
                measuredMonthWeekCenterY: 220,
                measuredDayWeekStripFrame: measuredStrip
            )
        )

        let incomingStart = spec.transform(for: .incoming, isComplete: false, containerHeight: 700, reduceMotion: false)
        // delta = 220 - 80 = 140
        #expect(abs(incomingStart.offsetY - 140) < 0.0001)
        #expect(abs(incomingStart.clipTopInset - 40) < 0.0001)
        #expect(abs(incomingStart.clipBottomInset - (700 - 120)) < 0.0001)
    }

    @Test func monthToDayFallsBackToRowZeroWhenSelectedDateIsOutsideDisplayedMonth() throws {
        let calendar = TestFixtures.calendar(firstWeekday: 1)
        let marchMonth = TestFixtures.date(2027, 3, 1, calendar: calendar)
        let dec31 = TestFixtures.date(2026, 12, 31, calendar: calendar)

        let spec = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .month,
                to: .week,
                displayedMonth: marchMonth,
                selectedDate: dec31,
                calendar: calendar,
                measuredMonthWeekCenterY: 290 // Ignored when selectedDate is not in displayedMonth
            )
        )
        #expect(spec.weekRowIndex == 0)
        let expectedRowZeroDelta = CalendarModeTransitionSpec.monthRowZeroCenterY
            - CalendarModeTransitionSpec.defaultDayWeekStripCenterY
        let outgoingEnd = spec.transform(for: .outgoing, isComplete: true, containerHeight: 700, reduceMotion: false)
        #expect(abs(outgoingEnd.offsetY - (-expectedRowZeroDelta)) < 0.0001)
    }

    @Test func directYearAndDayTransitionsZoomAroundTargetMonth() throws {
        let calendar = TestFixtures.calendar()
        let janMonth = TestFixtures.date(2026, 1, 1, calendar: calendar)
        let oct12 = TestFixtures.date(2026, 10, 12, calendar: calendar)

        // Day -> Year uses selectedDate's month (October, row 3, col 0), even if displayedMonth lagged.
        let dayToYear = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .week,
                to: .year,
                displayedMonth: janMonth,
                selectedDate: oct12,
                calendar: calendar
            )
        )
        let octMonthToYear = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .month,
                to: .year,
                displayedMonth: TestFixtures.date(2026, 10, 1, calendar: calendar),
                selectedDate: oct12,
                calendar: calendar
            )
        )

        #expect(dayToYear.direction == .zoomOut)
        #expect(dayToYear.style == .yearGridZoom)
        #expect(dayToYear.yearGridAnchor == octMonthToYear.yearGridAnchor)
    }

    @Test func measuredSourceMonthRectOverridesDefaultGridAnchor() throws {
        let calendar = TestFixtures.calendar()
        let container = CGSize(width: 400, height: 800)
        let tappedFrame = CGRect(x: 260, y: 520, width: 120, height: 160)
        let normalized = try #require(CalendarNormalizedRect(frame: tappedFrame, in: container))

        let spec = try #require(
            CalendarModeTransitionSpec.resolve(
                from: .year,
                to: .month,
                displayedMonth: TestFixtures.date(2026, 1, 1, calendar: calendar),
                selectedDate: TestFixtures.date(2026, 1, 1, calendar: calendar),
                calendar: calendar,
                sourceMonthRect: normalized
            )
        )

        #expect(abs(spec.yearMiniScale - 0.30) < 0.0001)
        #expect(spec.yearGridAnchor.x > 0.7)
        #expect(spec.yearGridAnchor.y > 0.7)
    }

    @Test func reduceMotionUsesPureOpacityCrossfadeWithoutScaleOrOffset() throws {
        let calendar = TestFixtures.calendar()
        let decMonth = TestFixtures.date(2026, 12, 1, calendar: calendar)
        let dec31 = TestFixtures.date(2026, 12, 31, calendar: calendar)

        let pairs: [(CalendarDisplayMode, CalendarDisplayMode)] = [
            (.year, .month),
            (.month, .year),
            (.month, .week),
            (.week, .month),
            (.year, .week),
            (.week, .year)
        ]

        for (from, to) in pairs {
            let spec = try #require(
                CalendarModeTransitionSpec.resolve(
                    from: from,
                    to: to,
                    displayedMonth: decMonth,
                    selectedDate: dec31,
                    calendar: calendar
                )
            )
            let outStart = spec.transform(for: .outgoing, isComplete: false, containerHeight: 700, reduceMotion: true)
            let outEnd = spec.transform(for: .outgoing, isComplete: true, containerHeight: 700, reduceMotion: true)
            let inStart = spec.transform(for: .incoming, isComplete: false, containerHeight: 700, reduceMotion: true)
            let inEnd = spec.transform(for: .incoming, isComplete: true, containerHeight: 700, reduceMotion: true)

            for transform in [outStart, outEnd, inStart, inEnd] {
                #expect(transform.scale == 1)
                #expect(transform.offsetY == 0)
                #expect(transform.clipTopInset == 0)
                #expect(transform.clipBottomInset == 0)
            }
            #expect(outStart.opacity == 1)
            #expect(outEnd.opacity == 0)
            #expect(inStart.opacity == 0)
            #expect(inEnd.opacity == 1)
        }
    }

    @Test func modeParameterizedHeaderLabelsStayStableWhenDisplayModeChanges() {
        let calendar = TestFixtures.calendar()
        let referenceDate = TestFixtures.date(2026, 12, 31, calendar: calendar)
        let viewModel = TestFixtures.viewModel(referenceDate: referenceDate, calendar: calendar)

        viewModel.displayMode = .year

        // Even while live displayMode is .year, requesting .month or .week headers preserves their text
        // so outgoing transition views never blank out mid-animation.
        #expect(viewModel.headerMonthLabel == "")
        #expect(viewModel.headerMonthLabel(for: .month) == "December")
        #expect(viewModel.headerDayLabel(for: .month) == "")
        #expect(viewModel.headerYearLabel(for: .month) == "2026")

        #expect(viewModel.headerMonthLabel(for: .week) == "December")
        #expect(viewModel.headerDayLabel(for: .week) == "31")
        #expect(viewModel.headerYearLabel(for: .week) == "2026")
    }
}
