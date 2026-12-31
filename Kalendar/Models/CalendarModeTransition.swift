//
//  CalendarModeTransition.swift
//  Kalendar
//

import CoreGraphics
import Foundation
import SwiftUI

nonisolated enum CalendarModeCoordinateSpace {
    nonisolated static let name = "calendarModeContainer"
}

enum CalendarZoomDirection: Equatable {
    case zoomIn
    case zoomOut
}

enum CalendarTransitionStyle: Equatable {
    /// Year ↔ Month and Year ↔ Day: focal zoom anchored on a month cell in the 4×3 Year grid.
    case yearGridZoom
    /// Month ↔ Day: focal zoom anchored on the selected date's week row in the Month grid.
    case monthWeekZoom
}

enum CalendarLayerRole: Equatable {
    case outgoing
    case incoming
}

struct CalendarNormalizedRect: Equatable {
    let minX: CGFloat
    let minY: CGFloat
    let width: CGFloat
    let height: CGFloat

    var midX: CGFloat { minX + width / 2 }
    var midY: CGFloat { minY + height / 2 }

    init(minX: CGFloat, minY: CGFloat, width: CGFloat, height: CGFloat) {
        self.minX = minX
        self.minY = minY
        self.width = width
        self.height = height
    }

    init?(frame: CGRect, in containerSize: CGSize) {
        guard containerSize.width > 0,
              containerSize.height > 0,
              frame.width > 0,
              frame.height > 0 else {
            return nil
        }
        self.minX = frame.minX / containerSize.width
        self.minY = frame.minY / containerSize.height
        self.width = frame.width / containerSize.width
        self.height = frame.height / containerSize.height
    }
}

struct CalendarLayerTransform: Equatable {
    let scale: CGFloat
    let anchor: UnitPoint
    let offsetY: CGFloat
    let opacity: Double
    let clipTopInset: CGFloat
    let clipBottomInset: CGFloat

    init(
        scale: CGFloat,
        anchor: UnitPoint,
        offsetY: CGFloat,
        opacity: Double,
        clipTopInset: CGFloat = 0,
        clipBottomInset: CGFloat = 0
    ) {
        self.scale = scale
        self.anchor = anchor
        self.offsetY = offsetY
        self.opacity = opacity
        self.clipTopInset = clipTopInset
        self.clipBottomInset = clipBottomInset
    }

    static let identity = CalendarLayerTransform(
        scale: 1,
        anchor: .center,
        offsetY: 0,
        opacity: 1
    )
}

struct CalendarModeTransitionSpec: Equatable {
    static let minYearMiniScale: CGFloat = 0.26
    static let maxYearMiniScale: CGFloat = 0.44

    /// Fallback layout metrics matching CalendarView + CalendarGridView + WeekTimelineView
    /// when live measured geometry is unavailable.
    static let monthRowPitch: CGFloat = 53
    static let monthRowZeroCenterY: CGFloat = 75
    static let defaultDayWeekStripTop: CGFloat = 35
    static let defaultDayWeekStripBottom: CGFloat = 109
    static let defaultDayWeekStripCenterY: CGFloat = 71
    static let monthWeekZoomScale: CGFloat = 2.0

    let from: CalendarDisplayMode
    let to: CalendarDisplayMode
    let direction: CalendarZoomDirection
    let style: CalendarTransitionStyle
    let yearGridAnchor: UnitPoint
    let yearMiniScale: CGFloat
    let weekRowIndex: Int
    let monthWeekCenterY: CGFloat
    let dayWeekStripTop: CGFloat
    let dayWeekStripBottom: CGFloat
    let dayWeekStripCenterY: CGFloat

