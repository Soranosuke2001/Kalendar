//
//  YearCalendarView.swift
//  Kalendar
//

import SwiftUI

struct YearCalendarView: View {
    let viewModel: CalendarViewModel

    private let monthColumns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
    private let windowRadius = 10
    private let recenterEdgeThreshold = 2

    @State private var anchorYear: Int
    @State private var scrolledYear: Int?
    @State private var programmaticTargetYear: Int?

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
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 24) {
                    ForEach(years, id: \.self) { year in
                        yearSection(for: year)
                            .id(year)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .scrollTargetLayout()
            }
            .scrollPosition(id: $scrolledYear, anchor: .center)
            .onAppear {
                let targetYear = viewModel.displayedYear
                if !years.contains(targetYear) {
                    anchorYear = targetYear
                }
                scrolledYear = targetYear
                DispatchQueue.main.async {
                    proxy.scrollTo(targetYear, anchor: .top)
                }
            }
            .onScrollPhaseChange { _, newPhase in
                if newPhase == .interacting {
                    programmaticTargetYear = nil
                }
            }
            .onChange(of: scrolledYear) { _, newYear in
                guard let newYear else { return }
                if let target = programmaticTargetYear {
                    if newYear == target {
                        programmaticTargetYear = nil
                        recenterWindowIfNeeded(for: newYear)
                    }
                    return
                }
                viewModel.setDisplayedYear(newYear)
                recenterWindowIfNeeded(for: newYear)
            }
            .onChange(of: viewModel.scrollToDisplayedYearTrigger) { _, _ in
                scrollToYear(viewModel.displayedYear, using: proxy)
            }
            .onChange(of: viewModel.displayedYear) { _, newYear in
                guard scrolledYear != newYear else { return }
                scrollToYear(newYear, using: proxy)
            }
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

            LazyVGrid(columns: monthColumns, spacing: 14) {
                ForEach(viewModel.monthsInYear(year), id: \.self) { monthStart in
                    MiniMonthView(
                        monthLabel: viewModel.shortMonthLabel(for: monthStart),
                        accessibilityMonthLabel: "\(viewModel.wideMonthLabel(for: monthStart)) \(year)",
                        isCurrentMonth: viewModel.isCurrentMonth(monthStart),
                        days: viewModel.daysInMonthGrid(for: monthStart),
                        dayNumber: { viewModel.dayNumber(for: $0) },
                        isToday: { viewModel.isToday($0) },
                        isHoliday: { viewModel.isHoliday($0) },
                        theme: theme
                    ) {
                        withAnimation(.snappy(duration: 0.25)) {
                            viewModel.openMonthFromYear(monthStart)
                        }
                    }
                }
            }
        }
    }

    private func scrollToYear(_ targetYear: Int, using proxy: ScrollViewProxy) {
        guard programmaticTargetYear != targetYear else { return }
        if years.contains(targetYear) {
            programmaticTargetYear = scrolledYear == targetYear ? nil : targetYear
            withAnimation(.snappy(duration: 0.35)) {
                proxy.scrollTo(targetYear, anchor: .top)
            }
        } else {
            programmaticTargetYear = nil
            anchorYear = targetYear
            scrolledYear = targetYear
            DispatchQueue.main.async {
                proxy.scrollTo(targetYear, anchor: .top)
            }
        }
    }

    private func recenterWindowIfNeeded(for year: Int) {
        guard let index = years.firstIndex(of: year) else { return }
        if index < recenterEdgeThreshold || index >= years.count - recenterEdgeThreshold {
            anchorYear = year
        }
    }
}

private struct MiniMonthView: View {
    let monthLabel: String
    let accessibilityMonthLabel: String
    let isCurrentMonth: Bool
    let days: [CalendarDay]
    let dayNumber: (Date) -> String
    let isToday: (Date) -> Bool
    let isHoliday: (Date) -> Bool
    let theme: CalendarTheme
    let onTap: () -> Void

    private let dayRowHeight: CGFloat = 15
    private let dayRowSpacing: CGFloat = 2

    private var gridHeight: CGFloat {
        (dayRowHeight * 6) + (dayRowSpacing * 5)
    }

    private var weeks: [[CalendarDay]] {
        stride(from: 0, to: days.count, by: 7).map { startIndex in
            Array(days[startIndex..<min(startIndex + 7, days.count)])
        }
    }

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

                VStack(spacing: dayRowSpacing) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                        HStack(spacing: 0) {
                            ForEach(week) { day in
                                if day.isCurrentMonth {
                                    miniDayCell(for: day.date)
                                } else {
                                    Color.clear
                                        .frame(maxWidth: .infinity)
                                        .frame(height: dayRowHeight)
                                }
                            }
                        }
                    }
                }
                .frame(height: gridHeight, alignment: .top)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityMonthLabel)
        .accessibilityHint("Opens month view")
    }

    private func miniDayCell(for date: Date) -> some View {
        let today = isToday(date)
        let holiday = isHoliday(date)

        return Text(dayNumber(date))
            .font(.system(size: 9, weight: today ? .bold : (holiday ? .medium : .regular)))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(dayForegroundColor(isToday: today, isHoliday: holiday))
            .frame(width: dayRowHeight, height: dayRowHeight)
            .background {
                if today {
                    Circle().fill(theme.resolvedTodayHighlightColor)
                }
            }
            .frame(maxWidth: .infinity)
    }

    private func dayForegroundColor(isToday: Bool, isHoliday: Bool) -> Color {
        if isToday {
            return theme.resolvedTodaySelectedTextColor
        }
        return theme.resolvedDateTextColor(isCurrentMonth: true, isHoliday: isHoliday)
    }
}

#Preview {
    let viewModel = CalendarViewModel(previewEvents: CalendarEvent.mockEvents())
    viewModel.displayMode = .year
    return YearCalendarView(viewModel: viewModel)
}
