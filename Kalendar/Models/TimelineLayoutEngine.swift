//
//  TimelineLayoutEngine.swift
//  Kalendar
//

import CoreGraphics
import Foundation

struct TimelineEventLayout: Identifiable, Hashable {
    let event: CalendarEvent
    let clampedStartDate: Date
    let clampedEndDate: Date
    let columnIndex: Int
    let columnCount: Int

    var id: String { event.id }
}

enum TimelineTransitionDirection: Equatable, Sendable {
    case forward
    case backward

    static func between(
        from oldDate: Date,
        to newDate: Date,
        calendar: Calendar
    ) -> TimelineTransitionDirection? {
        let oldDay = calendar.startOfDay(for: oldDate)
        let newDay = calendar.startOfDay(for: newDate)
        if newDay > oldDay {
            return .forward
        } else if newDay < oldDay {
            return .backward
        }
        return nil
    }
}

enum TimelineSlotPhase: Equatable, Sendable {
    case entering(TimelineTransitionDirection)
    case active
    case exiting(TimelineTransitionDirection)

    var opacity: Double {
        switch self {
        case .entering, .exiting:
            return 0
        case .active:
            return 1
        }
    }

    func horizontalOffset(slideDistance: CGFloat, reduceMotion: Bool) -> CGFloat {
        guard !reduceMotion else { return 0 }
        switch self {
        case .entering(let direction):
            return direction == .forward ? slideDistance : -slideDistance
        case .active:
            return 0
        case .exiting(let direction):
            return direction == .forward ? -slideDistance : slideDistance
        }
    }
}

enum TimelineLayoutEngine {
    static func initialScrollHour(
        for date: Date,
        layouts: [TimelineEventLayout],
        calendar: Calendar,
        referenceNow: Date = .now
    ) -> Int {
        if calendar.isDate(date, inSameDayAs: referenceNow) {
            return max(calendar.component(.hour, from: referenceNow) - 1, 0)
        }
        if let earliest = layouts.map(\.clampedStartDate).min() {
            return max(calendar.component(.hour, from: earliest) - 1, 0)
        }
        return 8
    }

    static func verticalOffset(
        forHour hour: Int,
        hourHeight: CGFloat
    ) -> CGFloat {
        let clampedHour = min(max(hour, 0), 23)
        return CGFloat(clampedHour) * hourHeight
    }

    static func yOffset(
        for targetDate: Date,
        on day: Date,
        calendar: Calendar,
        hourHeight: CGFloat
    ) -> CGFloat {
        let startOfDay = calendar.startOfDay(for: day)
        guard targetDate > startOfDay else { return 0 }
        if let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay),
           targetDate >= endOfDay {
            return 24 * hourHeight
        }

        let components = calendar.dateComponents([.hour, .minute, .second], from: targetDate)
        let fractionalHours = Double(components.hour ?? 0)
            + Double(components.minute ?? 0) / 60.0
            + Double(components.second ?? 0) / 3600.0
        let clampedHours = min(max(fractionalHours, 0), 24)
        return CGFloat(clampedHours) * hourHeight
    }

    static func blockHeight(
        start: Date,
        end: Date,
        on day: Date,
        calendar: Calendar,
        hourHeight: CGFloat,
        minHeight: CGFloat = 24
    ) -> CGFloat {
        let startY = yOffset(for: start, on: day, calendar: calendar, hourHeight: hourHeight)
        let endY = yOffset(for: end, on: day, calendar: calendar, hourHeight: hourHeight)
        let rawHeight = max(endY - startY, 0)
        return max(rawHeight - 2, minHeight)
    }

    static func layout(
        events: [CalendarEvent],
        for date: Date,
        calendar: Calendar
    ) -> [TimelineEventLayout] {
        let dayStart = calendar.startOfDay(for: date)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else {
            return []
        }

        struct ClampedEvent {
            let event: CalendarEvent
            let start: Date
            let end: Date
        }

        let timedEvents: [ClampedEvent] = events
            .filter { event in
                guard !event.isAllDay else { return false }
                if event.startDate == event.endDate {
                    return event.startDate >= dayStart && event.startDate < dayEnd
                }
                return event.startDate < dayEnd && event.endDate > dayStart
            }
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
}
