//
//  CalendarFilterView.swift
//  Kalendar
//

import SwiftUI

struct CalendarFilterView: View {
    @Environment(\.dismiss) private var dismiss

    let calendarService: any CalendarServicing
    var theme: CalendarTheme = .default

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
                                ForEach(group.calendars) { item in
                                    let itemColor = theme.resolvedCalendarColor(for: item)
                                    Toggle(
                                        isOn: Binding(
                                            get: {
                                                calendarService.isCalendarEnabled(item.id)
                                            },
                                            set: { isEnabled in
                                                calendarService.setCalendar(
                                                    item.id,
                                                    enabled: isEnabled
                                                )
                                            }
                                        )
                                    ) {
                                        HStack(spacing: 10) {
                                            Circle()
                                                .fill(itemColor)
                                                .frame(width: 12, height: 12)

                                            Text(item.title)
                                                .foregroundStyle(.primary)

                                            if !item.allowsContentModifications {
                                                Text("Read-only")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }
                                    .tint(itemColor)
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
    CalendarFilterView(calendarService: MockCalendarService())
}
