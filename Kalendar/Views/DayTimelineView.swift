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
            .onHorizontalSwipe(
                onNext: { viewModel.goToNext() },
                onPrevious: { viewModel.goToPrevious() }
            )
        }
    }
}

#Preview {
    DayTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
