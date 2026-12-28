//
//  EventRecurrenceTests.swift
//  KalendarTests
//

import EventKit
import Foundation
import Testing
@testable import Kalendar

@MainActor
struct EventRecurrenceTests {
    private static func utcCalendar(firstWeekday: Int = 1) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    @Test func presetsRoundTripThroughEKRecurrenceRule() throws {
        let calendar = Self.utcCalendar()

        #expect(EventRecurrence.never.makeEKRecurrenceRule(calendar: calendar) == nil)
        #expect(EventRecurrence.never.isRecurring == false)

        let presets: [EventRecurrence] = [.daily, .weekly, .monthly, .yearly]
        for preset in presets {
            let rule = try #require(preset.makeEKRecurrenceRule(calendar: calendar))
            #expect(rule.interval == 1)
            #expect(rule.recurrenceEnd == nil)
            #expect(EventRecurrence.from(rules: [rule]) == preset)
            #expect(preset.isRecurring == true)
        }
    }

    @Test func customWeeklyRuleWithWeekdaysAndCountRoundTrips() throws {
        let calendar = Self.utcCalendar()
        let custom = CustomRecurrenceRule(
            frequency: .weekly,
            interval: 2,
            weekdays: [.monday, .wednesday, .friday],
            end: .afterCount(8)
        )
        let recurrence = EventRecurrence.custom(custom)

        let ekRule = try #require(recurrence.makeEKRecurrenceRule(calendar: calendar))
        #expect(ekRule.frequency == .weekly)
        #expect(ekRule.interval == 2)
        #expect(ekRule.daysOfTheWeek?.map(\.dayOfTheWeek) == [.monday, .wednesday, .friday])
        #expect(ekRule.recurrenceEnd?.occurrenceCount == 8)

        let decoded = EventRecurrence.from(rules: [ekRule])
        #expect(decoded == recurrence)
    }

    @Test func customEndDateClampsToEndOfDay() throws {
        let calendar = Self.utcCalendar()
        let selectedDate = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9, minute: 0))
        )
        let custom = CustomRecurrenceRule(
            frequency: .daily,
            interval: 3,
            end: .onDate(selectedDate)
        )

        let ekRule = custom.makeEKRecurrenceRule(calendar: calendar)
        let endDate = try #require(ekRule.recurrenceEnd?.endDate)
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: endDate)

        #expect(components.year == 2026)
        #expect(components.month == 6)
        #expect(components.day == 15)
        #expect(components.hour == 23)
        #expect(components.minute == 59)
        #expect(components.second == 59)
    }

    @Test func unsupportedAppleCalendarRulesArePreserved() {
        let nthWeekdayRule = EKRecurrenceRule(
            recurrenceWith: .monthly,
            interval: 1,
            daysOfTheWeek: [EKRecurrenceDayOfWeek(.tuesday, weekNumber: 2)],
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: nil
        )
        #expect(EventRecurrence.from(rules: [nthWeekdayRule]) == .unsupportedExisting)

        let dayOfMonthRule = EKRecurrenceRule(
            recurrenceWith: .monthly,
            interval: 1,
            daysOfTheWeek: nil,
            daysOfTheMonth: [15],
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: nil
        )
        #expect(EventRecurrence.from(rules: [dayOfMonthRule]) == .unsupportedExisting)

        let multipleRules = [
            EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil),
            EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
        ]
        #expect(EventRecurrence.from(rules: multipleRules) == .unsupportedExisting)

        #expect(EventRecurrence.from(rules: nil, hasRecurrenceRules: true) == .unsupportedExisting)
        #expect(EventRecurrence.unsupportedExisting.isRecurring == true)
        #expect(EventRecurrence.unsupportedExisting.makeEKRecurrenceRule() == nil)
        #expect(EventRecurrence.unsupportedExisting.displayTitle() == "Custom (Existing)")
    }

    @Test func customSummaryRespectsCalendarFirstWeekday() {
        let sundayFirst = Self.utcCalendar(firstWeekday: 1)
        let mondayFirst = Self.utcCalendar(firstWeekday: 2)

        let rule = CustomRecurrenceRule(
            frequency: .weekly,
            interval: 2,
            weekdays: [.sunday, .monday, .friday],
            end: .afterCount(5)
        )

        #expect(rule.summary(calendar: sundayFirst) == "Every 2 weeks on Sun, Mon, Fri, 5 times")
        #expect(rule.summary(calendar: mondayFirst) == "Every 2 weeks on Mon, Fri, Sun, 5 times")
    }

    @Test func viewModelCreateAndUpdatePreserveCustomReminderAndRecurrence() throws {
        let calendar = Self.utcCalendar()
        let referenceDate = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 5, day: 10, hour: 10, minute: 0))
        )
        let endDate = try #require(calendar.date(byAdding: .hour, value: 1, to: referenceDate))

        let viewModel = CalendarViewModel(
            referenceDate: referenceDate,
            calendar: calendar,
            previewEvents: []
        )

        let initialRecurrence = EventRecurrence.custom(
            CustomRecurrenceRule(
                frequency: .weekly,
                interval: 2,
                weekdays: [.monday, .wednesday],
                end: .afterCount(4)
            )
        )

        viewModel.createEvent(
            title: "Standup",
            startDate: referenceDate,
            endDate: endDate,
            isAllDay: false,
            location: nil,
            notes: nil,
            calendarIdentifier: nil,
            reminder: .custom(value: 20, unit: .minutes),
            recurrence: initialRecurrence
        )

        let created = try #require(viewModel.events.first)
        #expect(created.reminder == .custom(value: 20, unit: .minutes))
        #expect(created.hasAlarm == true)
        #expect(created.recurrence == initialRecurrence)
        #expect(created.isRecurring == true)

        viewModel.updateEvent(
            originalEvent: created,
            title: "Standup Updated",
            startDate: referenceDate,
            endDate: endDate,
            isAllDay: false,
            location: "Room 1",
            notes: nil,
            calendarIdentifier: nil,
            reminder: .none,
            recurrence: .never,
            span: .futureEvents
        )

        let updated = try #require(viewModel.events.first)
        #expect(updated.title == "Standup Updated")
        #expect(updated.reminder == .none)
        #expect(updated.hasAlarm == false)
        #expect(updated.recurrence == .never)
        #expect(updated.isRecurring == false)
    }
}
