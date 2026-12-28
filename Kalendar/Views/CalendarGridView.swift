//
//  CalendarGridView.swift
//  Kalendar
//

import SwiftUI

struct CalendarGridView: View {
    let viewModel: CalendarViewModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
    private let viewportHeight: CGFloat = 316
    private let windowRadius = 24
    private let recenterEdgeThreshold = 4

    @State private var anchorMonth: Date
    @State private var scrolledMonth: Date?
    @State private var programmaticTargetMonth: Date?

    init(viewModel: CalendarViewModel) {
        self.viewModel = viewModel
        _anchorMonth = State(initialValue: viewModel.displayedMonth)
        _scrolledMonth = State(initialValue: viewModel.displayedMonth)
    }

    private var months: [Date] {
        viewModel.monthWindow(centeredOn: anchorMonth, radius: windowRadius)
    }

    var body: some View {
        VStack(spacing: 8) {
            weekdayHeader

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(months, id: \.self) { month in
                            monthGrid(for: month)
                                .frame(height: viewportHeight, alignment: .top)
                                .id(month)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollPosition(id: $scrolledMonth, anchor: .center)
                .frame(height: viewportHeight)
                .onScrollPhaseChange { _, newPhase in
                    if newPhase == .interacting {
                        programmaticTargetMonth = nil
                    }
                }
                .onChange(of: scrolledMonth) { _, newMonth in
                    guard let newMonth else { return }
                    if let target = programmaticTargetMonth {
                        if newMonth == target {
                            programmaticTargetMonth = nil
                            recenterWindowIfNeeded(for: newMonth)
                        }
                        return
                    }
                    viewModel.setDisplayedMonth(newMonth)
                    recenterWindowIfNeeded(for: newMonth)
                }
                .onChange(of: viewModel.scrollToDisplayedMonthTrigger) { _, _ in
                    scrollToMonth(viewModel.displayedMonth, using: proxy)
                }
                .onChange(of: viewModel.displayedMonth) { _, newMonth in
                    guard scrolledMonth != newMonth else { return }
                    scrollToMonth(newMonth, using: proxy)
                }
            }
        }
    }

    private func scrollToMonth(_ targetMonth: Date, using proxy: ScrollViewProxy) {
        if months.contains(targetMonth) {
            programmaticTargetMonth = scrolledMonth == targetMonth ? nil : targetMonth
            withAnimation(.snappy(duration: 0.35)) {
                proxy.scrollTo(targetMonth, anchor: .top)
            }
        } else {
            programmaticTargetMonth = nil
            anchorMonth = targetMonth
            scrolledMonth = targetMonth
            DispatchQueue.main.async {
                proxy.scrollTo(targetMonth, anchor: .top)
            }
        }
    }

    private func monthGrid(for month: Date) -> some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(viewModel.daysInMonthGrid(for: month)) { day in
                if day.isCurrentMonth {
                    DayCellView(
                        dayNumber: viewModel.dayNumber(for: day.date),
                        isToday: viewModel.isToday(day.date),
                        isSelected: viewModel.isSelected(day.date),
                        isHoliday: viewModel.isHoliday(day.date),
                        eventColors: viewModel.eventColors(for: day.date),
                        theme: viewModel.settings.theme
                    ) {
                        withAnimation(.snappy(duration: 0.2)) {
                            viewModel.selectDate(day.date)
                        }
                    }
                } else {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: 47)
                }
            }
        }
    }

    private func recenterWindowIfNeeded(for month: Date) {
        guard let index = months.firstIndex(of: month) else { return }
        if index < recenterEdgeThreshold || index >= months.count - recenterEdgeThreshold {
            anchorMonth = month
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
    let isToday: Bool
    let isSelected: Bool
    let isHoliday: Bool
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
                            .fill(color)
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
        return theme.resolvedDateTextColor(isCurrentMonth: true, isHoliday: isHoliday)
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
