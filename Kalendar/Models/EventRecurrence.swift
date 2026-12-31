//
//  EventRecurrence.swift
//  Kalendar
//

import EventKit
import Foundation
import SwiftUI

enum RecurrenceFrequency: String, CaseIterable, Identifiable, Hashable {
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case yearly = "Yearly"

    var id: String { rawValue }

    var localizedTitle: LocalizedStringKey {
        LocalizedStringKey(rawValue)
    }

    func localizedIntervalText(interval: Int, locale: Locale) -> String {
        let clamped = max(1, interval)
        switch self {
        case .daily:
            return clamped == 1
                ? String(localizedResource: "Every day", locale: locale)
                : String(localizedResource: "Every \(clamped) days", locale: locale)
        case .weekly:
            return clamped == 1
                ? String(localizedResource: "Every week", locale: locale)
                : String(localizedResource: "Every \(clamped) weeks", locale: locale)
        case .monthly:
            return clamped == 1
                ? String(localizedResource: "Every month", locale: locale)
                : String(localizedResource: "Every \(clamped) months", locale: locale)
        case .yearly:
            return clamped == 1
                ? String(localizedResource: "Every year", locale: locale)
                : String(localizedResource: "Every \(clamped) years", locale: locale)
        }
    }

    var ekFrequency: EKRecurrenceFrequency {
        switch self {
        case .daily:
            return .daily
        case .weekly:
            return .weekly
        case .monthly:
            return .monthly
        case .yearly:
            return .yearly
        }
    }

    init(ekFrequency: EKRecurrenceFrequency) {
        switch ekFrequency {
        case .daily:
            self = .daily
        case .weekly:
            self = .weekly
        case .monthly:
            self = .monthly
        case .yearly:
            self = .yearly
        @unknown default:
            self = .daily
        }
    }

    var singularUnit: String {
        switch self {
        case .daily:
            return "day"
        case .weekly:
            return "week"
        case .monthly:
            return "month"
        case .yearly:
            return "year"
        }
    }

    var pluralUnit: String {
        switch self {
        case .daily:
            return "days"
        case .weekly:
            return "weeks"
        case .monthly:
            return "months"
        case .yearly:
            return "years"
        }
    }
}

enum RecurrenceWeekday: Int, CaseIterable, Identifiable, Hashable, Comparable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    var id: Int { rawValue }

    static func < (lhs: RecurrenceWeekday, rhs: RecurrenceWeekday) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var ekWeekday: EKWeekday {
        switch self {
        case .sunday:
            return .sunday
        case .monday:
            return .monday
        case .tuesday:
            return .tuesday
        case .wednesday:
            return .wednesday
        case .thursday:
            return .thursday
        case .friday:
            return .friday
        case .saturday:
            return .saturday
        }
    }

    init?(ekWeekday: EKWeekday) {
        switch ekWeekday {
        case .sunday:
            self = .sunday
        case .monday:
            self = .monday
        case .tuesday:
            self = .tuesday
        case .wednesday:
            self = .wednesday
        case .thursday:
            self = .thursday
        case .friday:
            self = .friday
        case .saturday:
            self = .saturday
        @unknown default:
            return nil
        }
    }

    static func from(date: Date, calendar: Calendar = .current) -> RecurrenceWeekday {
        let component = calendar.component(.weekday, from: date)
        return RecurrenceWeekday(rawValue: component) ?? .sunday
    }

    static func orderedWeekdays(startingWith firstWeekday: Int) -> [RecurrenceWeekday] {
        let all = RecurrenceWeekday.allCases
        let clampedStart = (1...7).contains(firstWeekday) ? firstWeekday : 1
        let startIndex = clampedStart - 1
        return Array(all[startIndex...]) + Array(all[..<startIndex])
    }

    var shortSymbol: String {
        switch self {
        case .sunday:
            return "Sun"
        case .monday:
            return "Mon"
        case .tuesday:
            return "Tue"
        case .wednesday:
            return "Wed"
        case .thursday:
            return "Thu"
        case .friday:
            return "Fri"
        case .saturday:
            return "Sat"
        }
    }

    var fullName: String {
        switch self {
        case .sunday:
            return "Sunday"
        case .monday:
            return "Monday"
        case .tuesday:
            return "Tuesday"
        case .wednesday:
            return "Wednesday"
        case .thursday:
            return "Thursday"
        case .friday:
            return "Friday"
        case .saturday:
            return "Saturday"
        }
    }

    func shortSymbol(calendar: Calendar) -> String {
        let symbols = calendar.shortWeekdaySymbols
        let index = rawValue - 1
        guard symbols.indices.contains(index) else { return shortSymbol }
        return symbols[index]
    }

    func fullName(calendar: Calendar) -> String {
        let symbols = calendar.weekdaySymbols
        let index = rawValue - 1
        guard symbols.indices.contains(index) else { return fullName }
        return symbols[index]
    }
}

