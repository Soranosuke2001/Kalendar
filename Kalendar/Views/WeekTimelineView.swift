//
//  WeekTimelineView.swift
//  Kalendar
//

import SwiftUI

struct WeekTimelineView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewModel: CalendarViewModel
    var onWeekStripFrameChange: ((CGRect) -> Void)?

    private let weekWindowRadius = 12
    private let weekRecenterThreshold = 3
    private let dayWindowRadius = 21
    private let dayRecenterThreshold = 5

    @State private var anchorWeekStart: Date
    @State private var scrolledWeekStart: Date?
    @State private var programmaticWeekTarget: Date?

    @State private var anchorDay: Date
    @State private var scrolledDay: Date?
    @State private var programmaticDayTarget: Date?

    init(
        viewModel: CalendarViewModel,
        onWeekStripFrameChange: ((CGRect) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onWeekStripFrameChange = onWeekStripFrameChange
        let initialWeekStart = viewModel.weekStart(for: viewModel.selectedDate)
        _anchorWeekStart = State(initialValue: initialWeekStart)
        _scrolledWeekStart = State(initialValue: initialWeekStart)
        _anchorDay = State(initialValue: viewModel.selectedDate)
        _scrolledDay = State(initialValue: viewModel.selectedDate)
    }

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    private var weeks: [Date] {
        viewModel.weekWindow(centeredOn: anchorWeekStart, radius: weekWindowRadius)
    }

    private var days: [Date] {
        viewModel.dayWindow(centeredOn: anchorDay, radius: dayWindowRadius)
    }

    private var programmaticScrollAnimation: Animation? {
        reduceMotion ? nil : .snappy(duration: 0.28)
    }

    var body: some View {
        VStack(spacing: 0) {
            weekStripPager
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named(CalendarModeCoordinateSpace.name))
                } action: { frame in
                    guard viewModel.displayMode == .week else { return }
                    onWeekStripFrameChange?(frame)
                }

            Divider()

            dayTimelinePager
        }
        .onChange(of: viewModel.selectedDate) { _, newDate in
            guard viewModel.displayMode == .week else { return }
            syncWeekPager(to: newDate)
            syncDayPager(to: newDate)
        }
        .onChange(of: viewModel.settings.weekStart) { _, _ in
            let updatedWeekStart = viewModel.weekStart(for: viewModel.selectedDate)
            programmaticWeekTarget = nil
            anchorWeekStart = updatedWeekStart
            scrolledWeekStart = updatedWeekStart
        }
    }

    private var weekStripPager: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(weeks, id: \.self) { weekStart in
                    weekHeaderStrip(for: weekStart)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                        .containerRelativeFrame(.horizontal)
                        .id(weekStart)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $scrolledWeekStart)
        .fixedSize(horizontal: false, vertical: true)
        .onScrollPhaseChange { _, newPhase in
            guard viewModel.displayMode == .week else { return }
            if newPhase == .interacting {
                programmaticWeekTarget = nil
            } else if newPhase == .idle {
                programmaticWeekTarget = nil
                if let currentWeek = scrolledWeekStart {
                    recenterWeekWindowIfNeeded(for: currentWeek)
                }
            }
        }
        .onChange(of: scrolledWeekStart) { _, newWeekStart in
            guard viewModel.displayMode == .week, let newWeekStart else { return }
            if let target = programmaticWeekTarget {
                if newWeekStart == target {
                    programmaticWeekTarget = nil
                }
                return
            }
            withAnimation(.snappy(duration: 0.2)) {
                viewModel.selectWeek(startingAt: newWeekStart)
            }
        }
    }

    private var dayTimelinePager: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dayPage(for: day)
                        .containerRelativeFrame(.horizontal)
                        .id(day)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $scrolledDay)
        .onScrollPhaseChange { _, newPhase in
            guard viewModel.displayMode == .week else { return }
            if newPhase == .interacting {
                programmaticDayTarget = nil
            } else if newPhase == .idle {
                programmaticDayTarget = nil
                if let currentDay = scrolledDay {
                    recenterDayWindowIfNeeded(for: currentDay)
                }
            }
        }
        .onChange(of: scrolledDay) { _, newDay in
            guard viewModel.displayMode == .week, let newDay else { return }
            if let target = programmaticDayTarget {
                if newDay == target {
                    programmaticDayTarget = nil
                }
                return
            }
            if !viewModel.isSelected(newDay) {
                withAnimation(.snappy(duration: 0.2)) {
                    viewModel.selectDate(newDay)
                }
            }
        }
    }

    private func dayPage(for day: Date) -> some View {
        let allDayEvents = viewModel.allDayEvents(for: day)

        return VStack(spacing: 0) {
            if !allDayEvents.isEmpty {
                AllDayBannerView(
                    events: allDayEvents,
                    theme: theme
                ) { event in
                    viewModel.activeSheet = .editEvent(event)
                }
                Divider()
            }

            HourlyTimelineView(
                date: day,
                layouts: viewModel.timelineLayout(for: day),
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat,
                theme: theme,
                currentTimeIndicatorColor: theme.resolvedCurrentTimeIndicatorColor
            ) { event in
                viewModel.activeSheet = .editEvent(event)
            }
        }
    }

    private func weekHeaderStrip(for weekStart: Date) -> some View {
        HStack(spacing: 0) {
            ForEach(viewModel.daysInWeek(containing: weekStart), id: \.self) { day in
                let isSelected = viewModel.isSelected(day)
                let isToday = viewModel.isToday(day)
                let isHoliday = viewModel.isHoliday(day)
                let colors = viewModel.eventColors(for: day)

                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        viewModel.selectDate(day)
                    }
                } label: {
                    VStack(spacing: 6) {
                        Text(viewModel.shortWeekday(for: day).uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isToday ? theme.resolvedTodayHighlightColor : .secondary)

                        Text(viewModel.dayNumber(for: day))
                            .font(.subheadline.weight(isSelected || isToday ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(
                                theme.dayForegroundColor(
                                    isSelected: isSelected,
                                    isToday: isToday,
                                    isHoliday: isHoliday
                                )
                            )
                            .frame(width: 34, height: 34)
                            .background(
                                Circle().fill(theme.dayBackgroundColor(isSelected: isSelected, isToday: isToday))
                            )

                        HStack(spacing: 3) {
                            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                                Circle()
                                    .fill(color)
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .frame(height: 5)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func syncWeekPager(to date: Date) {
        let targetWeekStart = viewModel.weekStart(for: date)
        guard scrolledWeekStart != targetWeekStart else { return }

        if weeks.contains(targetWeekStart) {
            programmaticWeekTarget = targetWeekStart
            withAnimation(programmaticScrollAnimation) {
                scrolledWeekStart = targetWeekStart
            }
        } else {
            programmaticWeekTarget = nil
            anchorWeekStart = targetWeekStart
            scrolledWeekStart = targetWeekStart
        }
    }

    private func syncDayPager(to date: Date) {
        guard scrolledDay != date else { return }

        if days.contains(date) {
            programmaticDayTarget = date
            withAnimation(programmaticScrollAnimation) {
                scrolledDay = date
            }
        } else {
            programmaticDayTarget = nil
            anchorDay = date
            scrolledDay = date
        }
    }

    private func recenterWeekWindowIfNeeded(for weekStart: Date) {
        guard let index = weeks.firstIndex(of: weekStart) else { return }
        if index < weekRecenterThreshold || index >= weeks.count - weekRecenterThreshold {
            anchorWeekStart = weekStart
        }
    }

    private func recenterDayWindowIfNeeded(for day: Date) {
        guard let index = days.firstIndex(of: day) else { return }
        if index < dayRecenterThreshold || index >= days.count - dayRecenterThreshold {
            anchorDay = day
        }
    }
}

#Preview {
    WeekTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
