//
//  YearCalendarView.swift
//  Kalendar
//

import SwiftUI

struct YearCalendarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let viewModel: CalendarViewModel
    var onSelectMonth: ((Date, CGRect) -> Void)?

    private let windowRadius = 10
    private let recenterEdgeThreshold = 3

    @State private var anchorYear: Int
    @State private var scrolledYear: Int?
    @State private var programmaticTargetYear: Int?
    @State private var yearPickerAnchorYear: Int?

    init(viewModel: CalendarViewModel, onSelectMonth: ((Date, CGRect) -> Void)? = nil) {
        self.viewModel = viewModel
        self.onSelectMonth = onSelectMonth
        _anchorYear = State(initialValue: viewModel.displayedYear)
        _scrolledYear = State(initialValue: viewModel.displayedYear)
    }

    private var years: [Int] {
        viewModel.yearWindow(centeredOn: anchorYear, radius: windowRadius)
    }

    var body: some View {
        GeometryReader { geometry in
            let sectionHeight = max(geometry.size.height, 420)

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(years, id: \.self) { year in
                            yearSection(for: year)
                                .frame(height: sectionHeight, alignment: .top)
                                .id(year)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollPosition(id: $scrolledYear, anchor: .center)
                .onScrollPhaseChange { _, newPhase in
                    guard viewModel.displayMode == .year else { return }
                    if newPhase == .interacting {
                        programmaticTargetYear = nil
                    } else if newPhase == .idle, let currentYear = scrolledYear {
                        recenterWindowIfNeeded(for: currentYear, edgeThreshold: recenterEdgeThreshold)
                    }
                }
                .onChange(of: scrolledYear) { _, newYear in
                    guard viewModel.displayMode == .year, let newYear else { return }
                    if let target = programmaticTargetYear {
                        if newYear == target {
                            programmaticTargetYear = nil
                            recenterWindowIfNeeded(for: newYear, edgeThreshold: recenterEdgeThreshold)
                        }
                        return
                    }
                    viewModel.setDisplayedYear(newYear)
                    recenterWindowIfNeeded(for: newYear, edgeThreshold: 1)
                }
                .onChange(of: viewModel.scrollToDisplayedMonthTrigger) { _, _ in
                    guard viewModel.displayMode == .year else { return }
                    let targetYear = viewModel.displayedYear
                    guard programmaticTargetYear != targetYear else { return }
                    scrollToYear(targetYear, using: proxy)
                }
                .onChange(of: viewModel.displayedYear) { _, newYear in
                    guard viewModel.displayMode == .year else { return }
                    guard scrolledYear != newYear, programmaticTargetYear != newYear else { return }
                    scrollToYear(newYear, using: proxy)
                }
            }
        }
    }

    private func scrollToYear(_ targetYear: Int, using proxy: ScrollViewProxy) {
        if years.contains(targetYear) {
            if reduceMotion {
                programmaticTargetYear = nil
                scrolledYear = targetYear
                proxy.scrollTo(targetYear, anchor: .top)
                recenterWindowIfNeeded(for: targetYear, edgeThreshold: recenterEdgeThreshold)
            } else {
                programmaticTargetYear = scrolledYear == targetYear ? nil : targetYear
                withAnimation(.snappy(duration: 0.35)) {
                    proxy.scrollTo(targetYear, anchor: .top)
                }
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

    private func recenterWindowIfNeeded(for year: Int, edgeThreshold: Int) {
        guard let index = years.firstIndex(of: year) else { return }
        let nearLowerEdge = index < edgeThreshold && years.first != 1
        let nearUpperEdge = index >= years.count - edgeThreshold
        if nearLowerEdge || nearUpperEdge {
            anchorYear = year
        }
    }

    private var isJapaneseLocale: Bool {
        viewModel.settings.language.resolvedLanguage() == .japanese
    }

    private func yearSection(for year: Int) -> some View {
        let theme = viewModel.settings.theme
        let months = viewModel.monthsInYear(year)
        let isCurrentYear = viewModel.isCurrentYear(year)

        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    yearPickerAnchorYear = year
                } label: {
                    Text(verbatim: isJapaneseLocale ? "\(year)年" : String(year))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(
                            isCurrentYear
                                ? theme.resolvedTodayHighlightColor
                                : theme.resolvedDateTextColor(isCurrentMonth: true)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel("Select year, currently \(String(year))")
                .popover(
                    isPresented: Binding(
                        get: { yearPickerAnchorYear == year },
                        set: { isPresented in
                            if !isPresented && yearPickerAnchorYear == year {
                                yearPickerAnchorYear = nil
                            }
                        }
                    ),
                    arrowEdge: .top
                ) {
                    YearPickerPopoverView(
                        years: viewModel.selectableYears(),
                        selectedYear: viewModel.displayedYear,
                        isJapaneseLocale: isJapaneseLocale
                    ) { selectedYear in
                        yearPickerAnchorYear = nil
                        viewModel.selectYear(selectedYear)
                    }
                    .environment(\.locale, viewModel.settings.language.locale)
                    .presentationCompactAdaptation(.popover)
                }

                Divider()
            }

            VStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { col in
                            let monthIndex = row * 3 + col
                            if monthIndex < months.count {
                                let monthStart = months[monthIndex]
                                let wideMonth = viewModel.wideMonthLabel(for: monthStart)
                                let accessibilityMonth = isJapaneseLocale
                                    ? "\(year)年\(wideMonth)"
                                    : "\(wideMonth) \(year)"
                                MiniMonthView(
                                    monthLabel: viewModel.shortMonthLabel(for: monthStart),
                                    accessibilityMonthLabel: accessibilityMonth,
                                    isCurrentMonth: viewModel.isCurrentMonth(monthStart),
                                    days: miniDayItems(for: monthStart),
                                    theme: theme
                                ) { cellFrame in
                                    if let onSelectMonth {
                                        onSelectMonth(monthStart, cellFrame)
                                    } else {
                                        viewModel.openMonthFromYear(monthStart)
                                    }
                                }
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 20)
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
}

private struct MiniDayItem: Equatable {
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
    let onTap: (CGRect) -> Void

    var body: some View {
        GeometryReader { geometry in
            Button {
                onTap(geometry.frame(in: .named(CalendarModeCoordinateSpace.name)))
            } label: {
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
                        .equatable()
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
}

private struct MiniMonthDaysCanvas: View, Equatable {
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
            let fontSize = max(5, min(11, min(rowHeight * 0.56, circleDiameter * 0.72)))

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
