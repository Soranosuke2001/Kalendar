//
//  WeekTimelineView.swift
//  Kalendar
//

import SwiftUI

struct WeekTimelineView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewModel: CalendarViewModel

    @State private var slideDirection: HorizontalSlideDirection = .forward

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    private var selectedWeekStart: Date {
        CalendarDateHelper.weekStart(for: viewModel.selectedDate, calendar: viewModel.calendar)
    }

    private var selectedDayStart: Date {
        viewModel.calendar.startOfDay(for: viewModel.selectedDate)
    }

    private var slideAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.14) : .snappy(duration: 0.25)
    }

    private var slideTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        switch slideDirection {
        case .forward:
            return .asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            )
        case .backward:
            return .asymmetric(
                insertion: .move(edge: .leading).combined(with: .opacity),
                removal: .move(edge: .trailing).combined(with: .opacity)
            )
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                weekHeaderStrip
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                    .id(selectedWeekStart)
                    .transition(slideTransition)
            }
            .clipped()
            .contentShape(Rectangle())
            .onHorizontalSwipe(
                animation: nil,
                onNext: { navigate(direction: .forward) { viewModel.goToNext() } },
                onPrevious: { navigate(direction: .backward) { viewModel.goToPrevious() } }
            )

            Divider()

            ZStack {
                dayTimelineContent
                    .id(selectedDayStart)
                    .transition(slideTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .onChange(of: viewModel.selectedDate) { oldDate, newDate in
            if let direction = CalendarDateHelper.slideDirection(
                from: oldDate,
                to: newDate,
                calendar: viewModel.calendar
            ) {
                slideDirection = direction
            }
        }
    }

    private var dayTimelineContent: some View {
        VStack(spacing: 0) {
            if !viewModel.selectedDayAllDayEvents.isEmpty {
                AllDayBannerView(
                    events: viewModel.selectedDayAllDayEvents,
                    theme: theme
                ) { event in
                    viewModel.activeSheet = .editEvent(event)
                }
                Divider()
            }

            HourlyTimelineView(
                date: viewModel.selectedDate,
                layouts: viewModel.selectedDayTimedLayouts,
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat,
                theme: theme,
                currentTimeIndicatorColor: theme.resolvedCurrentTimeIndicatorColor
            ) { event in
                viewModel.activeSheet = .editEvent(event)
            }
            .onHorizontalSwipe(
                animation: nil,
                onNext: { navigate(direction: .forward) { viewModel.goToNext() } },
                onPrevious: { navigate(direction: .backward) { viewModel.goToPrevious() } }
            )
        }
    }

    private func navigate(direction: HorizontalSlideDirection, action: () -> Void) {
        slideDirection = direction
        withAnimation(slideAnimation) {
            action()
        }
    }

    private var weekHeaderStrip: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.daysInSelectedWeek, id: \.self) { day in
                let isSelected = viewModel.isSelected(day)
                let isToday = viewModel.isToday(day)
                let isHoliday = viewModel.isHoliday(day)
                let colors = viewModel.eventColors(for: day)

                Button {
                    if let direction = CalendarDateHelper.slideDirection(
                        from: viewModel.selectedDate,
                        to: day,
                        calendar: viewModel.calendar
                    ) {
                        navigate(direction: direction) {
                            viewModel.selectDate(day)
                        }
                    } else {
                        withAnimation(slideAnimation) {
                            viewModel.selectDate(day)
                        }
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
}

#Preview {
    WeekTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
