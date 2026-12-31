//
//  WeekTimelineView.swift
//  Kalendar
//

import SwiftUI

struct WeekTimelineView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewModel: CalendarViewModel

    private let weekWindowRadius = 12
    private let weekRecenterThreshold = 3
    private let jumpSlideDistance: CGFloat = 32

    @State private var anchorWeekStart: Date
    @State private var scrolledWeekStart: Date?
    @State private var programmaticWeekTarget: Date?

    @State private var activeSlot: TimelinePagerSlot
    @State private var outgoingSlot: TimelinePagerSlot?
    @State private var nextSlotID = 1
    @State private var transitionDirection: TimelineTransitionDirection = .forward
    @State private var transitionProgress: CGFloat = 1
    @State private var lastTimelineSwipedDate: Date?

    init(viewModel: CalendarViewModel) {
        self.viewModel = viewModel
        let initialWeekStart = viewModel.weekStart(for: viewModel.selectedDate)
        _anchorWeekStart = State(initialValue: initialWeekStart)
        _scrolledWeekStart = State(initialValue: initialWeekStart)
        _activeSlot = State(initialValue: TimelinePagerSlot(id: 0, seedDate: viewModel.selectedDate))
    }

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    private var weeks: [Date] {
        viewModel.weekWindow(centeredOn: anchorWeekStart, radius: weekWindowRadius)
    }

    private var programmaticScrollAnimation: Animation? {
        reduceMotion ? nil : .snappy(duration: 0.28)
    }

    private var timelineJumpAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.16) : .smooth(duration: 0.28)
    }

    private var visibleSlots: [TimelinePagerSlot] {
        if let outgoingSlot {
            return [outgoingSlot, activeSlot]
        }
        return [activeSlot]
    }

    var body: some View {
        VStack(spacing: 0) {
            weekStripPager

            Divider()

            timelineTransitionDeck
        }
        .onChange(of: viewModel.selectedDate) { oldDate, newDate in
            syncWeekPager(to: newDate)
            handleSelectedDateChange(from: oldDate, to: newDate)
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
            guard let newWeekStart else { return }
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

    private var timelineTransitionDeck: some View {
        ZStack {
            ForEach(visibleSlots) { slot in
                let isActive = slot.id == activeSlot.id
                DayTimelinePagerView(
                    initialDay: slot.seedDate,
                    viewModel: viewModel
                ) { swipedDay in
                    guard isActive else { return }
                    lastTimelineSwipedDate = swipedDay
                    withAnimation(.snappy(duration: 0.2)) {
                        viewModel.selectDate(swipedDay)
                    }
                }
                .allowsHitTesting(isActive)
                .opacity(TimelineTransitionDirection.opacity(progress: transitionProgress, isIncoming: isActive))
                .offset(
                    x: transitionDirection.horizontalOffset(
                        progress: transitionProgress,
                        isIncoming: isActive,
                        slideDistance: jumpSlideDistance,
                        reduceMotion: reduceMotion
                    )
                )
            }
        }
        .clipped()
        .task(id: activeSlot.id) {
            guard let outgoingID = outgoingSlot?.id else { return }
            await Task.yield()
            guard !Task.isCancelled, outgoingSlot?.id == outgoingID else { return }
            withAnimation(timelineJumpAnimation, completionCriteria: .removed) {
                transitionProgress = 1
            } completion: {
                if outgoingSlot?.id == outgoingID {
                    outgoingSlot = nil
                }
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

    private func handleSelectedDateChange(from oldDate: Date, to newDate: Date) {
        if let swipedDate = lastTimelineSwipedDate,
           viewModel.calendar.isDate(swipedDate, inSameDayAs: newDate) {
            lastTimelineSwipedDate = nil
            return
        }
        lastTimelineSwipedDate = nil

        guard let direction = TimelineTransitionDirection.between(
            from: oldDate,
            to: newDate,
            calendar: viewModel.calendar
        ) else {
            return
        }

        let newSlot = TimelinePagerSlot(id: nextSlotID, seedDate: newDate)
        nextSlotID += 1

        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            outgoingSlot = activeSlot
            activeSlot = newSlot
            transitionDirection = direction
            transitionProgress = 0
        }
    }

    private func recenterWeekWindowIfNeeded(for weekStart: Date) {
        guard let index = weeks.firstIndex(of: weekStart) else { return }
        if index < weekRecenterThreshold || index >= weeks.count - weekRecenterThreshold {
            anchorWeekStart = weekStart
        }
    }
}

private struct TimelinePagerSlot: Identifiable, Equatable {
    let id: Int
    let seedDate: Date
}

private struct DayTimelinePagerView: View {
    let viewModel: CalendarViewModel
    let onSwipeToDay: (Date) -> Void

    private let dayWindowRadius = 21
    private let dayRecenterThreshold = 5

    @State private var anchorDay: Date
    @State private var scrolledDay: Date?

    init(
        initialDay: Date,
        viewModel: CalendarViewModel,
        onSwipeToDay: @escaping (Date) -> Void
    ) {
        self.viewModel = viewModel
        self.onSwipeToDay = onSwipeToDay
        _anchorDay = State(initialValue: initialDay)
        _scrolledDay = State(initialValue: initialDay)
    }

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    private var days: [Date] {
        viewModel.dayWindow(centeredOn: anchorDay, radius: dayWindowRadius)
    }

    var body: some View {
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
            if newPhase == .idle, let currentDay = scrolledDay {
                recenterDayWindowIfNeeded(for: currentDay)
            }
        }
        .onChange(of: scrolledDay) { _, newDay in
            guard let newDay, !viewModel.isSelected(newDay) else { return }
            onSwipeToDay(newDay)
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
