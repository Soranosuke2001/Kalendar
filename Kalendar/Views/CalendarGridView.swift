//
//  CalendarGridView.swift
//  Kalendar
//

import SwiftUI

struct CalendarGridView: View {
    let viewModel: CalendarViewModel
    var onSelectedRowCenterYChange: ((Date, CGFloat) -> Void)?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
    private let viewportHeight: CGFloat = 316
    private let windowRadius = 24
    private let recenterEdgeThreshold = 4

    @State private var anchorMonth: Date
    @State private var scrolledMonth: Date?
    @State private var programmaticTargetMonth: Date?

    init(
        viewModel: CalendarViewModel,
        onSelectedRowCenterYChange: ((Date, CGFloat) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onSelectedRowCenterYChange = onSelectedRowCenterYChange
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
                    guard viewModel.displayMode == .month else { return }
                    if newPhase == .interacting {
                        programmaticTargetMonth = nil
                    }
                }
                .onChange(of: scrolledMonth) { _, newMonth in
                    guard viewModel.displayMode == .month, let newMonth else { return }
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
                    guard viewModel.displayMode == .month else { return }
                    scrollToMonth(viewModel.displayedMonth, using: proxy)
                }
                .onChange(of: viewModel.displayedMonth) { _, newMonth in
                    guard viewModel.displayMode == .month else { return }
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
                    let isSelected = viewModel.isSelected(day.date)
                    DayCellView(
                        dayNumber: viewModel.dayNumber(for: day.date),
                        isToday: viewModel.isToday(day.date),
                        isSelected: isSelected,
                        isHoliday: viewModel.isHoliday(day.date),
                        eventColors: viewModel.eventColors(for: day.date),
                        theme: viewModel.settings.theme
                    ) {
                        withAnimation(.snappy(duration: 0.2)) {
                            viewModel.selectDate(day.date)
                        }
                    }
                    .background {
                        if isSelected {
                            Color.clear
                                .onGeometryChange(for: Int.self) { proxy in
                                    // DayCellView has 2pt top padding + 17pt half of the 34pt day circle.
                                    let centerY = proxy.frame(in: .named(CalendarModeCoordinateSpace.monthLayer)).minY + 19
                                    return centerY.isFinite ? Int(centerY.rounded()) : Int.min
                                } action: { roundedCenterY in
                                    guard viewModel.displayMode == .month, roundedCenterY != Int.min else { return }
                                    onSelectedRowCenterYChange?(day.date, CGFloat(roundedCenterY))
                                }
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
    }
}

#Preview {
    CalendarGridView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
        .padding()
}
