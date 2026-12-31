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

struct HourlyTimelineView: View {
    let date: Date
    let layouts: [TimelineEventLayout]
    let calendar: Calendar
    var timeFormat: TimeFormatOption = .system
    var theme: CalendarTheme = .default
    var currentTimeIndicatorColor: Color = .red
    var onSelectEvent: ((CalendarEvent) -> Void)? = nil

    private let hourHeight: CGFloat = 60
    private let gutterWidth: CGFloat = 56
    private let trailingPadding: CGFloat = 12
    private let columnSpacing: CGFloat = 4
    private let topInset: CGFloat = 12
    private let bottomInset: CGFloat = 24

    @State private var hasScrolledInitially = false

    var body: some View {
        ScrollViewReader { proxy in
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
            .onAppear {
                guard !hasScrolledInitially else { return }
                hasScrolledInitially = true
                let targetHour = initialScrollHour()
                DispatchQueue.main.async {
                    proxy.scrollTo("hour-\(targetHour)", anchor: .top)
                }
            }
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
                .id("hour-\(hour)")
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
        let startOfDay = calendar.startOfDay(for: date)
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

    private func blockHeight(start: Date, end: Date) -> CGFloat {
        let durationSeconds = max(end.timeIntervalSince(start), 0)
        let rawHeight = CGFloat(durationSeconds / 3600.0) * hourHeight
        return max(rawHeight - 2, 24)
    }

    private func hourLabel(for hour: Int) -> String {
        timeFormat.formatHourLabel(hour: hour, calendar: calendar)
    }

    private func initialScrollHour() -> Int {
        if calendar.isDateInToday(date) {
            return max(calendar.component(.hour, from: .now) - 1, 0)
        }
        if let earliest = layouts.map(\.clampedStartDate).min() {
            return max(calendar.component(.hour, from: earliest) - 1, 0)
        }
        return 8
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

enum HorizontalSwipeDirection: Equatable {
    case next
    case previous

    var pushEdge: Edge {
        switch self {
        case .next:
            return .trailing
        case .previous:
            return .leading
        }
    }
}

extension View {
    func onHorizontalSwipe(
        onDirectionDetected: ((HorizontalSwipeDirection) -> Void)? = nil,
        onNext: @escaping () -> Void,
        onPrevious: @escaping () -> Void
    ) -> some View {
        simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    guard let onDirectionDetected else { return }
                    let horizontal = value.translation.width
                    let vertical = value.translation.height
                    guard abs(horizontal) > 12, abs(horizontal) > abs(vertical) else {
                        return
                    }
                    onDirectionDetected(horizontal < 0 ? .next : .previous)
                }
                .onEnded { value in
                    let horizontal = value.translation.width
                    let vertical = value.translation.height
                    guard abs(horizontal) > 50, abs(horizontal) > abs(vertical) * 1.5 else {
                        return
                    }
                    let direction: HorizontalSwipeDirection = horizontal < 0 ? .next : .previous
                    onDirectionDetected?(direction)
                    withAnimation(.snappy(duration: 0.25)) {
                        switch direction {
                        case .next:
                            onNext()
                        case .previous:
                            onPrevious()
                        }
                    }
                }
        )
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
