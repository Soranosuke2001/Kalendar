//
//  WeekTimelineView.swift
//  Kalendar
//

import SwiftUI

struct WeekTimelineView: View {
    let viewModel: CalendarViewModel

    var body: some View {
        VStack(spacing: 0) {
            weekHeaderStrip
                .padding(.horizontal, 12)
                .padding(.bottom, 10)

            Divider()

            if !viewModel.selectedDayAllDayEvents.isEmpty {
                AllDayBannerView(events: viewModel.selectedDayAllDayEvents) { event in
                    viewModel.editingEvent = event
                }
                Divider()
            }

            HourlyTimelineView(
                date: viewModel.selectedDate,
                layouts: viewModel.selectedDayTimedLayouts,
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat
            ) { event in
                viewModel.editingEvent = event
            }
            .id(viewModel.selectedDate)
        }
    }

    private var weekHeaderStrip: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.daysInSelectedWeek, id: \.self) { day in
                let isSelected = viewModel.isSelected(day)
                let isToday = viewModel.isToday(day)
                let colors = viewModel.eventColors(for: day)

                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        viewModel.selectDate(day)
                    }
                } label: {
                    VStack(spacing: 6) {
                        Text(viewModel.shortWeekday(for: day).uppercased())
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isToday ? Color.accentColor : .secondary)

                        Text(viewModel.dayNumber(for: day))
                            .font(.subheadline.weight(isSelected || isToday ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(dayTextColor(isSelected: isSelected, isToday: isToday))
                            .frame(width: 34, height: 34)
                            .background(dayBackground(isSelected: isSelected, isToday: isToday))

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

    private func dayTextColor(isSelected: Bool, isToday: Bool) -> Color {
        if isSelected {
            return isToday ? .white : Color(.systemBackground)
        }
        if isToday {
            return .accentColor
        }
        return .primary
    }

    @ViewBuilder
    private func dayBackground(isSelected: Bool, isToday: Bool) -> some View {
        if isSelected {
            Circle()
                .fill(isToday ? Color.accentColor : Color.primary)
        } else if isToday {
            Circle()
                .fill(Color.accentColor.opacity(0.14))
        } else {
            Color.clear
        }
    }
}

#Preview {
    WeekTimelineView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
