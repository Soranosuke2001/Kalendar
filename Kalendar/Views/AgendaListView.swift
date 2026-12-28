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
                            viewModel.editingEvent = event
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
            Text("\(count) \(count == 1 ? "event" : "events")")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground).opacity(0.5))
    }
}

private struct EventRowView: View {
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

            VStack(alignment: .leading, spacing: 4) {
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
                }

                if let notes = event.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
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
    }
}

#Preview {
    AgendaListView(viewModel: CalendarViewModel(previewEvents: CalendarEvent.mockEvents()))
}
