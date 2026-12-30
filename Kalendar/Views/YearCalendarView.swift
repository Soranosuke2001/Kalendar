//
//  YearCalendarView.swift
//  Kalendar
//

import SwiftUI

struct YearCalendarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewModel: CalendarViewModel

    private let monthColumns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
    private let windowRadius = 5
    private let recenterEdgeThreshold = 2
    private let yearSectionHeight: CGFloat = 568

    @State private var anchorYear: Int
    @State private var scrolledYear: Int?
    @State private var isUserScrolling = false

    init(viewModel: CalendarViewModel) {
        self.viewModel = viewModel
        let initialYear = viewModel.displayedYear
        _anchorYear = State(initialValue: initialYear)
        _scrolledYear = State(initialValue: initialYear)
    }

    private var years: [Int] {
        viewModel.yearWindow(centeredOn: anchorYear, radius: windowRadius)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 20) {
                ForEach(years, id: \.self) { year in
                    yearSection(for: year)
                        .frame(height: yearSectionHeight, alignment: .top)
                        .id(year)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .scrollTargetLayout()
        }
        .scrollPosition(id: $scrolledYear, anchor: .top)
        .onScrollPhaseChange { _, newPhase in
            let activeScroll = newPhase == .interacting || newPhase == .decelerating
            isUserScrolling = activeScroll
            if newPhase == .idle {
                recenterWindowIfNeeded(for: viewModel.displayedYear)
            }
        }
        .onChange(of: scrolledYear) { _, newYear in
            guard isUserScrolling, let newYear else { return }
            viewModel.setDisplayedYear(newYear)
        }
        .onChange(of: viewModel.scrollToDisplayedYearTrigger) { _, _ in
            jumpToYear(viewModel.displayedYear)
        }
        .onChange(of: viewModel.displayedYear) { _, newYear in
            guard !isUserScrolling, scrolledYear != newYear else { return }
            jumpToYear(newYear)
        }
    }

    private func yearSection(for year: Int) -> some View {
        let theme = viewModel.settings.theme
        let isCurrentYear = viewModel.isCurrentYear(year)

        return VStack(alignment: .leading, spacing: 10) {
            Text(String(year))
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(
                    isCurrentYear
                        ? theme.resolvedTodayHighlightColor
                        : theme.resolvedDateTextColor(isCurrentMonth: true)
                )

            Divider()

            LazyVGrid(columns: monthColumns, spacing: 12) {
                ForEach(viewModel.monthsInYear(year), id: \.self) { monthStart in
                    MiniMonthView(
                        monthLabel: viewModel.shortMonthLabel(for: monthStart),
                        accessibilityMonthLabel: "\(viewModel.wideMonthLabel(for: monthStart)) \(year)",
                        isCurrentMonth: viewModel.isCurrentMonth(monthStart),
                        days: miniDayItems(for: monthStart),
                        theme: theme
                    ) {
                        let animation: Animation = reduceMotion
                            ? .easeInOut(duration: 0.16)
                            : .snappy(duration: 0.26, extraBounce: 0)
                        withAnimation(animation) {
                            viewModel.openMonthFromYear(monthStart)
                        }
                    }
                }
            }
        }
    }

    private func miniDayItems(for monthStart: Date) -> [MiniDayItem] {
        let gridDays = viewModel.daysInMonthGrid(for: monthStart)
        var items: [MiniDayItem] = []
        items.reserveCapacity(31)

        for (index, day) in gridDays.enumerated() where day.isCurrentMonth {
            items.append(
                MiniDayItem(
                    column: index % 7,
                    row: index / 7,
                    text: viewModel.dayNumber(for: day.date),
                    isToday: viewModel.isToday(day.date),
                    isHoliday: viewModel.isHoliday(day.date)
                )
            )
        }
        return items
    }

    private func jumpToYear(_ targetYear: Int) {
        if years.contains(targetYear) {
            withAnimation(.snappy(duration: 0.3)) {
                scrolledYear = targetYear
            }
        } else {
            anchorYear = targetYear
            scrolledYear = targetYear
        }
    }

    private func recenterWindowIfNeeded(for year: Int) {
        guard let index = years.firstIndex(of: year) else { return }
        if index < recenterEdgeThreshold || index >= years.count - recenterEdgeThreshold {
            anchorYear = year
            scrolledYear = year
        }
    }
}

private struct MiniDayItem {
    let column: Int
    let row: Int
    let text: String
    let isToday: Bool
    let isHoliday: Bool
}

private struct MiniMonthView: View {
    let monthLabel: String
    let accessibilityMonthLabel: String
    let isCurrentMonth: Bool
    let days: [MiniDayItem]
    let theme: CalendarTheme
    let onTap: () -> Void

    private let gridHeight: CGFloat = 96

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                Text(monthLabel)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(
                        isCurrentMonth
                            ? theme.resolvedTodayHighlightColor
                            : theme.resolvedDateTextColor(isCurrentMonth: true)
                    )
                    .lineLimit(1)

                MiniMonthDaysCanvas(days: days, theme: theme)
                    .frame(maxWidth: .infinity)
                    .frame(height: gridHeight)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityMonthLabel)
        .accessibilityHint("Opens month view")
    }
}

private struct MiniMonthDaysCanvas: View {
    let days: [MiniDayItem]
    let theme: CalendarTheme

    var body: some View {
        let todayFillColor = theme.resolvedTodayHighlightColor
        let todayTextColor = theme.resolvedTodaySelectedTextColor
        let holidayTextColor = theme.resolvedHolidayDateTextColor(isCurrentMonth: true)
        let regularTextColor = theme.resolvedDateTextColor(isCurrentMonth: true)

        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let columnWidth = size.width / 7.0
            let rowHeight = size.height / 6.0
            let circleDiameter = max(0, min(columnWidth, rowHeight) - 1.0)

            for item in days {
                let center = CGPoint(
                    x: (CGFloat(item.column) + 0.5) * columnWidth,
                    y: (CGFloat(item.row) + 0.5) * rowHeight
                )

                if item.isToday {
                    let circleRect = CGRect(
                        x: center.x - circleDiameter / 2.0,
                        y: center.y - circleDiameter / 2.0,
                        width: circleDiameter,
                        height: circleDiameter
                    )
                    context.fill(Path(ellipseIn: circleRect), with: .color(todayFillColor))
                }

                let foreground: Color
                let weight: Font.Weight
                if item.isToday {
                    foreground = todayTextColor
                    weight = .bold
                } else if item.isHoliday {
                    foreground = holidayTextColor
                    weight = .medium
                } else {
                    foreground = regularTextColor
                    weight = .regular
                }

                let label = Text(item.text)
                    .font(.system(size: 9, weight: weight).monospacedDigit())
                    .foregroundStyle(foreground)
                context.draw(context.resolve(label), at: center, anchor: .center)
            }
        }
        .allowsHitTesting(false)
    }
}

#Preview {
    let viewModel = CalendarViewModel(previewEvents: CalendarEvent.mockEvents())
    viewModel.displayMode = .year
    return YearCalendarView(viewModel: viewModel)
}