enum RecurrenceEnd: Hashable {
    case never
    case onDate(Date)
    case afterCount(Int)

    func makeEKRecurrenceEnd(calendar: Calendar = .current) -> EKRecurrenceEnd? {
        switch self {
        case .never:
            return nil
        case .onDate(let date):
            let endOfDay = calendar.date(
                bySettingHour: 23,
                minute: 59,
                second: 59,
                of: date
            ) ?? date
            return EKRecurrenceEnd(end: endOfDay)
        case .afterCount(let count):
            return EKRecurrenceEnd(occurrenceCount: max(1, count))
        }
    }

    static func from(ekRecurrenceEnd: EKRecurrenceEnd?) -> RecurrenceEnd {
        guard let ekRecurrenceEnd else {
            return .never
        }
        if let endDate = ekRecurrenceEnd.endDate {
            return .onDate(endDate)
        }
        if ekRecurrenceEnd.occurrenceCount > 0 {
            return .afterCount(ekRecurrenceEnd.occurrenceCount)
        }
        return .never
    }
}

struct CustomRecurrenceRule: Hashable {
    var frequency: RecurrenceFrequency
    var interval: Int
    var weekdays: Set<RecurrenceWeekday>
    var end: RecurrenceEnd

    init(
        frequency: RecurrenceFrequency = .weekly,
        interval: Int = 1,
        weekdays: Set<RecurrenceWeekday> = [],
        end: RecurrenceEnd = .never
    ) {
        self.frequency = frequency
        self.interval = max(1, interval)
        self.weekdays = weekdays
        self.end = end
    }

    func makeEKRecurrenceRule(calendar: Calendar = .current) -> EKRecurrenceRule {
        let clampedInterval = max(1, interval)
        let daysOfWeek: [EKRecurrenceDayOfWeek]?
        if frequency == .weekly && !weekdays.isEmpty {
            daysOfWeek = weekdays.sorted().map { EKRecurrenceDayOfWeek($0.ekWeekday) }
        } else {
            daysOfWeek = nil
        }

        return EKRecurrenceRule(
            recurrenceWith: frequency.ekFrequency,
            interval: clampedInterval,
            daysOfTheWeek: daysOfWeek,
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: end.makeEKRecurrenceEnd(calendar: calendar)
        )
    }

    func summary(calendar: Calendar = .current) -> String {
        let clampedInterval = max(1, interval)
        var result: String
        if clampedInterval == 1 {
            result = "Every \(frequency.singularUnit)"
        } else {
            result = "Every \(clampedInterval) \(frequency.pluralUnit)"
        }

        if frequency == .weekly && !weekdays.isEmpty {
            let ordered = RecurrenceWeekday
                .orderedWeekdays(startingWith: calendar.firstWeekday)
                .filter { weekdays.contains($0) }
            let dayList = ordered.map { $0.shortSymbol(calendar: calendar) }.joined(separator: ", ")
            result += " on \(dayList)"
        }

        switch end {
        case .never:
            break
        case .onDate(let date):
            let formattedDate = date.formatted(
                Date.FormatStyle(
                    date: .abbreviated,
                    time: .omitted,
                    locale: calendar.locale ?? .autoupdatingCurrent,
                    calendar: calendar,
                    timeZone: calendar.timeZone
                )
            )
            result += ", until \(formattedDate)"
        case .afterCount(let count):
            let clampedCount = max(1, count)
            let unit = clampedCount == 1 ? "time" : "times"
            result += ", \(clampedCount) \(unit)"
        }

        return result
    }

    func localizedSummary(calendar: Calendar = .current, locale: Locale) -> String {
        var localizedCalendar = calendar
        localizedCalendar.locale = locale

        let clampedInterval = max(1, interval)
        var result = frequency.localizedIntervalText(interval: clampedInterval, locale: locale)

        if frequency == .weekly && !weekdays.isEmpty {
            let ordered = RecurrenceWeekday
                .orderedWeekdays(startingWith: localizedCalendar.firstWeekday)
                .filter { weekdays.contains($0) }
            let separator = String(
                localizedResource: LocalizedStringResource("recurrence.weekdaySeparator", defaultValue: ", "),
                locale: locale
            )
            let dayList = ordered.map { $0.shortSymbol(calendar: localizedCalendar) }.joined(separator: separator)
            result = String(localizedResource: "\(result) on \(dayList)", locale: locale)
        }

        switch end {
        case .never:
            break
        case .onDate(let date):
            let formattedDate = date.formatted(
                Date.FormatStyle(
                    date: .abbreviated,
                    time: .omitted,
                    locale: locale,
                    calendar: localizedCalendar,
                    timeZone: localizedCalendar.timeZone
                )
            )
            result = String(localizedResource: "\(result), until \(formattedDate)", locale: locale)
        case .afterCount(let count):
            let clampedCount = max(1, count)
            if clampedCount == 1 {
                result = String(localizedResource: "\(result), \(clampedCount) time", locale: locale)
            } else {
                result = String(localizedResource: "\(result), \(clampedCount) times", locale: locale)
            }
        }

        return result
    }
}

