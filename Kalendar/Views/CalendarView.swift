//
//  CalendarView.swift
//  Kalendar
//

import EventKit
import SwiftUI

struct CalendarView: View {
    @State private var viewModel: CalendarViewModel

    init(viewModel: CalendarViewModel = CalendarViewModel()) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Calendar View", selection: $viewModel.displayMode) {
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
            .background {
                CalendarBackgroundView(theme: viewModel.settings.theme)
                    .ignoresSafeArea()
            }
            .navigationTitle("Kalendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        viewModel.isShowingSearch = true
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
                        viewModel.isShowingAddEvent = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .disabled(!viewModel.hasCalendarAccess)
                    .accessibilityLabel("Add Event")

                    Button {
                        viewModel.isShowingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }

                ToolbarItem(placement: .bottomBar) {
                    Button {
                        viewModel.isShowingCalendarFilter = true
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
            .sheet(isPresented: $viewModel.isShowingAddEvent) {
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
                .preferredColorScheme(viewModel.settings.appearance.colorScheme)
            }
            .sheet(item: $viewModel.editingEvent) { event in
                AddEventView(
                    initialDate: event.startDate,
                    editingEvent: event,
                    writableCalendars: viewModel.calendarService.writableCalendars,
                    defaultCalendarIdentifier: viewModel.calendarService.defaultCalendar?.id,
                    defaultReminder: viewModel.settings.defaultReminder,
                    defaultDurationMinutes: viewModel.settings.defaultEventDuration.minutes,
                    calendar: viewModel.calendar,
                    timeFormat: viewModel.settings.timeFormat
                ) { draft, span in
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
                .preferredColorScheme(viewModel.settings.appearance.colorScheme)
            }
            .sheet(
                isPresented: $viewModel.isShowingSearch,
                onDismiss: {
                    viewModel.presentPendingSearchEventIfNeeded()
                }
            ) {
                EventSearchView(viewModel: viewModel)
                    .preferredColorScheme(viewModel.settings.appearance.colorScheme)
            }
            .sheet(isPresented: $viewModel.isShowingCalendarFilter) {
                CalendarFilterView(calendarService: viewModel.calendarService)
                    .preferredColorScheme(viewModel.settings.appearance.colorScheme)
            }
            .sheet(isPresented: $viewModel.isShowingSettings) {
                SettingsView(
                    settings: viewModel.settings,
                    onResetSampleData: {
                        viewModel.resetSampleData()
                    }
                )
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

    private var sampleDataBanner: some View {
        Button {
            viewModel.isShowingSettings = true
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
            .background(
                viewModel.settings.theme.hasCustomBackground
                    ? AnyShapeStyle(.ultraThinMaterial)
                    : AnyShapeStyle(Color.orange.opacity(0.12)),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.orange.opacity(viewModel.settings.theme.hasCustomBackground ? 0.35 : 0), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sample Data Mode Active. Open Settings to manage.")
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

    private var navigationHeader: some View {
        let theme = viewModel.settings.theme
        let buttonBackground: AnyShapeStyle = theme.hasCustomBackground
            ? AnyShapeStyle(.ultraThinMaterial)
            : AnyShapeStyle(Color(.secondarySystemBackground))

        return HStack {
            Text(viewModel.headerTitle)
                .font(.title3.weight(.bold))
                .foregroundStyle(theme.resolvedDateTextColor(isCurrentMonth: true))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .contentTransition(.numericText())

            Spacer()

            HStack(spacing: 4) {
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.goToPrevious()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(buttonBackground, in: Circle())
                }
                .accessibilityLabel("Previous \(viewModel.displayMode.rawValue)")

                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.goToNext()
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(buttonBackground, in: Circle())
                }
                .accessibilityLabel("Next \(viewModel.displayMode.rawValue)")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
        }
    }

    private var calendarAccessUnavailableView: some View {
        ContentUnavailableView {
            Label("Calendar Access Needed", systemImage: "calendar.badge.exclamationmark")
        } description: {
            Text("Allow Kalendar to access your Apple Calendar events to view and manage your schedule.")
        } actions: {
            if viewModel.authorizationStatus == .notDetermined {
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

#Preview {
    CalendarView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
