//
//  CalendarView.swift
//  Kalendar
//

import SwiftUI

struct CalendarView: View {
    @State private var viewModel: CalendarViewModel
    @State private var isShowingYearPicker = false

    @MainActor
    init(viewModel: CalendarViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? CalendarViewModel())
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Calendar View", selection: $viewModel.displayMode) {
                    ForEach(CalendarDisplayMode.allCases) { mode in
                        Text(mode.localizedTitle).tag(mode)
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
            .task {
                await viewModel.requestAccessAndLoad()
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

    private var sampleDataBanner: some View {
        Button {
            viewModel.activeSheet = .settings
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "flask.fill")
                    .font(.caption2)
                Text(verbatim: "Sample Data")
                    .font(.caption.weight(.semibold))
                Text(verbatim: "· Tap to manage")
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
        .accessibilityLabel(Text(verbatim: "Sample Data Mode Active. Open Settings to manage."))
    }

    @ViewBuilder
    private var activeModeContent: some View {
        switch viewModel.displayMode {
        case .month:
            CalendarGridView(viewModel: viewModel)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)

            Divider()

            AgendaListView(viewModel: viewModel)

        case .week:
            WeekTimelineView(viewModel: viewModel)

        case .day:
            Divider()
            DayTimelineView(viewModel: viewModel)
        }
    }

    private var isJapaneseLocale: Bool {
        viewModel.settings.language.resolvedLanguage() == .japanese
    }

    private var navigationHeader: some View {
        let headerColor = viewModel.settings.theme.resolvedDateTextColor(isCurrentMonth: true)

        return HStack(spacing: 6) {
            if isJapaneseLocale {
                yearPickerButton(color: headerColor)
                monthPickerButton(color: headerColor)

                if viewModel.displayMode == .day {
                    Text(verbatim: "\(viewModel.dayHeaderDayLabel)日")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(headerColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .contentTransition(.numericText())

                    Text(verbatim: "(\(viewModel.shortWeekday(for: viewModel.selectedDate)))")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(headerColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .contentTransition(.numericText())
                }
            } else {
                if viewModel.displayMode == .day {
                    Text(verbatim: "\(viewModel.dayHeaderWeekdayLabel),")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(headerColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .contentTransition(.numericText())
                }

                monthPickerButton(color: headerColor)

                if viewModel.displayMode == .day {
                    Text(verbatim: "\(viewModel.dayHeaderDayLabel),")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(headerColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .contentTransition(.numericText())
                }

                yearPickerButton(color: headerColor)
            }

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
        let displayYearLabel: String
        if isJapaneseLocale {
            displayYearLabel = viewModel.headerYearLabel
                .components(separatedBy: " – ")
                .map { "\($0)年" }
                .joined(separator: " – ")
        } else {
            displayYearLabel = viewModel.headerYearLabel
        }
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
        .accessibilityLabel("Select year, currently \(viewModel.headerYearLabel)")
        .popover(isPresented: $isShowingYearPicker, arrowEdge: .top) {
            YearPickerPopoverView(
                years: viewModel.selectableYears(),
                selectedYear: viewModel.displayedYear,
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

#Preview {
    CalendarView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
