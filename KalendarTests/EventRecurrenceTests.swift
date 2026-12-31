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

    @Test func presetsRoundTripThroughEKRecurrenceRule() throws {
        let calendar = TestFixtures.calendar()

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
        let calendar = TestFixtures.calendar()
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
        let calendar = TestFixtures.calendar()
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
        let sundayFirst = TestFixtures.calendar(firstWeekday: 1)
        let mondayFirst = TestFixtures.calendar(firstWeekday: 2)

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
        let calendar = TestFixtures.calendar()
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

    @Test func customEndDateHandlesDSTSpringForwardFallBackAndLeapDay() throws {
        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))

        let boundaryDates: [(year: Int, month: Int, day: Int)] = [
            (2026, 3, 8),   // US DST spring-forward (23-hour day)
            (2026, 11, 1),  // US DST fall-back (25-hour day)
            (2028, 2, 29)   // Leap day
        ]

        for entry in boundaryDates {
            let selected = try #require(
                pacific.date(from: DateComponents(year: entry.year, month: entry.month, day: entry.day, hour: 10, minute: 0))
            )
            let rule = CustomRecurrenceRule(frequency: .daily, interval: 1, end: .onDate(selected))
            let ekRule = rule.makeEKRecurrenceRule(calendar: pacific)
            let endDate = try #require(ekRule.recurrenceEnd?.endDate)
            let components = pacific.dateComponents([.year, .month, .day, .hour, .minute, .second], from: endDate)

            #expect(components.year == entry.year)
            #expect(components.month == entry.month)
            #expect(components.day == entry.day)
            #expect(components.hour == 23)
            #expect(components.minute == 59)
            #expect(components.second == 59)
        }
    }

    @Test func additionalUnsupportedRuleVariantsMapToUnsupportedExisting() {
        let yearlyMonthRule = EKRecurrenceRule(
            recurrenceWith: .yearly,
            interval: 1,
            daysOfTheWeek: nil,
            daysOfTheMonth: nil,
            monthsOfTheYear: [3],
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: nil
        )
        #expect(EventRecurrence.from(rules: [yearlyMonthRule]) == .unsupportedExisting)

        let setPositionRule = EKRecurrenceRule(
            recurrenceWith: .monthly,
            interval: 1,
            daysOfTheWeek: nil,
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: [-1],
            end: nil
        )
        #expect(EventRecurrence.from(rules: [setPositionRule]) == .unsupportedExisting)

        let dailyWithWeekdaysRule = EKRecurrenceRule(
            recurrenceWith: .daily,
            interval: 1,
            daysOfTheWeek: [EKRecurrenceDayOfWeek(.monday)],
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: nil
        )
        #expect(EventRecurrence.from(rules: [dailyWithWeekdaysRule]) == .unsupportedExisting)
    }

    @Test func customRuleClampsNonPositiveIntervalAndCountAndIgnoresWeekdaysWhenNotWeekly() throws {
        let calendar = TestFixtures.calendar()
        let rule = CustomRecurrenceRule(
            frequency: .monthly,
            interval: 0,
            weekdays: [.monday, .friday],
            end: .afterCount(0)
        )

        #expect(rule.interval == 1)
        #expect(rule.summary(calendar: calendar) == "Every month, 1 time")

        let ekRule = rule.makeEKRecurrenceRule(calendar: calendar)
        #expect(ekRule.interval == 1)
        #expect(ekRule.daysOfTheWeek == nil)
        #expect(ekRule.recurrenceEnd?.occurrenceCount == 1)
    }

    @Test func weekdayOrderingClampsOutOfRangeFirstWeekday() {
        #expect(RecurrenceWeekday.orderedWeekdays(startingWith: 0).first == .sunday)
        #expect(RecurrenceWeekday.orderedWeekdays(startingWith: 8).first == .sunday)
        #expect(RecurrenceWeekday.orderedWeekdays(startingWith: 2).first == .monday)
        #expect(RecurrenceWeekday.orderedWeekdays(startingWith: 2).last == .sunday)
    }

    @Test func mockServicePreservesExistingRecurrenceWhenUpdatingWithUnsupportedExisting() throws {
        let calendar = TestFixtures.calendar()
        let start = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 6, day: 15, hour: 9, minute: 0))
        )
        let end = try #require(calendar.date(byAdding: .hour, value: 1, to: start))

        let originalRecurrence = EventRecurrence.custom(
            CustomRecurrenceRule(frequency: .weekly, interval: 2, weekdays: [.monday])
        )
        let existingEvent = CalendarEvent(
            id: "existing-1",
            eventIdentifier: "existing-series",
            title: "Board Sync",
            startDate: start,
            endDate: end,
            calendarIdentifier: SampleCalendarData.workCalendar.id,
            calendarTitle: SampleCalendarData.workCalendar.title,
            calendarColor: SampleCalendarData.workCalendar.color,
            reminder: .custom(value: 25, unit: .minutes),
            recurrence: originalRecurrence
        )

        let mock = MockCalendarService(events: [existingEvent], referenceDate: start, calendar: calendar)

        // Passing .unsupportedExisting leaves the original recurrence untouched.
        try mock.updateEvent(
            originalEvent: existingEvent,
            title: "Board Sync (Renamed)",
            startDate: start,
            endDate: end,
            isAllDay: false,
            location: "HQ",
            notes: nil,
            calendarIdentifier: SampleCalendarData.workCalendar.id,
            reminder: .custom(value: 25, unit: .minutes),
            recurrence: .unsupportedExisting,
            span: .thisEvent,
            calendar: calendar
        )

        let rangeStart = try #require(calendar.date(byAdding: .day, value: -1, to: start))
        let rangeEnd = try #require(calendar.date(byAdding: .day, value: 1, to: start))
        let preserved = try #require(mock.fetchEvents(from: rangeStart, to: rangeEnd).first)
        #expect(preserved.title == "Board Sync (Renamed)")
        #expect(preserved.recurrence == originalRecurrence)
        #expect(preserved.reminder == .custom(value: 25, unit: .minutes))

        // Explicitly choosing a new recurrence replaces it.
        try mock.updateEvent(
            originalEvent: preserved,
            title: "Board Sync (Monthly)",
            startDate: start,
            endDate: end,
            isAllDay: false,
            location: "HQ",
            notes: nil,
            calendarIdentifier: SampleCalendarData.workCalendar.id,
            reminder: .oneHourBefore,
            recurrence: .monthly,
            span: .futureEvents,
            calendar: calendar
        )

        let replaced = try #require(mock.fetchEvents(from: rangeStart, to: rangeEnd).first)
        #expect(replaced.recurrence == .monthly)
        #expect(replaced.reminder == .oneHourBefore)
    }

    @Test func localizedRecurrenceTitlesAndSummariesSupportEnglishAndJapanese() {
        let baseCalendar = TestFixtures.calendar(firstWeekday: 1)
        let english = Locale(identifier: "en")
        let japanese = Locale(identifier: "ja")
        let japaneseCalendar = AppLanguage.japanese.configuredCalendar(from: baseCalendar)

        #expect(RecurrenceWeekday.sunday.shortSymbol(calendar: japaneseCalendar) == "日")
        #expect(RecurrenceWeekday.monday.fullName(calendar: japaneseCalendar) == "月曜日")

        #expect(EventRecurrence.never.localizedDisplayTitle(calendar: baseCalendar, locale: english) == "Never")
        #expect(EventRecurrence.daily.localizedDisplayTitle(calendar: baseCalendar, locale: japanese) == "毎日")
        #expect(EventRecurrence.weekly.localizedDisplayTitle(calendar: baseCalendar, locale: japanese) == "毎週")
        #expect(EventRecurrence.monthly.localizedDisplayTitle(calendar: baseCalendar, locale: japanese) == "毎月")
        #expect(EventRecurrence.yearly.localizedDisplayTitle(calendar: baseCalendar, locale: japanese) == "毎年")
        #expect(EventRecurrence.unsupportedExisting.localizedDisplayTitle(calendar: baseCalendar, locale: japanese) == "カスタム（既存）")

        let rule = CustomRecurrenceRule(
            frequency: .weekly,
            interval: 2,
            weekdays: [.monday, .wednesday, .friday],
            end: .afterCount(5)
        )
        #expect(
            rule.localizedSummary(calendar: baseCalendar, locale: english)
                == "Every 2 weeks on Mon, Wed, Fri, 5 times"
        )
        #expect(
            rule.localizedSummary(calendar: japaneseCalendar, locale: japanese)
                == "2週間ごと（月・水・金）（5回）"
        )
    }
}
