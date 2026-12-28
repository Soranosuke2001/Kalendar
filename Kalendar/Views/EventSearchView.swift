//
//  EventSearchView.swift
//  Kalendar
//

import SwiftUI

struct EventSearchView: View {
    @Environment(\.dismiss) private var dismiss

    let viewModel: CalendarViewModel

    @State private var query = ""
    @State private var searchWindow: EventSearchWindow = .oneYear

    private var sections: [SearchResultSection] {
        _ = viewModel.calendarService.storeChangeToken
        _ = viewModel.calendarService.disabledCalendarIdentifiers
        return viewModel.groupedSearchResults(query: query, window: searchWindow)
    }

    var body: some View {
        NavigationStack {
            Group {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView(
                        "Search Events",
                        systemImage: "magnifyingglass",
                        description: Text("Search by title, location, or notes across \(searchWindow.rawValue).")
                    )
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
                                        SearchResultRow(
                                            event: event,
                                            eventColor: viewModel.settings.theme.resolvedEventColor(for: event),
                                            timeFormat: viewModel.settings.timeFormat,
                                            calendar: viewModel.calendar
                                        )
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
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Search Range", selection: $searchWindow) {
                            ForEach(EventSearchWindow.allCases) { window in
                                Text(window.rawValue).tag(window)
                            }
                        }
                    } label: {
                        Label(searchWindow.rawValue, systemImage: "calendar.badge.clock")
                            .font(.subheadline)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func sectionHeader(for date: Date) -> String {
        let formatted = date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
        if viewModel.isToday(date) {
            return "Today · \(formatted)"
        }
        return formatted
    }
}

private struct SearchResultRow: View {
    let event: CalendarEvent
    let eventColor: Color
    let timeFormat: TimeFormatOption
    let calendar: Calendar

    var body: some View {
        HStack(spacing: 12) {
            Capsule()
                .fill(eventColor)
                .frame(width: 4)
                .padding(.vertical, 2)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(event.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)

                    if event.hasAlarm {
                        Image(systemName: "bell.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Has reminder")
                    }
                }

                if let location = event.location, !location.isEmpty {
                    Label(location, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let notes = event.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                if event.isAllDay {
                    Text("All Day")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text(timeFormat.formatTime(event.startDate, calendar: calendar))
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.primary)

                    Text(timeFormat.formatTime(event.endDate, calendar: calendar))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    EventSearchView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
