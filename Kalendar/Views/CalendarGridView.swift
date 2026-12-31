//
//  CalendarGridView.swift
//  Kalendar
//

import SwiftUI

struct CalendarGridView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                    } else if newPhase == .idle, let currentMonth = scrolledMonth {
                        recenterWindowIfNeeded(for: currentMonth, edgeThreshold: recenterEdgeThreshold)
                    }
                }
                .onChange(of: scrolledMonth) { _, newMonth in
                    guard let newMonth else { return }
                    if let target = programmaticTargetMonth {
                        if newMonth == target {
                            programmaticTargetMonth = nil
                            recenterWindowIfNeeded(for: newMonth, edgeThreshold: recenterEdgeThreshold)
                        }
                        return
                    }
                    viewModel.setDisplayedMonth(newMonth)
                    recenterWindowIfNeeded(for: newMonth, edgeThreshold: 1)
                }
                .onChange(of: viewModel.scrollToDisplayedMonthTrigger) { _, _ in
                    let targetMonth = viewModel.displayedMonth
                    guard programmaticTargetMonth != targetMonth else { return }
                    scrollToMonth(targetMonth, using: proxy)
                }
                .onChange(of: viewModel.displayedMonth) { _, newMonth in
                    guard scrolledMonth != newMonth, programmaticTargetMonth != newMonth else { return }
                    scrollToMonth(newMonth, using: proxy)
                }
            }
        }
    }

    private func scrollToMonth(_ targetMonth: Date, using proxy: ScrollViewProxy) {
        if months.contains(targetMonth) {
            if reduceMotion {
                programmaticTargetMonth = nil
                scrolledMonth = targetMonth
                proxy.scrollTo(targetMonth, anchor: .top)
                recenterWindowIfNeeded(for: targetMonth, edgeThreshold: recenterEdgeThreshold)
            } else {
                programmaticTargetMonth = scrolledMonth == targetMonth ? nil : targetMonth
                withAnimation(.snappy(duration: 0.35)) {
                    proxy.scrollTo(targetMonth, anchor: .top)
                }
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
                        accessibilityLabel: viewModel.dayAccessibilityLabel(for: day.date),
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

    private func recenterWindowIfNeeded(for month: Date, edgeThreshold: Int) {
        guard let index = months.firstIndex(of: month) else { return }
        if index < edgeThreshold || index >= months.count - edgeThreshold {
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
    let accessibilityLabel: String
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    CalendarGridView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
        .padding()
}