    static func resolve(
        from: CalendarDisplayMode,
        to: CalendarDisplayMode,
        displayedMonth: Date,
        selectedDate: Date,
        calendar: Calendar,
        sourceMonthRect: CalendarNormalizedRect? = nil,
        measuredMonthWeekCenterY: CGFloat? = nil,
        measuredDayWeekStripFrame: CGRect? = nil
    ) -> CalendarModeTransitionSpec? {
        guard from != to else { return nil }

        let direction: CalendarZoomDirection = from.hierarchyDepth < to.hierarchyDepth ? .zoomIn : .zoomOut
        let style: CalendarTransitionStyle = (from == .year || to == .year) ? .yearGridZoom : .monthWeekZoom

        let yearAnchorDate = (from == .week) ? selectedDate : displayedMonth
        let monthNumber = calendar.component(.month, from: yearAnchorDate)
        let resolvedCellRect = sourceMonthRect ?? defaultYearCellRect(forMonthNumber: monthNumber)
        let clampedMiniScale = clamp(
            resolvedCellRect.width,
            min: minYearMiniScale,
            max: maxYearMiniScale
        )
        let yearGridAnchor = fixedPointAnchor(
            forCellCenter: CGPoint(x: resolvedCellRect.midX, y: resolvedCellRect.midY),
            miniScale: clampedMiniScale
        )

        let weekRowIndex: Int
        let monthWeekCenterY: CGFloat
        if style == .monthWeekZoom {
            let referenceMonth: Date
            if from == .week {
                referenceMonth = calendar.dateInterval(of: .month, for: selectedDate)?.start ?? selectedDate
            } else {
                referenceMonth = displayedMonth
            }
            let resolvedRow = CalendarDateHelper.monthWeekRow(
                for: selectedDate,
                in: referenceMonth,
                calendar: calendar
            )
            weekRowIndex = resolvedRow ?? 0

            if from == .month,
               resolvedRow != nil,
               let measuredY = measuredMonthWeekCenterY,
               measuredY > 20 {
                monthWeekCenterY = measuredY
            } else {
                monthWeekCenterY = monthRowZeroCenterY + CGFloat(weekRowIndex) * monthRowPitch
            }
        } else {
            weekRowIndex = 0
            monthWeekCenterY = monthRowZeroCenterY
        }

        let dayWeekStripTop: CGFloat
        let dayWeekStripBottom: CGFloat
        let dayWeekStripCenterY: CGFloat
        if let frame = measuredDayWeekStripFrame,
           frame.height > 10,
           frame.minY >= 0 {
            dayWeekStripTop = frame.minY
            dayWeekStripBottom = frame.maxY
            dayWeekStripCenterY = frame.midY
        } else {
            dayWeekStripTop = defaultDayWeekStripTop
            dayWeekStripBottom = defaultDayWeekStripBottom
            dayWeekStripCenterY = defaultDayWeekStripCenterY
        }

        return CalendarModeTransitionSpec(
            from: from,
            to: to,
            direction: direction,
            style: style,
            yearGridAnchor: yearGridAnchor,
            yearMiniScale: clampedMiniScale,
            weekRowIndex: weekRowIndex,
            monthWeekCenterY: monthWeekCenterY,
            dayWeekStripTop: dayWeekStripTop,
            dayWeekStripBottom: dayWeekStripBottom,
            dayWeekStripCenterY: dayWeekStripCenterY
        )
    }

    static func defaultYearCellRect(forMonthNumber monthNumber: Int) -> CalendarNormalizedRect {
        let clampedMonth = max(1, min(12, monthNumber))
        let index = clampedMonth - 1
        let row = index / 3
        let col = index % 3

        let horizontalInset: CGFloat = 0.04
        let horizontalSpacing: CGFloat = 0.03
        let cellWidth = (1.0 - 2 * horizontalInset - 2 * horizontalSpacing) / 3.0

        let topHeaderFraction: CGFloat = 0.08
        let bottomInset: CGFloat = 0.03
        let verticalSpacing: CGFloat = 0.02
        let cellHeight = (1.0 - topHeaderFraction - bottomInset - 3 * verticalSpacing) / 4.0

        let minX = horizontalInset + CGFloat(col) * (cellWidth + horizontalSpacing)
        let minY = topHeaderFraction + CGFloat(row) * (cellHeight + verticalSpacing)

        return CalendarNormalizedRect(
            minX: minX,
            minY: minY,
            width: cellWidth,
            height: cellHeight
        )
    }

    /// Computes the scale anchor `a` such that scaling a full-screen view by `miniScale`
    /// places its center `(0.5, 0.5)` on `cellCenter`, and scaling the Year grid by `1 / miniScale`
    /// around the same `a` maps `cellCenter` to `(0.5, 0.5)`.
    static func fixedPointAnchor(
        forCellCenter cellCenter: CGPoint,
        miniScale: CGFloat
    ) -> UnitPoint {
        let denominator = max(1.0 - miniScale, 0.001)
        let x = clamp((cellCenter.x - 0.5 * miniScale) / denominator, min: 0, max: 1)
        let y = clamp((cellCenter.y - 0.5 * miniScale) / denominator, min: 0, max: 1)
        return UnitPoint(x: x, y: y)
    }

