//
//  CalendarView.swift
//  Kalendar
//

import SwiftUI
import UIKit

struct CalendarView: View {
    private struct ActiveModeTransition: Equatable {
        let id: UUID
        let spec: CalendarModeTransitionSpec
    }

    private struct MeasuredMonthWeekCenter: Equatable {
        let date: Date
        let centerY: CGFloat
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: CalendarViewModel
    @State private var isShowingYearPicker = false
    @State private var activeTransition: ActiveModeTransition?
    @State private var isTransitionComplete = true
    @State private var measuredMonthWeekCenter: MeasuredMonthWeekCenter?
    @State private var measuredDayWeekStripFrame: CGRect?

    @MainActor
    init(viewModel: CalendarViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? CalendarViewModel())
    }

    private var modeSwitchAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.14)
            : .spring(duration: 0.35, bounce: 0.0)
    }

    private var displayModeSelection: Binding<CalendarDisplayMode> {
        Binding(
            get: { viewModel.displayMode },
            set: { newMode in
                transitionMode(to: newMode)
            }
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Calendar View", selection: displayModeSelection) {
                    ForEach(CalendarDisplayMode.allCases) { mode in
                        Text(mode.localizedTitle).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)

                if viewModel.hasCalendarAccess {
                    activeModeContent
                } else {
                    calendarAccessUnavailableView
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        viewModel.activeSheet = .settings
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItemGroup(placement: .topBarTrailing) {
                    if viewModel.settings.showTodayButton {
                        Button("Today") {
                            withAnimation(.snappy(duration: 0.25)) {
                                viewModel.goToToday()
                            }
                        }
                        .disabled(!viewModel.hasCalendarAccess || viewModel.isOnTodayForCurrentMode)
                    }

                    Button {
                        viewModel.activeSheet = .search
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .disabled(!viewModel.hasCalendarAccess)
                    .accessibilityLabel("Search Events")

                    Button {
                        viewModel.activeSheet = .addEvent
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .disabled(!viewModel.hasCalendarAccess)
                    .accessibilityLabel("Add Event")
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .sheet(
                item: $viewModel.activeSheet,
                onDismiss: {
                    viewModel.presentPendingSearchEventIfNeeded()
                }
            ) { sheet in
                sheetContent(for: sheet)
                    .preferredColorScheme(viewModel.settings.appearance.colorScheme)
                    .environment(\.locale, viewModel.settings.language.locale)
            }
            .alert(
                "Calendar Error",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    viewModel.errorMessage = nil
                }
            } message: {
                Text(LocalizedStringKey(viewModel.errorMessage ?? ""))
            }
            .onChange(of: viewModel.settings.weekStart) { _, _ in
                viewModel.loadEventsForVisibleRange()
            }
            .onChange(of: viewModel.isSampleDataModeActive) { _, _ in
                viewModel.loadEventsForVisibleRange()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    viewModel.handleSceneDidBecomeActive()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                viewModel.handleSignificantTimeChange()
            }
            .task {
                if !viewModel.hasCalendarAccess {
                    await viewModel.requestAccessAndLoad()
                }
            }
        }
        .preferredColorScheme(viewModel.settings.appearance.colorScheme)
        .environment(\.locale, viewModel.settings.language.locale)
    }

    @ViewBuilder
    private func sheetContent(for sheet: CalendarActiveSheet) -> some View {
        switch sheet {
        case .addEvent:
            AddEventView(
                initialDate: viewModel.selectedDate,
                writableCalendars: viewModel.calendarService.writableCalendars,
                defaultCalendarIdentifier: viewModel.calendarService.defaultCalendar?.id,
                defaultReminder: viewModel.settings.defaultReminder,
                defaultDurationMinutes: viewModel.settings.defaultEventDuration.minutes,
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat
            ) { draft, _ in
                withAnimation(.snappy) {
                    viewModel.createEvent(
                        title: draft.title,
                        startDate: draft.startDate,
                        endDate: draft.endDate,
                        isAllDay: draft.isAllDay,
                        location: draft.location,
                        notes: draft.notes,
                        calendarIdentifier: draft.calendarIdentifier,
                        reminder: draft.reminder,
                        recurrence: draft.recurrence
                    )
                }
            }

        case .editEvent(let event):
            AddEventView(
                initialDate: event.startDate,
                editingEvent: event,
                isReadOnly: !viewModel.canModifyEvent(event),
                writableCalendars: viewModel.calendarService.writableCalendars,
                defaultCalendarIdentifier: viewModel.calendarService.defaultCalendar?.id,
                defaultReminder: viewModel.settings.defaultReminder,
                defaultDurationMinutes: viewModel.settings.defaultEventDuration.minutes,
                calendar: viewModel.calendar,
                timeFormat: viewModel.settings.timeFormat,
                onDelete: { span in
                    withAnimation(.snappy) {
                        viewModel.deleteEvent(event, span: span)
                    }
                },
                onSave: { draft, span in
                    withAnimation(.snappy) {
                        viewModel.updateEvent(
                            originalEvent: event,
                            title: draft.title,
                            startDate: draft.startDate,
                            endDate: draft.endDate,
                            isAllDay: draft.isAllDay,
                            location: draft.location,
                            notes: draft.notes,
                            calendarIdentifier: draft.calendarIdentifier,
                            reminder: draft.reminder,
                            recurrence: draft.recurrence,
                            span: span
                        )
                    }
                }
            )

        case .search:
            EventSearchView(viewModel: viewModel)

        case .settings:
            SettingsView(
                settings: viewModel.settings,
                calendarService: viewModel.calendarService,
                onResetSampleData: {
                    viewModel.resetSampleData()
                }
            )
        }
    }

    private var activeModeContent: some View {
        GeometryReader { geometry in
            let containerSize = geometry.size

            ZStack {
                if shouldRenderMode(.year) {
                    YearCalendarView(viewModel: viewModel) { monthStart, cellFrame in
                        guard viewModel.displayMode == .year else { return }
                        let normalizedRect = CalendarNormalizedRect(frame: cellFrame, in: containerSize)
                        transitionMode(
                            to: .month,
                            tappedMonthStart: monthStart,
                            sourceMonthRect: normalizedRect
                        )
                    }
                    .modeTransitionTransform(
                        layerTransform(for: .year, containerHeight: containerSize.height)
                    )
                    .zIndex(Double(CalendarDisplayMode.year.hierarchyDepth))
                    .allowsHitTesting(viewModel.displayMode == .year)
                }

                if shouldRenderMode(.month) {
                    VStack(spacing: 0) {
                        navigationHeader(for: .month)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)

                        CalendarGridView(viewModel: viewModel) { measuredDate, rowCenterY in
                            guard activeTransition == nil else { return }
                            if rowCenterY >= 40, rowCenterY <= 440 {
                                measuredMonthWeekCenter = MeasuredMonthWeekCenter(
                                    date: measuredDate,
                                    centerY: rowCenterY
                                )
                            } else if let current = measuredMonthWeekCenter,
                                      viewModel.calendar.isDate(current.date, inSameDayAs: measuredDate) {
                                measuredMonthWeekCenter = nil
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)

                        Divider()

                        AgendaListView(viewModel: viewModel)
                    }
                    .modeTransitionTransform(
                        layerTransform(for: .month, containerHeight: containerSize.height)
                    )
                    .zIndex(Double(CalendarDisplayMode.month.hierarchyDepth))
                    .allowsHitTesting(viewModel.displayMode == .month)
                }

                if shouldRenderMode(.week) {
                    VStack(spacing: 0) {
                        navigationHeader(for: .week)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 10)

                        WeekTimelineView(viewModel: viewModel) { stripFrame in
                            guard activeTransition == nil,
                                  stripFrame.height > 10,
                                  stripFrame.minY >= 0 else { return }
                            measuredDayWeekStripFrame = stripFrame
                        }
                    }
                    .modeTransitionTransform(
                        layerTransform(for: .week, containerHeight: containerSize.height)
                    )
                    .zIndex(Double(CalendarDisplayMode.week.hierarchyDepth))
                    .allowsHitTesting(viewModel.displayMode == .week)
                }
            }
            .frame(width: containerSize.width, height: containerSize.height)
            .coordinateSpace(.named(CalendarModeCoordinateSpace.name))
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func shouldRenderMode(_ mode: CalendarDisplayMode) -> Bool {
        mode == viewModel.displayMode || mode == activeTransition?.spec.from
    }

    private func layerTransform(
        for mode: CalendarDisplayMode,
        containerHeight: CGFloat
    ) -> CalendarLayerTransform {
        guard let spec = activeTransition?.spec else {
            return .identity
        }
        if mode == spec.from {
            return spec.transform(
                for: .outgoing,
                isComplete: isTransitionComplete,
                containerHeight: containerHeight,
                reduceMotion: reduceMotion
            )
        }
        if mode == spec.to {
            return spec.transform(
                for: .incoming,
                isComplete: isTransitionComplete,
                containerHeight: containerHeight,
                reduceMotion: reduceMotion
            )
        }
        return .identity
    }

    private func transitionMode(
        to newMode: CalendarDisplayMode,
        tappedMonthStart: Date? = nil,
        sourceMonthRect: CalendarNormalizedRect? = nil
    ) {
        let currentMode = viewModel.displayMode
        guard currentMode != newMode else { return }

        let anchorMonth = tappedMonthStart ?? viewModel.displayedMonth
        let matchingMeasuredRowCenterY: CGFloat?
        if let measured = measuredMonthWeekCenter,
           viewModel.calendar.isDate(measured.date, inSameDayAs: viewModel.selectedDate) {
            matchingMeasuredRowCenterY = measured.centerY
        } else {
            matchingMeasuredRowCenterY = nil
        }

        guard let spec = CalendarModeTransitionSpec.resolve(
            from: currentMode,
            to: newMode,
            displayedMonth: anchorMonth,
            selectedDate: viewModel.selectedDate,
            calendar: viewModel.calendar,
            sourceMonthRect: sourceMonthRect,
            measuredMonthWeekCenterY: matchingMeasuredRowCenterY,
            measuredDayWeekStripFrame: measuredDayWeekStripFrame
        ) else {
            return
        }

        isShowingYearPicker = false
        let transitionID = UUID()

        // Commit the start frame without animation so the outgoing layer keeps its structural
        // identity at rest while the incoming layer mounts at its initial transition transform.
        var initialTransaction = Transaction()
        initialTransaction.disablesAnimations = true
        withTransaction(initialTransaction) {
            activeTransition = ActiveModeTransition(id: transitionID, spec: spec)
            isTransitionComplete = false
            if let tappedMonthStart {
                viewModel.openMonthFromYear(tappedMonthStart)
            } else {
                viewModel.displayMode = newMode
            }
        }

        // Start the animated transition on the next run-loop turn after SwiftUI commits the start frame.
        DispatchQueue.main.async {
            guard activeTransition?.id == transitionID else { return }
            withAnimation(modeSwitchAnimation, completionCriteria: .removed) {
                isTransitionComplete = true
            } completion: {
                guard activeTransition?.id == transitionID else { return }
                var cleanupTransaction = Transaction()
                cleanupTransaction.disablesAnimations = true
                withTransaction(cleanupTransaction) {
                    activeTransition = nil
                }
            }
        }
    }

    private var isJapaneseLocale: Bool {
        viewModel.settings.language.resolvedLanguage() == .japanese
    }

    private func navigationHeader(for mode: CalendarDisplayMode) -> some View {
        let headerColor = viewModel.settings.theme.resolvedDateTextColor(isCurrentMonth: true)
        let dayLabel = viewModel.headerDayLabel(for: mode)
        let showDay = mode == .week && !dayLabel.isEmpty

        return HStack(spacing: 6) {
            if isJapaneseLocale {
                yearPickerButton(for: mode, color: headerColor)
                monthPickerButton(for: mode, color: headerColor)
                if showDay {
                    headerDayText(dayLabel: dayLabel, color: headerColor)
                }
            } else {
                monthPickerButton(for: mode, color: headerColor)
                if showDay {
                    headerDayText(dayLabel: dayLabel, color: headerColor)
                }
                yearPickerButton(for: mode, color: headerColor)
            }

            Spacer()
        }
    }

    private func headerDayText(dayLabel: String, color: Color) -> some View {
        let displayDayLabel = isJapaneseLocale
            ? "\(dayLabel)日"
            : "\(dayLabel),"
        return Text(verbatim: displayDayLabel)
            .font(.title3.weight(.bold))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .contentTransition(.numericText())
    }

    private func monthPickerButton(for mode: CalendarDisplayMode, color: Color) -> some View {
        let monthLabel = viewModel.headerMonthLabel(for: mode)
        let currentMonthNumber = viewModel.displayedMonthNumber(for: mode)

        return Menu {
            ForEach(Array(viewModel.monthNames.enumerated()), id: \.offset) { index, name in
                let monthNumber = index + 1
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.selectMonth(monthNumber)
                    }
                } label: {
                    if monthNumber == currentMonthNumber {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
        } label: {
            Text(monthLabel)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .contentTransition(.numericText())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select month, currently \(monthLabel)")
    }

    private func yearPickerButton(for mode: CalendarDisplayMode, color: Color) -> some View {
        let yearLabel = viewModel.headerYearLabel(for: mode)
        let currentYear = viewModel.displayedYear(for: mode)
        let displayYearLabel = isJapaneseLocale
            ? "\(yearLabel)年"
            : yearLabel

        return Button {
            isShowingYearPicker = true
        } label: {
            Text(verbatim: displayYearLabel)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .contentTransition(.numericText())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select year, currently \(yearLabel)")
        .popover(
            isPresented: Binding(
                get: { isShowingYearPicker && viewModel.displayMode == mode },
                set: { isPresented in
                    if !isPresented && viewModel.displayMode == mode {
                        isShowingYearPicker = false
                    }
                }
            ),
            arrowEdge: .top
        ) {
            YearPickerPopoverView(
                years: viewModel.selectableYears(),
                selectedYear: currentYear,
                isJapaneseLocale: isJapaneseLocale
            ) { year in
                isShowingYearPicker = false
                withAnimation(.snappy(duration: 0.25)) {
                    viewModel.selectYear(year)
                }
            }
            .environment(\.locale, viewModel.settings.language.locale)
            .presentationCompactAdaptation(.popover)
        }
    }

    private var calendarAccessUnavailableView: some View {
        ContentUnavailableView {
            Label("Calendar Access Needed", systemImage: "calendar.badge.exclamationmark")
        } description: {
            Text("Allow Kalendar to access your Apple Calendar events to view and manage your schedule.")
        } actions: {
            if viewModel.canRequestCalendarAccess {
                Button("Allow Access") {
                    Task {
                        await viewModel.requestAccessAndLoad()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            } else if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                Link("Open Settings", destination: settingsURL)
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct YearPickerPopoverView: View {
    let years: [Int]
    let selectedYear: Int
    var isJapaneseLocale: Bool = false
    let onSelect: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(years, id: \.self) { year in
                        let isSelected = year == selectedYear
                        Button {
                            onSelect(year)
                        } label: {
                            HStack {
                                Text(verbatim: isJapaneseLocale ? "\(year)年" : String(year))
                                    .font(.body.weight(isSelected ? .semibold : .regular))
                                    .monospacedDigit()
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .id(year)
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(width: 150, height: 260)
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo(selectedYear, anchor: .center)
                }
            }
        }
    }
}

private nonisolated struct VerticalApertureShape: Shape {
    var topInset: CGFloat
    var bottomInset: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topInset, bottomInset) }
        set {
            topInset = newValue.first
            bottomInset = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let minY = min(max(topInset, 0), rect.height)
        let maxY = max(minY, rect.height - max(bottomInset, 0))
        return Path(CGRect(x: 0, y: minY, width: rect.width, height: maxY - minY))
    }
}

private extension View {
    func modeTransitionTransform(_ transform: CalendarLayerTransform) -> some View {
        self
            .clipShape(
                VerticalApertureShape(
                    topInset: transform.clipTopInset,
                    bottomInset: transform.clipBottomInset
                )
            )
            .scaleEffect(transform.scale, anchor: transform.anchor)
            .offset(y: transform.offsetY)
            .opacity(transform.opacity)
    }
}

#Preview {
    CalendarView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
