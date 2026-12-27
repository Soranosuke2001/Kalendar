//
//  CalendarView.swift
//  Kalendar
//

import SwiftUI

struct CalendarView: View {
    @State private var viewModel = CalendarViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                monthNavigationHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                CalendarGridView(viewModel: viewModel)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)

                Divider()

                AgendaListView(viewModel: viewModel)
            }
            .background(Color(.systemBackground))
            .navigationTitle("Kalendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Today") {
                        withAnimation(.snappy(duration: 0.25)) {
                            viewModel.goToToday()
                        }
                    }
                    .disabled(viewModel.isSelectedDateToday && Calendar.current.isDate(viewModel.displayedMonth, equalTo: .now, toGranularity: .month))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.isShowingAddEvent = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Add Event")
                }
            }
            .sheet(isPresented: $viewModel.isShowingAddEvent) {
                AddEventView(initialDate: viewModel.selectedDate) { newEvent in
                    withAnimation(.snappy) {
                        viewModel.addEvent(newEvent)
                    }
                }
            }
        }
    }

    private var monthNavigationHeader: some View {
        HStack {
            Text(viewModel.monthYearTitle)
                .font(.title2.weight(.bold))
                .contentTransition(.numericText())

            Spacer()

            HStack(spacing: 4) {
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.goToPreviousMonth()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(Color(.secondarySystemBackground), in: Circle())
                }
                .accessibilityLabel("Previous Month")

                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        viewModel.goToNextMonth()
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.body.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(Color(.secondarySystemBackground), in: Circle())
                }
                .accessibilityLabel("Next Month")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
        }
    }
}

#Preview {
    CalendarView()
}
