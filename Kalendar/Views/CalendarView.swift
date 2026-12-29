//
//  CalendarView.swift
//  Kalendar
//

import SwiftUI

struct CalendarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewModel: CalendarViewModel
    @State private var isShowingYearPicker = false

    @MainActor
    init(viewModel: CalendarViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? CalendarViewModel())
    }

    private var displayModeSelection: Binding<CalendarDisplayMode> {
        Binding(
            get: { viewModel.displayMode },
            set: { newMode in
                let animation: Animation = reduceMotion
                    ? .easeInOut(duration: 0.18)
                    : .spring(duration: 0.34, bounce: 0.0)
                withAnimation(animation) {
                    viewModel.displayMode = newMode
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Calendar View", selection: displayModeSelection) {
                    ForEach(CalendarDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)

                if viewModel.isSampleDataModeActive {
                    sampleDataBanner
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                }

                if viewModel.hasCalendarAccess {
                    navigationHeader
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)

                    activeModeContent
                } else {
                    calendarAccessUnavailableView
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        viewModel.activeSheet = .search
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .disabled(!viewModel.hasCalendarAccess)
                    .accessibilityLabel("Search Events")

                    Button("Today") {
                        withAnimation(.snappy(duration: 0.25)) {
                            viewModel.goToToday()
                        }
                    }
                    .disabled(viewModel.isOnTodayForCurrentMode)
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        viewModel.activeSheet = .addEvent
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .disabled(!viewModel.hasCalendarAccess)
                    .accessibilityLabel("Add Event")

                    Button {
                        viewModel.activeSheet = .settings
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }

                ToolbarItem(placement: .bottomBar) {
                    Button {
                        viewModel.activeSheet = .calendarFilter
                    } label: {
                        HStack(spacing: 6) {
                            Text("Calendars")
                            if !viewModel.calendarService.disabledCalendarIdentifiers.isEmpty {
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 6, height: 6)
                            }
                        }
                    }
                    .disabled(!viewModel.hasCalendarAccess)
                }
            }
            .sheet(
                item: $viewModel.activeSheet,
                onDismiss: {
                    viewModel.presentPendingSearchEventIfNeeded()
                }
            ) { sheet in
                sheetContent(for: sheet)
                    .preferredColorScheme(viewModel.settings.appearance.colorScheme)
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
                Text(viewModel.errorMessage ?? "")
            }
            .onChange(of: viewModel.settings.weekStart) { _, _ in
                viewModel.loadEventsForVisibleRange()
            }
            .onChange(of: viewModel.isSampleDataModeActive) { _, _ in
                viewModel.loadEventsForVisibleRange()
            }
            .task {
                await viewModel.requestAccessAndLoad()
            }
        }
        .preferredColorScheme(viewModel.settings.appearance.colorScheme)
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

        case .calendarFilter:
            CalendarFilterView(
                calendarService: viewModel.calendarService,
                theme: viewModel.settings.theme
            )

        case .settings:
            SettingsView(
                settings: viewModel.settings,
                onResetSampleData: {
                    viewModel.resetSampleData()
                }
            )
        }
    }

    private var sampleDataBanner: some View {
        Button {
            viewModel.activeSheet = .settings
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "flask.fill")
                    .font(.caption2)
                Text("Sample Data")
                    .font(.caption.weight(.semibold))
                Text("· Tap to manage")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .foregroundStyle(Color.orange)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sample Data Mode Active. Open Settings to manage.")
    }

    private var activeModeContent: some View {
        ZStack {
            switch viewModel.displayMode {
            case .year:
                VStack(spacing: 0) {
                    Divider()
                    YearCalendarView(viewModel: viewModel)
                }
                .zIndex(Double(CalendarDisplayMode.year.zoomLevel))
                .transition(modeTransition)

            case .month:
                VStack(spacing: 0) {
                    CalendarGridView(viewModel: viewModel)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)

                    Divider()

                    AgendaListView(viewModel: viewModel)
                }
                .zIndex(Double(CalendarDisplayMode.month.zoomLevel))
                .transition(modeTransition)

            case .week:
                WeekTimelineView(viewModel: viewModel)
                    .zIndex(Double(CalendarDisplayMode.week.zoomLevel))
                    .transition(modeTransition)

            case .day:
                VStack(spacing: 0) {
                    Divider()
                    DayTimelineView(viewModel: viewModel)
                }
                .zIndex(Double(CalendarDisplayMode.day.zoomLevel))
                .transition(modeTransition)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private var modeTransition: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: ZoomTransitionModifier(
                    viewModel: viewModel,
                    isActive: true,
                    isInsertion: true,
                    reduceMotion: reduceMotion
                ),
                identity: ZoomTransitionModifier(
                    viewModel: viewModel,
                    isActive: false,
                    isInsertion: true,
                    reduceMotion: reduceMotion
                )
            ),
            removal: .modifier(
                active: ZoomTransitionModifier(
                    viewModel: viewModel,
                    isActive: true,
                    isInsertion: false,
                    reduceMotion: reduceMotion
                ),
                identity: ZoomTransitionModifier(
                    viewModel: viewModel,
                    isActive: false,
                    isInsertion: false,
                    reduceMotion: reduceMotion
                )
            )
        )
    }

    private var navigationHeader: some View {
        let headerColor = viewModel.settings.theme.resolvedDateTextColor(isCurrentMonth: true)

        return HStack(spacing: 6) {
            if viewModel.displayMode == .day {
                Text("\(viewModel.dayHeaderWeekdayLabel),")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(headerColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .contentTransition(.numericText())
            }

            if viewModel.displayMode != .year {
                monthPickerButton(color: headerColor)
            }

            if viewModel.displayMode == .day {
                Text("\(viewModel.dayHeaderDayLabel),")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(headerColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .contentTransition(.numericText())
            }

            yearPickerButton(color: headerColor)

            Spacer()
        }
    }

    private func monthPickerButton(color: Color) -> some View {
        Menu {
            ForEach(Array(viewModel.monthNames.enumerated()), id: \.offset) { index, name in
                let monthNumber = index + 1
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.selectMonth(monthNumber)
                    }
                } label: {
                    if monthNumber == viewModel.displayedMonthNumber {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
            }
        } label: {
            Text(viewModel.headerMonthLabel)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .contentTransition(.numericText())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select month, currently \(viewModel.headerMonthLabel)")
    }

    private func yearPickerButton(color: Color) -> some View {
        Button {
            isShowingYearPicker = true
        } label: {
            Text(viewModel.headerYearLabel)
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .contentTransition(.numericText())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select year, currently \(viewModel.headerYearLabel)")
        .popover(isPresented: $isShowingYearPicker, arrowEdge: .top) {
            YearPickerPopoverView(
                years: viewModel.selectableYears(),
                selectedYear: viewModel.displayedYear
            ) { year in
                isShowingYearPicker = false
                withAnimation(.snappy(duration: 0.25)) {
                    viewModel.selectYear(year)
                }
            }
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
            } else if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                Link("Open Settings", destination: settingsURL)
                    .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct YearPickerPopoverView: View {
    let years: [Int]
    let selectedYear: Int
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
                                Text(String(year))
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

private struct ZoomTransitionModifier: ViewModifier {
    let viewModel: CalendarViewModel
    let isActive: Bool
    let isInsertion: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let isZoomIn = viewModel.modeTransitionDirection == .zoomIn
        let anchor = viewModel.modeTransitionAnchor

        let scale: CGFloat
        let opacity: Double
        if !isActive {
            scale = 1.0
            opacity = 1.0
        } else if reduceMotion {
            scale = 1.0
            opacity = 0.0
        } else if isInsertion {
            scale = isZoomIn ? 0.86 : 1.06
            opacity = 0.0
        } else {
            scale = isZoomIn ? 1.06 : 0.86
            opacity = 0.0
        }

        return content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemBackground))
            .compositingGroup()
            .scaleEffect(scale, anchor: anchor)
            .opacity(opacity)
    }
}

#Preview {
    CalendarView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
