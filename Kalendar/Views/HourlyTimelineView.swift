//
//  HourlyTimelineView.swift
//  Kalendar
//

import SwiftUI

struct AllDayBannerView: View {
    @Environment(\.colorScheme) private var colorScheme

    let events: [CalendarEvent]
    var theme: CalendarTheme = .default
    var onSelectEvent: ((CalendarEvent) -> Void)? = nil

    private var fillOpacity: Double { colorScheme == .dark ? 0.24 : 0.16 }
    private var strokeOpacity: Double { colorScheme == .dark ? 0.45 : 0.35 }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("All Day")
                .textCase(.uppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
                .padding(.top, 5)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(events) { event in
                        let eventColor = theme.resolvedEventColor(for: event)
                        Button {
                            onSelectEvent?(event)
                        } label: {
                            HStack(spacing: 5) {
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(eventColor)
                                    .frame(width: 3, height: 14)

                                Text(event.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                if event.hasAlarm {
                                    Image(systemName: "bell.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                        .accessibilityLabel("Has reminder")
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(eventColor.opacity(fillOpacity))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(eventColor.opacity(strokeOpacity), lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground).opacity(0.6))
    }
}

private nonisolated struct TimelineScrollMetrics: Equatable, Sendable {
    let offsetY: CGFloat
    let isLaidOut: Bool
}

struct HourlyTimelineView: View {
    static let defaultHourHeight: CGFloat = 60

    let date: Date
    let layouts: [TimelineEventLayout]
    let calendar: Calendar
    var timeFormat: TimeFormatOption = .system
    var theme: CalendarTheme = .default
    var currentTimeIndicatorColor: Color = .red
    var syncedScrollOffsetY: Binding<CGFloat>? = nil
    var isSyncSource: Bool = true
    var onSelectEvent: ((CalendarEvent) -> Void)? = nil

    private let hourHeight: CGFloat = HourlyTimelineView.defaultHourHeight
    private let gutterWidth: CGFloat = 56
    private let trailingPadding: CGFloat = 12
    private let columnSpacing: CGFloat = 4
    private let topInset: CGFloat = 12
    private let bottomInset: CGFloat = 24

    @State private var scrollPosition = ScrollPosition()
    @State private var isUserScrolling = false
    @State private var hasAppliedInitialScroll = false
    @State private var lastObservedOffsetY: CGFloat = 0

    private var targetScrollOffsetY: CGFloat {
        if let syncedScrollOffsetY {
            return max(syncedScrollOffsetY.wrappedValue, 0)
        }
        let targetHour = TimelineLayoutEngine.initialScrollHour(
            for: date,
            layouts: layouts,
            calendar: calendar
        )
        return TimelineLayoutEngine.verticalOffset(
            forHour: targetHour,
            hourHeight: hourHeight
        )
    }

    var body: some View {
        ScrollView(.vertical) {
            ZStack(alignment: .topLeading) {
                hourGridBackground
                eventsOverlay

                if calendar.isDateInToday(date) {
                    currentTimeIndicator
                }
            }
            .frame(height: 24 * hourHeight + topInset + bottomInset)
        }
        .scrollPosition($scrollPosition)
        .onScrollPhaseChange { oldPhase, newPhase in
            isUserScrolling = newPhase == .tracking || newPhase == .interacting || newPhase == .decelerating
            if oldPhase == .animating && newPhase == .idle && isSyncSource, let syncedScrollOffsetY {
                if abs(syncedScrollOffsetY.wrappedValue - lastObservedOffsetY) > 0.5 {
                    syncedScrollOffsetY.wrappedValue = lastObservedOffsetY
                }
            }
        }
        .onScrollGeometryChange(for: TimelineScrollMetrics.self) { geometry in
            TimelineScrollMetrics(
                offsetY: max(geometry.contentOffset.y + geometry.contentInsets.top, 0),
                isLaidOut: geometry.containerSize.height > 0 && geometry.contentSize.height > 0
            )
        } action: { _, newMetrics in
            lastObservedOffsetY = newMetrics.offsetY

            if newMetrics.isLaidOut && !hasAppliedInitialScroll {
                hasAppliedInitialScroll = true
                applyTargetOffset(targetScrollOffsetY)
                return
            }

            if isSyncSource && isUserScrolling, let syncedScrollOffsetY {
                if abs(syncedScrollOffsetY.wrappedValue - newMetrics.offsetY) > 0.5 {
                    syncedScrollOffsetY.wrappedValue = newMetrics.offsetY
                }
            }
        }
        .onChange(of: syncedScrollOffsetY?.wrappedValue) { _, newOffsetY in
            guard let newOffsetY, !isUserScrolling else { return }
            let clamped = max(newOffsetY, 0)
            if abs(lastObservedOffsetY - clamped) > 0.5 {
                applyTargetOffset(clamped)
            }
        }
    }

    private func applyTargetOffset(_ offsetY: CGFloat) {
        let clamped = max(offsetY, 0)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            scrollPosition.scrollTo(y: clamped)
        }
    }

    // MARK: - Grid Background

    private var hourGridBackground: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                HStack(alignment: .top, spacing: 8) {
                    Text(hourLabel(for: hour))
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: gutterWidth - 8, alignment: .trailing)
                        .offset(y: -6)

                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(Color(.separator).opacity(0.45))
                            .frame(height: 0.5)
                        Spacer()
                    }
                }
                .frame(height: hourHeight)
            }
        }
        .padding(.top, topInset)
        .padding(.trailing, trailingPadding)
    }

    // MARK: - Timed Events Layer

    private var eventsOverlay: some View {
        GeometryReader { geometry in
            let availableWidth = max(geometry.size.width - gutterWidth - trailingPadding, 0)

            ForEach(layouts) { layout in
                let yPosition = topInset + yOffset(for: layout.clampedStartDate)
                let height = blockHeight(start: layout.clampedStartDate, end: layout.clampedEndDate)
                let totalGap = columnSpacing * CGFloat(max(layout.columnCount - 1, 0))
                let columnWidth = max((availableWidth - totalGap) / CGFloat(layout.columnCount), 20)
                let xPosition = gutterWidth + CGFloat(layout.columnIndex) * (columnWidth + columnSpacing)

                Button {
                    onSelectEvent?(layout.event)
                } label: {
                    TimelineEventBlock(
                        layout: layout,
                        eventColor: theme.resolvedEventColor(for: layout.event),
                        height: height,
                        timeFormat: timeFormat,
                        calendar: calendar
                    )
                    .frame(width: columnWidth, height: height, alignment: .topLeading)
                }
                .buttonStyle(.plain)
                .offset(x: xPosition, y: yPosition)
            }
        }
        .frame(height: 24 * hourHeight + topInset + bottomInset)
    }

    // MARK: - Current Time Line

    private var currentTimeIndicator: some View {
        TimelineView(.everyMinute) { context in
            let yPosition = topInset + yOffset(for: context.date)

            HStack(spacing: 0) {
                Spacer()
                    .frame(width: gutterWidth - 5)

                Circle()
                    .fill(currentTimeIndicatorColor)
                    .frame(width: 8, height: 8)

                Rectangle()
                    .fill(currentTimeIndicatorColor)
                    .frame(height: 1.5)
            }
            .padding(.trailing, trailingPadding)
            .offset(y: yPosition - 4)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Helpers

    private func yOffset(for targetDate: Date) -> CGFloat {
        TimelineLayoutEngine.yOffset(
            for: targetDate,
            on: date,
            calendar: calendar,
            hourHeight: hourHeight
        )
    }

    private func blockHeight(start: Date, end: Date) -> CGFloat {
        TimelineLayoutEngine.blockHeight(
            start: start,
            end: end,
            on: date,
            calendar: calendar,
            hourHeight: hourHeight
        )
    }

    private func hourLabel(for hour: Int) -> String {
        timeFormat.formatHourLabel(hour: hour, calendar: calendar)
    }
}

private struct TimelineEventBlock: View {
    @Environment(\.colorScheme) private var colorScheme

    let layout: TimelineEventLayout
    let eventColor: Color
    let height: CGFloat
    let timeFormat: TimeFormatOption
    let calendar: Calendar

    private var event: CalendarEvent { layout.event }
    private var fillOpacity: Double { colorScheme == .dark ? 0.24 : 0.16 }
    private var strokeOpacity: Double { colorScheme == .dark ? 0.45 : 0.35 }

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(eventColor)
                .frame(width: 3.5)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(event.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(height < 38 ? 1 : 2)

                    if event.hasAlarm {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Has reminder")
                    }
                }

                if height >= 38 {
                    Text(timeRangeText)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if height >= 56, let location = event.location, !location.isEmpty {
                    Text(location)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(eventColor.opacity(fillOpacity))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(eventColor.opacity(strokeOpacity), lineWidth: 0.75)
        )
    }

    private var timeRangeText: String {
        let startText = timeFormat.formatTime(event.startDate, calendar: calendar)
        let endText = timeFormat.formatTime(event.endDate, calendar: calendar)
        return "\(startText) – \(endText)"
    }
}

#Preview {
    let vm = CalendarViewModel(previewEvents: CalendarEvent.mockEvents())
    return HourlyTimelineView(
        date: vm.selectedDate,
        layouts: vm.selectedDayTimedLayouts,
        calendar: vm.calendar
    )
}
