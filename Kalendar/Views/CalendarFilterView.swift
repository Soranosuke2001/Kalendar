//
//  CalendarFilterView.swift
//  Kalendar
//

import EventKit
import SwiftUI

struct CalendarFilterView: View {
    @Environment(\.dismiss) private var dismiss

    let calendarService: CalendarService

    private var groups: [CalendarSourceGroup] {
        _ = calendarService.storeChangeToken
        return calendarService.calendarGroups
    }

    private var areAllEnabled: Bool {
        calendarService.disabledCalendarIdentifiers.isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if groups.isEmpty {
                    ContentUnavailableView(
                        "No Calendars",
                        systemImage: "calendar",
                        description: Text("No calendars were found in your Apple Calendar accounts.")
                    )
                } else {
                    List {
                        ForEach(groups) { group in
                            Section(group.title) {
                                ForEach(group.calendars, id: \.calendarIdentifier) { ekCalendar in
                                    Toggle(
                                        isOn: Binding(
                                            get: {
                                                calendarService.isCalendarEnabled(ekCalendar.calendarIdentifier)
                                            },
                                            set: { isEnabled in
                                                calendarService.setCalendar(
                                                    ekCalendar.calendarIdentifier,
                                                    enabled: isEnabled
                                                )
                                            }
                                        )
                                    ) {
                                        HStack(spacing: 10) {
                                            Circle()
                                                .fill(Color(cgColor: ekCalendar.cgColor))
                                                .frame(width: 12, height: 12)

                                            Text(ekCalendar.title)
                                                .foregroundStyle(.primary)
                                        }
                                    }
                                    .tint(Color(cgColor: ekCalendar.cgColor))
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Calendars")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !groups.isEmpty {
                        Button(areAllEnabled ? "Hide All" : "Show All") {
                            calendarService.setAllCalendars(enabled: !areAllEnabled)
                        }
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

#Preview {
    CalendarFilterView(calendarService: CalendarService())
}
