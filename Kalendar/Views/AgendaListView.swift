//
//  AgendaListView.swift
//  Kalendar
//

import EventKit
import SwiftUI

struct AgendaListView: View {
    let viewModel: CalendarViewModel

    @State private var recurringEventPendingDelete: CalendarEvent?

    private var theme: CalendarTheme {
        viewModel.settings.theme
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            agendaHeader

            if viewModel.selectedDayEvents.isEmpty {
                ContentUnavailableView(
                    "No Events",
                    systemImage: "calendar",
                    description: Text("Tap + to schedule something for this day.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(viewModel.selectedDayEvents) { event in
                        Button {
                            viewModel.activeSheet = .editEvent(event)
                        } label: {
                            EventRowView(
                                event: event,
                                eventColor: theme.resolvedEventColor(for: event),
                                timeFormat: viewModel.settings.timeFormat,
                                calendar: viewModel.calendar
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .deleteDisabled(!viewModel.canModifyEvent(event))
                        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                        .listRowSeparatorTint(Color(.separator).opacity(0.5))
                    }
                    .onDelete { offsets in
                        handleDelete(at: offsets)
                    }
                }
                .listStyle(.plain)
            }
        }
        .confirmationDialog(
            "Delete Recurring Event",
            isPresented: Binding(
                get: { recurringEventPendingDelete != nil },
                set: { if !$0 { recurringEventPendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let event = recurringEventPendingDelete {
                Button("Delete This Event Only", role: .destructive) {
                    withAnimation {
                        viewModel.deleteEvent(event, span: .thisEvent)
                    }
                    recurringEventPendingDelete = nil
                }

                Button("Delete Future Events", role: .destructive) {
                    withAnimation {
                        viewModel.deleteEvent(event, span: .futureEvents)
                    }
                    recurringEventPendingDelete = nil
                }
            }

            Button("Cancel", role: .cancel) {
                recurringEventPendingDelete = nil
            }
        } message: {
            Text("Do you want to delete only this occurrence, or this and all future occurrences?")
        }
    }

    private func handleDelete(at offsets: IndexSet) {
        let dayEvents = viewModel.selectedDayEvents
        var nonRecurringOffsets = IndexSet()

        for index in offsets {
            guard dayEvents.indices.contains(index) else { continue }
            let event = dayEvents[index]
            if event.isRecurring {
                recurringEventPendingDelete = event
            } else {
                nonRecurringOffsets.insert(index)
            }
        }

        if !nonRecurringOffsets.isEmpty {
            withAnimation {
                viewModel.deleteSelectedDayEvents(at: nonRecurringOffsets)
            }
        }
    }

    private var agendaHeader: some View {
        HStack {
            Text(viewModel.selectedDateTitle)
                .font(.headline)

            if viewModel.isSelectedDateToday {
                Text("Today")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(theme.resolvedTodayHighlightColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(theme.resolvedTodayHighlightColor.opacity(0.14), in: Capsule())
            }

            Spacer()

            let count = viewModel.selectedDayEvents.count
            Group {
                if count == 1 {
                    Text("\(count) event")
                } else {
                    Text("\(count) events")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground).opacity(0.5))
    }
}

#Preview {
    AgendaListView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
