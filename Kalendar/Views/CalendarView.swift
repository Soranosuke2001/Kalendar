//
//  CalendarView.swift
//  Kalendar
//

import SwiftUI
import UIKit

struct CalendarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: CalendarViewModel
    @State private var isShowingYearPicker = false

    @MainActor
    init(viewModel: CalendarViewModel? = nil) {
        _viewModel = State(initialValue: viewModel ?? CalendarViewModel())
    }

    private var modeSwitchAnimation: Animation {
        .easeInOut(duration: reduceMotion ? 0.14 : 0.2)
    }

    private var displayModeSelection: Binding<CalendarDisplayMode> {
        Binding(
            get: { viewModel.displayMode },
            set: { newMode in
                withAnimation(modeSwitchAnimation) {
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
        ZStack {
            switch viewModel.displayMode {
            case .year:
                YearCalendarView(viewModel: viewModel) { monthStart in
                    guard viewModel.displayMode == .year else { return }
                    withAnimation(modeSwitchAnimation) {
                        viewModel.openMonthFromYear(monthStart)
                    }
                }
                .allowsHitTesting(viewModel.displayMode == .year)
                .transition(.opacity)

            case .month:
                VStack(spacing: 0) {
                    navigationHeader(showsSelectedDay: false)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)

                    CalendarGridView(viewModel: viewModel)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)

                    Divider()

                    AgendaListView(viewModel: viewModel)
                }
                .transition(.opacity)

            case .week:
                VStack(spacing: 0) {
                    navigationHeader(showsSelectedDay: true)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)

                    WeekTimelineView(viewModel: viewModel)
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var isJapaneseLocale: Bool {
        viewModel.settings.language.resolvedLanguage() == .japanese
    }

    private func navigationHeader(showsSelectedDay: Bool) -> some View {
        let headerColor = viewModel.settings.theme.resolvedDateTextColor(isCurrentMonth: true)
        let showDay = showsSelectedDay && !viewModel.headerDayLabel.isEmpty

        return HStack(spacing: 6) {
            if isJapaneseLocale {
                yearPickerButton(color: headerColor)
                monthPickerButton(color: headerColor)
                if showDay {
                    headerDayText(color: headerColor)
                }
            } else {
                monthPickerButton(color: headerColor)
                if showDay {
                    headerDayText(color: headerColor)
                }
                yearPickerButton(color: headerColor)
            }

            Spacer()
        }
    }

    private func headerDayText(color: Color) -> some View {
        let displayDayLabel = isJapaneseLocale
            ? "\(viewModel.headerDayLabel)日"
            : "\(viewModel.headerDayLabel),"
        return Text(verbatim: displayDayLabel)
            .font(.title3.weight(.bold))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .contentTransition(.numericText())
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
        let displayYearLabel = isJapaneseLocale
            ? "\(viewModel.headerYearLabel)年"
            : viewModel.headerYearLabel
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

#Preview {
    CalendarView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