enum EventRecurrence: Hashable {
    case never
    case daily
    case weekly
    case monthly
    case yearly
    case custom(CustomRecurrenceRule)
    case unsupportedExisting

    static let presets: [EventRecurrence] = [
        .never,
        .daily,
        .weekly,
        .monthly,
        .yearly
    ]

    var isRecurring: Bool {
        self != .never
    }

    var isCustom: Bool {
        if case .custom = self {
            return true
        }
        return false
    }

    var isUnsupportedExisting: Bool {
        self == .unsupportedExisting
    }

    func displayTitle(calendar: Calendar = .current) -> String {
        switch self {
        case .never:
            return "Never"
        case .daily:
            return "Daily"
        case .weekly:
            return "Weekly"
        case .monthly:
            return "Monthly"
        case .yearly:
            return "Yearly"
        case .custom(let rule):
            return rule.summary(calendar: calendar)
        case .unsupportedExisting:
            return "Custom (Existing)"
        }
    }

    func localizedDisplayTitle(calendar: Calendar = .current, locale: Locale) -> String {
        switch self {
        case .never:
            return String(localizedResource: "Never", locale: locale)
        case .daily:
            return String(localizedResource: "Daily", locale: locale)
        case .weekly:
            return String(localizedResource: "Weekly", locale: locale)
        case .monthly:
            return String(localizedResource: "Monthly", locale: locale)
        case .yearly:
            return String(localizedResource: "Yearly", locale: locale)
        case .custom(let rule):
            return rule.localizedSummary(calendar: calendar, locale: locale)
        case .unsupportedExisting:
            return String(localizedResource: "Custom (Existing)", locale: locale)
        }
    }

    func makeEKRecurrenceRule(calendar: Calendar = .current) -> EKRecurrenceRule? {
        switch self {
        case .never, .unsupportedExisting:
            return nil
        case .daily:
            return EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil)
        case .weekly:
            return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
        case .monthly:
            return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, end: nil)
        case .yearly:
            return EKRecurrenceRule(recurrenceWith: .yearly, interval: 1, end: nil)
        case .custom(let rule):
            return rule.makeEKRecurrenceRule(calendar: calendar)
        }
    }

    static func from(
        rules: [EKRecurrenceRule]?,
        hasRecurrenceRules: Bool = false
    ) -> EventRecurrence {
        guard let rules, !rules.isEmpty else {
            return hasRecurrenceRules ? .unsupportedExisting : .never
        }

        guard rules.count == 1, let rule = rules.first else {
            return .unsupportedExisting
        }

        let hasUnsupportedComponents =
            !(rule.daysOfTheMonth?.isEmpty ?? true)
            || !(rule.monthsOfTheYear?.isEmpty ?? true)
            || !(rule.weeksOfTheYear?.isEmpty ?? true)
            || !(rule.daysOfTheYear?.isEmpty ?? true)
            || !(rule.setPositions?.isEmpty ?? true)

        if hasUnsupportedComponents {
            return .unsupportedExisting
        }

        let ekDays = rule.daysOfTheWeek ?? []
        if !ekDays.isEmpty && rule.frequency != .weekly {
            return .unsupportedExisting
        }

        var weekdays: Set<RecurrenceWeekday> = []
        for ekDay in ekDays {
            guard ekDay.weekNumber == 0,
                  let weekday = RecurrenceWeekday(ekWeekday: ekDay.dayOfTheWeek) else {
                return .unsupportedExisting
            }
            weekdays.insert(weekday)
        }

        let frequency = RecurrenceFrequency(ekFrequency: rule.frequency)
        let interval = max(1, rule.interval)
        let end = RecurrenceEnd.from(ekRecurrenceEnd: rule.recurrenceEnd)

        if interval == 1 && weekdays.isEmpty && end == .never {
            switch frequency {
            case .daily:
                return .daily
            case .weekly:
                return .weekly
            case .monthly:
                return .monthly
            case .yearly:
                return .yearly
            }
        }

        return .custom(
            CustomRecurrenceRule(
                frequency: frequency,
                interval: interval,
                weekdays: weekdays,
                end: end
            )
        )
    }
}
