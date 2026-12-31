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
    private let jumpSlideDistance: CGFloat = 32

    @State private var anchorWeekStart: Date
    @State private var scrolledWeekStart: Date?
    @State private var programmaticWeekTarget: Date?

    @State private var slots: [TimelinePagerSlot]
    @State private var activeSlotID = 0
    @State private var nextSlotID = 1
    @State private var pendingTransitionDirection: TimelineTransitionDirection = .forward
    @State private var lastTimelineSwipedDate: Date?
    @State private var sharedTimelineOffsetY: CGFloat

    init(
        viewModel: CalendarViewModel,
        onWeekStripFrameChange: ((CGRect) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onWeekStripFrameChange = onWeekStripFrameChange
        let initialWeekStart = viewModel.weekStart(for: viewModel.selectedDate)
        _anchorWeekStart = State(initialValue: initialWeekStart)
        _scrolledWeekStart = State(initialValue: initialWeekStart)
        _slots = State(
            initialValue: [
                TimelinePagerSlot(id: 0, seedDate: viewModel.selectedDate, phase: .active)
            ]
        )
        let initialHour = TimelineLayoutEngine.initialScrollHour(
            for: viewModel.selectedDate,
            layouts: viewModel.timelineLayout(for: viewModel.selectedDate),
            calendar: viewModel.calendar
        )
        _sharedTimelineOffsetY = State(
            initialValue: TimelineLayoutEngine.verticalOffset(
                forHour: initialHour,
                hourHeight: HourlyTimelineView.defaultHourHeight
            )
        )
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

    var body: some View {
        VStack(spacing: 0) {
            weekStripPager
                .onGeometryChange(for: CGRect.self) { proxy in
                    let raw = proxy.frame(in: .named(CalendarModeCoordinateSpace.dayLayer))
                    guard raw.minX.isFinite, raw.minY.isFinite, raw.width.isFinite, raw.height.isFinite else {
                        return .zero
                    }
                    return CGRect(
                        x: raw.minX.rounded(),
                        y: raw.minY.rounded(),
                        width: raw.width.rounded(),
                        height: raw.height.rounded()
                    )
                } action: { frame in
                    guard viewModel.displayMode == .week, frame.height > 0 else { return }
                    onWeekStripFrameChange?(frame)
                }

            Divider()

            timelineTransitionDeck
        }
        .onChange(of: viewModel.selectedDate) { oldDate, newDate in
            guard viewModel.displayMode == .week else { return }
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

    private var timelineTransitionDeck: some View {
        ZStack {
            ForEach(slots) { slot in
                let isActive = slot.id == activeSlotID && viewModel.displayMode == .week
                DayTimelinePagerView(
                    initialDay: slot.seedDate,
                    isActive: isActive,
                    sharedTimelineOffsetY: $sharedTimelineOffsetY,
                    viewModel: viewModel
                ) { swipedDay in
                    guard isActive else { return }
                    lastTimelineSwipedDate = swipedDay
                    withAnimation(.snappy(duration: 0.2)) {
                        viewModel.selectDate(swipedDay)
                    }
                }
                .allowsHitTesting(isActive)
                .opacity(slot.phase.opacity)
                .offset(
                    x: slot.phase.horizontalOffset(
                        slideDistance: jumpSlideDistance,
                        reduceMotion: reduceMotion
                    )
                )
            }
        }
        .clipped()
        .task(id: activeSlotID) {
            let targetSlotID = activeSlotID
            let direction = pendingTransitionDirection
            let exitingIDs = Set(slots.lazy.filter { $0.id != targetSlotID }.map(\.id))
            guard !exitingIDs.isEmpty else { return }

            await Task.yield()
            guard !Task.isCancelled, activeSlotID == targetSlotID else { return }

            withAnimation(timelineJumpAnimation, completionCriteria: .removed) {
                for index in slots.indices {
                    if slots[index].id == targetSlotID {
                        slots[index].phase = .active
                    } else {
                        slots[index].phase = .exiting(direction)
                    }
                }
            } completion: {
                slots.removeAll { exitingIDs.contains($0.id) && $0.id != activeSlotID }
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

        let newSlot = TimelinePagerSlot(
            id: nextSlotID,
            seedDate: newDate,
            phase: .entering(direction)
        )
        nextSlotID += 1

        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            // Keep at most two prior slots alive during rapid consecutive jumps.
            if slots.count >= 3 {
                slots.removeFirst(slots.count - 2)
            }
            slots.append(newSlot)
            pendingTransitionDirection = direction
            activeSlotID = newSlot.id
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
    var phase: TimelineSlotPhase
}

private struct DayTimelineSnapshot {
    let day: Date
    let allDayEvents: [CalendarEvent]
    let timedLayouts: [TimelineEventLayout]
}

private struct DayTimelinePagerView: View {
    let isActive: Bool
    @Binding var sharedTimelineOffsetY: CGFloat
    let viewModel: CalendarViewModel
    let onSwipeToDay: (Date) -> Void

    private let dayWindowRadius = 21
    private let dayRecenterThreshold = 5

    @State private var anchorDay: Date
    @State private var scrolledDay: Date?
    @State private var cachedActiveDaySnapshot: DayTimelineSnapshot

    init(
        initialDay: Date,
        isActive: Bool,
        sharedTimelineOffsetY: Binding<CGFloat>,
        viewModel: CalendarViewModel,
        onSwipeToDay: @escaping (Date) -> Void
    ) {
        self.isActive = isActive
        self._sharedTimelineOffsetY = sharedTimelineOffsetY
        self.viewModel = viewModel
        self.onSwipeToDay = onSwipeToDay
        _anchorDay = State(initialValue: initialDay)
        _scrolledDay = State(initialValue: initialDay)
        _cachedActiveDaySnapshot = State(
            initialValue: DayTimelineSnapshot(
                day: initialDay,
                allDayEvents: viewModel.allDayEvents(for: initialDay),
                timedLayouts: viewModel.timelineLayout(for: initialDay)
            )
        )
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
            guard isActive else { return }
            if newPhase == .idle, let currentDay = scrolledDay {
                recenterDayWindowIfNeeded(for: currentDay)
            }
        }
        .onChange(of: scrolledDay) { _, newDay in
            guard isActive, let newDay else { return }
            refreshSnapshotIfActive(requireSelectedMatch: false)
            if !viewModel.isSelected(newDay) {
                onSwipeToDay(newDay)
            }
        }
        .onChange(of: viewModel.events) { _, _ in
            refreshSnapshotIfActive(requireSelectedMatch: true)
        }
    }

    private func dayPage(for day: Date) -> some View {
        let allDayEvents: [CalendarEvent]
        let timedLayouts: [TimelineEventLayout]

        if (!isActive || !viewModel.isSelected(day)),
           viewModel.calendar.isDate(cachedActiveDaySnapshot.day, inSameDayAs: day) {
            allDayEvents = cachedActiveDaySnapshot.allDayEvents
            timedLayouts = cachedActiveDaySnapshot.timedLayouts
        } else {
            allDayEvents = viewModel.allDayEvents(for: day)
            timedLayouts = viewModel.timelineLayout(for: day)
        }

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
                layouts: timedLayouts,
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat,
                theme: theme,
                currentTimeIndicatorColor: theme.resolvedCurrentTimeIndicatorColor,
                syncedScrollOffsetY: $sharedTimelineOffsetY,
                isSyncSource: isActive && viewModel.isSelected(day)
            ) { event in
                viewModel.activeSheet = .editEvent(event)
            }
        }
    }

    private func refreshSnapshotIfActive(requireSelectedMatch: Bool) {
        guard isActive, let currentDay = scrolledDay else { return }
        if requireSelectedMatch && !viewModel.isSelected(currentDay) {
            return
        }
        cachedActiveDaySnapshot = DayTimelineSnapshot(
            day: currentDay,
            allDayEvents: viewModel.allDayEvents(for: currentDay),
            timedLayouts: viewModel.timelineLayout(for: currentDay)
        )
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