    func transform(
        for role: CalendarLayerRole,
        isComplete: Bool,
        containerHeight: CGFloat,
        reduceMotion: Bool
    ) -> CalendarLayerTransform {
        if reduceMotion {
            let opacity: Double = switch role {
            case .outgoing: isComplete ? 0 : 1
            case .incoming: isComplete ? 1 : 0
            }
            return CalendarLayerTransform(scale: 1, anchor: .center, offsetY: 0, opacity: opacity)
        }

        switch style {
        case .yearGridZoom:
            return yearGridTransform(for: role, isComplete: isComplete)
        case .monthWeekZoom:
            return monthWeekTransform(
                for: role,
                isComplete: isComplete,
                containerHeight: containerHeight
            )
        }
    }

    private func yearGridTransform(
        for role: CalendarLayerRole,
        isComplete: Bool
    ) -> CalendarLayerTransform {
        let expandedScale = 1.0 / yearMiniScale

        switch (direction, role) {
        case (.zoomIn, .outgoing):
            return CalendarLayerTransform(
                scale: isComplete ? expandedScale : 1,
                anchor: yearGridAnchor,
                offsetY: 0,
                opacity: isComplete ? 0 : 1
            )
        case (.zoomIn, .incoming):
            return CalendarLayerTransform(
                scale: isComplete ? 1 : yearMiniScale,
                anchor: yearGridAnchor,
                offsetY: 0,
                opacity: isComplete ? 1 : 0
            )
        case (.zoomOut, .outgoing):
            return CalendarLayerTransform(
                scale: isComplete ? yearMiniScale : 1,
                anchor: yearGridAnchor,
                offsetY: 0,
                opacity: isComplete ? 0 : 1
            )
        case (.zoomOut, .incoming):
            return CalendarLayerTransform(
                scale: isComplete ? 1 : expandedScale,
                anchor: yearGridAnchor,
                offsetY: 0,
                opacity: isComplete ? 1 : 0
            )
        }
    }

    private func monthWeekTransform(
        for role: CalendarLayerRole,
        isComplete: Bool,
        containerHeight: CGFloat
    ) -> CalendarLayerTransform {
        let safeHeight = max(containerHeight, 1)
        let verticalDelta = monthWeekCenterY - dayWeekStripCenterY
        let monthAnchor = UnitPoint(
            x: 0.5,
            y: Self.clamp(monthWeekCenterY / safeHeight, min: 0.05, max: 0.95)
        )
        let dayAnchor = UnitPoint(
            x: 0.5,
            y: Self.clamp(dayWeekStripCenterY / safeHeight, min: 0.05, max: 0.95)
        )
        let expandedScale = Self.monthWeekZoomScale
        let collapsedScale = 1.0 / Self.monthWeekZoomScale
        let collapsedClipTop = max(0, dayWeekStripTop)
        let collapsedClipBottom = max(0, safeHeight - dayWeekStripBottom)

        switch (direction, role) {
        case (.zoomIn, .outgoing):
            // Month zooms 2× into the selected week row and lifts it into the top week-strip slot,
            // pushing surrounding weeks and the agenda outward off screen.
            return CalendarLayerTransform(
                scale: isComplete ? expandedScale : 1,
                anchor: monthAnchor,
                offsetY: isComplete ? -verticalDelta : 0,
                opacity: isComplete ? 0 : 1
            )
        case (.zoomIn, .incoming):
            // Day emerges as a zoomed-down week strip directly over the selected week row,
            // expanding to full scale as the aperture unfurls the header and hourly timeline.
            return CalendarLayerTransform(
                scale: isComplete ? 1 : collapsedScale,
                anchor: dayAnchor,
                offsetY: isComplete ? 0 : verticalDelta,
                opacity: isComplete ? 1 : 0,
                clipTopInset: isComplete ? 0 : collapsedClipTop,
                clipBottomInset: isComplete ? 0 : collapsedClipBottom
            )
        case (.zoomOut, .outgoing):
            // Day folds back into its week strip and shrinks down onto the selected week row.
            return CalendarLayerTransform(
                scale: isComplete ? collapsedScale : 1,
                anchor: dayAnchor,
                offsetY: isComplete ? verticalDelta : 0,
                opacity: isComplete ? 0 : 1,
                clipTopInset: isComplete ? collapsedClipTop : 0,
                clipBottomInset: isComplete ? collapsedClipBottom : 0
            )
        case (.zoomOut, .incoming):
            // Month zooms back out from the selected week row into the full month grid.
            return CalendarLayerTransform(
                scale: isComplete ? 1 : expandedScale,
                anchor: monthAnchor,
                offsetY: isComplete ? 0 : -verticalDelta,
                opacity: isComplete ? 1 : 0
            )
        }
    }

    private static func clamp(_ value: CGFloat, min minValue: CGFloat, max maxValue: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, minValue), maxValue)
    }
}
