//
//  CalendarGridView.swift
//  Kalendar
//

import SwiftUI

struct CalendarGridView: View {
    let viewModel: CalendarViewModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        VStack(spacing: 8) {
            weekdayHeader

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(viewModel.daysInMonthGrid) { day in
                    DayCellView(
                        dayNumber: viewModel.dayNumber(for: day.date),
                        isCurrentMonth: day.isCurrentMonth,
                        isToday: viewModel.isToday(day.date),
                        isSelected: viewModel.isSelected(day.date),
                        eventColors: viewModel.eventColors(for: day.date),
                        theme: viewModel.settings.theme
                    ) {
                        withAnimation(.snappy(duration: 0.2)) {
                            viewModel.selectDate(day.date)
                        }
                    }
                }
            }
        }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.weekdaySymbols, id: \.self) { symbol in
                Text(symbol.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct DayCellView: View {
    let dayNumber: String
    let isCurrentMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    let eventColors: [Color]
    let theme: CalendarTheme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text(dayNumber)
                    .font(.subheadline.weight(isSelected || isToday ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(textColor)
                    .frame(width: 34, height: 34)
                    .background(backgroundCircle)

                HStack(spacing: 3) {
                    ForEach(Array(eventColors.enumerated()), id: \.offset) { _, color in
                        Circle()
                            .fill(color.opacity(isCurrentMonth ? 1.0 : 0.35))
                            .frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var textColor: Color {
        if isSelected {
            return isToday ? theme.resolvedTodaySelectedTextColor : theme.resolvedSelectedDayTextColor
        }
        if isToday {
            return theme.resolvedTodayHighlightColor
        }
        return theme.resolvedDateTextColor(isCurrentMonth: isCurrentMonth)
    }

    @ViewBuilder
    private var backgroundCircle: some View {
        if isSelected {
            Circle()
                .fill(isToday ? theme.resolvedTodayHighlightColor : theme.resolvedSelectedDayCircleColor)
        } else if isToday {
            Circle()
                .fill(theme.resolvedTodayHighlightColor.opacity(0.16))
        } else {
            Color.clear
        }
    }
}

#Preview {
    CalendarGridView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
        .padding()
}
