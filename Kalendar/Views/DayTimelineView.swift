//
//  DayTimelineView.swift
//  Kalendar
//

import SwiftUI

struct DayTimelineView: View {
    let viewModel: CalendarViewModel

    var body: some View {
        VStack(spacing: 0) {
            if !viewModel.selectedDayAllDayEvents.isEmpty {
                AllDayBannerView(events: viewModel.selectedDayAllDayEvents)
                Divider()
            }

            HourlyTimelineView(
                date: viewModel.selectedDate,
                layouts: viewModel.selectedDayTimedLayouts,
                calendar: viewModel.calendar
            )
            .id(viewModel.selectedDate)
        }
    }
}

#Preview {
    DayTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
