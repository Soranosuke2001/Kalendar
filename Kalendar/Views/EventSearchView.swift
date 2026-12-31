//
//  EventSearchView.swift
//  Kalendar
//

import SwiftUI

struct EventSearchView: View {
    private struct SearchTaskID: Equatable {
        let query: String
        let window: EventSearchWindow
        let storeChangeToken: UUID
        let disabledCalendars: Set<String>
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let viewModel: CalendarViewModel

    @State private var query = ""
    @State private var searchWindow: EventSearchWindow = .oneYear
    @State private var sections: [SearchResultSection] = []
    @State private var isSearching = false

    private var searchTaskID: SearchTaskID {
        SearchTaskID(
            query: query,
            window: searchWindow,
            storeChangeToken: viewModel.calendarService.storeChangeToken,
            disabledCalendars: viewModel.calendarService.disabledCalendarIdentifiers
        )
    }

    var body: some View {
        NavigationStack {
            Group {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView(
                        "Search Events",
                        systemImage: "magnifyingglass",
                        description: Text("Search by title, location, or notes across \(searchWindow.localizedTitle(locale: locale)).")
                    )
                } else if isSearching && sections.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if sections.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    List {
                        ForEach(sections) { section in
                            Section(header: Text(sectionHeader(for: section.date))) {
                                ForEach(section.events) { event in
                                    Button {
                                        viewModel.navigateToSearchResult(event)
                                    } label: {
                                        EventRowView(
                                            event: event,
                                            eventColor: viewModel.settings.theme.resolvedEventColor(for: event),
                                            timeFormat: viewModel.settings.timeFormat,
                                            calendar: viewModel.calendar,
                                            notesLineLimit: 1
                                        )
                                        .padding(.vertical, 2)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Title, location, or notes"
            )
            .task(id: searchTaskID) {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    sections = []
                    isSearching = false
                    return
                }
                isSearching = true
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
                sections = viewModel.groupedSearchResults(query: trimmed, window: searchWindow)
                isSearching = false
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Search Range", selection: $searchWindow) {
                            ForEach(EventSearchWindow.allCases) { window in
                                Text(window.localizedTitle).tag(window)
                            }
                        }
                    } label: {
                        Label(searchWindow.localizedTitle, systemImage: "calendar.badge.clock")
                            .font(.subheadline)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                }
            }
        }
    }

    private func sectionHeader(for date: Date) -> String {
        let style = CalendarDateHelper.formatStyle(for: viewModel.calendar)
            .weekday(.abbreviated)
            .month(.abbreviated)
            .day()
            .year()
        let formatted = date.formatted(style)
        if viewModel.isToday(date) {
            return String(localizedResource: "Today · \(formatted)", locale: locale)
        }
        return formatted
    }
}

#Preview {
    EventSearchView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
