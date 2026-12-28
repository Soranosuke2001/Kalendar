//
//  DayTimelineView.swift
//  Kalendar
//

import SwiftUI

struct DayTimelineView: View {
    let viewModel: CalendarViewModel

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    var body: some View {
        VStack(spacing: 0) {
            if !viewModel.selectedDayAllDayEvents.isEmpty {
                AllDayBannerView(
                    events: viewModel.selectedDayAllDayEvents,
                    hasCustomBackground: theme.hasCustomBackground
                ) { event in
                    viewModel.editingEvent = event
                }
                Divider()
            }

            HourlyTimelineView(
                date: viewModel.selectedDate,
                layouts: viewModel.selectedDayTimedLayouts,
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat,
                currentTimeIndicatorColor: theme.resolvedCurrentTimeIndicatorColor,
                hasCustomBackground: theme.hasCustomBackground
            ) { event in
                viewModel.editingEvent = event
            }
            .id(viewModel.selectedDate)
            .simultaneousGesture(horizontalSwipeGesture)
        }
    }

    private var horizontalSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                guard abs(horizontal) > 50, abs(horizontal) > abs(vertical) * 1.5 else {
                    return
                }
                withAnimation(.snappy(duration: 0.25)) {
                    if horizontal < 0 {
                        viewModel.goToNext()
                    } else {
                        viewModel.goToPrevious()
                    }
                }
            }
    }
}

#Preview {
    DayTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
