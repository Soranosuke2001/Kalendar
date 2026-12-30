//
//  YearCalendarView.swift
//  Kalendar
//

import SwiftUI

struct YearCalendarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let viewModel: CalendarViewModel

    private let windowRadius = 5
    private let recenterEdgeThreshold = 2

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
        GeometryReader { geometry in
            let pageHeight = geometry.size.height

            if pageHeight > 0 {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            ForEach(years, id: \.self) { year in
                                yearSection(for: year)
                                    .padding(.horizontal, 16)
                                    .padding(.top, 10)
                                    .padding(.bottom, 12)
                                    .frame(height: pageHeight)
                                    .id(year)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .frame(height: pageHeight)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $scrolledYear, anchor: .center)
                    .onAppear {
                        let target = viewModel.displayedYear
                        if !years.contains(target) {
                            anchorYear = target
                        }
                        scrolledYear = target
                        proxy.scrollTo(target, anchor: .top)
                    }
                    .onScrollPhaseChange { _, newPhase in
                        let activeScroll = newPhase == .interacting || newPhase == .decelerating
                        isUserScrolling = activeScroll
                        if newPhase == .idle, let settledYear = scrolledYear {
                            if settledYear != viewModel.displayedYear {
                                viewModel.setDisplayedYear(settledYear)
                            }
                            recenterWindowIfNeeded(for: settledYear, using: proxy)
                        }
                    }
                    .onChange(of: scrolledYear) { _, newYear in
                        guard isUserScrolling, let newYear else { return }
                        viewModel.setDisplayedYear(newYear)
                    }
                    .onChange(of: viewModel.scrollToDisplayedYearTrigger) { _, _ in
                        jumpToYear(viewModel.displayedYear, using: proxy)
                    }
                    .onChange(of: viewModel.displayedYear) { _, newYear in
                        guard !isUserScrolling, scrolledYear != newYear else { return }
                        jumpToYear(newYear, using: proxy)
                    }
                }
            }
        }
    }

    private func yearSection(for year: Int) -> some View {
        let theme = viewModel.settings.theme
        let months = viewModel.monthsInYear(year)

        return VStack(spacing: 12) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { col in
                        let monthIndex = row * 3 + col
                        if monthIndex < months.count {
                            let monthStart = months[monthIndex]
                            MiniMonthView(
                                monthLabel: viewModel.shortMonthLabel(for: monthStart),
                                accessibilityMonthLabel: "\(viewModel.wideMonthLabel(for: monthStart)) \(year)",
                                isCurrentMonth: viewModel.isCurrentMonth(monthStart),
                                days: miniDayItems(for: monthStart),
                                theme: theme
                            ) {
                                let animation: Animation = reduceMotion
                                    ? .easeInOut(duration: 0.16)
                                    : .easeOut(duration: 0.22)
                                withAnimation(animation) {
                                    viewModel.openMonthFromYear(monthStart)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    private func jumpToYear(_ targetYear: Int, using proxy: ScrollViewProxy) {
        if years.contains(targetYear) {
            withAnimation(.easeOut(duration: 0.25)) {
                scrolledYear = targetYear
                proxy.scrollTo(targetYear, anchor: .top)
            }
        } else {
            anchorYear = targetYear
            scrolledYear = targetYear
            DispatchQueue.main.async {
                proxy.scrollTo(targetYear, anchor: .top)
            }
        }
    }

    private func recenterWindowIfNeeded(for year: Int, using proxy: ScrollViewProxy) {
        guard let index = years.firstIndex(of: year) else { return }
        if index < recenterEdgeThreshold || index >= years.count - recenterEdgeThreshold {
            anchorYear = year
            scrolledYear = year
            DispatchQueue.main.async {
                proxy.scrollTo(year, anchor: .top)
            }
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
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
            let fontSize = max(8, min(11, rowHeight * 0.56))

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
                    .font(.system(size: fontSize, weight: weight).monospacedDigit())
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
