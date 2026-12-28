//
//  EventRowView.swift
//  Kalendar
//

import SwiftUI

struct EventRowView: View {
    let event: CalendarEvent
    let eventColor: Color
    let timeFormat: TimeFormatOption
    let calendar: Calendar
    var notesLineLimit: Int = 2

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
                        .lineLimit(1)
                }

                if let notes = event.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(notesLineLimit)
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
    let viewModel = CalendarViewModel(previewEvents: CalendarEvent.mockEvents())
    List(viewModel.selectedDayEvents) { event in
        EventRowView(
            event: event,
            eventColor: viewModel.settings.theme.resolvedEventColor(for: event),
            timeFormat: viewModel.settings.timeFormat,
            calendar: viewModel.calendar
        )
    }
    .listStyle(.plain)
}
