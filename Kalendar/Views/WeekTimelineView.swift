//
//  WeekTimelineView.swift
//  Kalendar
//

import SwiftUI

struct WeekTimelineView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewModel: CalendarViewModel

    @State private var weekSlideEdge: Edge = .trailing
    @State private var daySlideEdge: Edge = .trailing

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    private func slideTransition(from edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .push(from: edge)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                weekHeaderStrip
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                    .id(viewModel.daysInSelectedWeek.first)
                    .transition(slideTransition(from: weekSlideEdge))
            }
            .clipped()
            .contentShape(Rectangle())
            .onHorizontalSwipe(
                onDirectionDetected: { direction in
                    weekSlideEdge = direction.pushEdge
                    daySlideEdge = direction.pushEdge
                },
                onNext: { viewModel.goToNext() },
                onPrevious: { viewModel.goToPrevious() }
            )

            Divider()

            if !viewModel.selectedDayAllDayEvents.isEmpty {
                AllDayBannerView(
                    events: viewModel.selectedDayAllDayEvents,
                    theme: theme
                ) { event in
                    viewModel.activeSheet = .editEvent(event)
                }
                Divider()
            }

            ZStack {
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
                .id(viewModel.selectedDate)
                .transition(slideTransition(from: daySlideEdge))
            }
            .clipped()
            .onHorizontalSwipe(
                onDirectionDetected: { direction in
                    daySlideEdge = direction.pushEdge
                    weekSlideEdge = direction.pushEdge
                },
                onNext: { viewModel.goToNextDay() },
                onPrevious: { viewModel.goToPreviousDay() }
            )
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
                    daySlideEdge = day >= viewModel.selectedDate ? .trailing : .leading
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
}

#Preview {
    WeekTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
