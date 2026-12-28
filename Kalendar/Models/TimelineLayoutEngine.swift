//
//  TimelineLayoutEngine.swift
//  Kalendar
//

import Foundation

struct TimelineEventLayout: Identifiable, Hashable {
    let event: CalendarEvent
    let clampedStartDate: Date
    let clampedEndDate: Date
    let columnIndex: Int
    let columnCount: Int

    var id: String { event.id }
}

enum TimelineLayoutEngine {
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
}
