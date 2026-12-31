//
//  EventReminder.swift
//  Kalendar
//

import EventKit
import Foundation
import SwiftUI

enum ReminderUnit: String, CaseIterable, Identifiable, Hashable {
    case minutes = "Minutes"
    case hours = "Hours"
    case days = "Days"
    case weeks = "Weeks"

    var id: String { rawValue }

    var localizedTitle: LocalizedStringKey {
        LocalizedStringKey(rawValue)
    }

    var secondsPerUnit: TimeInterval {
        switch self {
        case .minutes:
            return 60
        case .hours:
            return 60 * 60
        case .days:
            return 24 * 60 * 60
        case .weeks:
            return 7 * 24 * 60 * 60
        }
    }

    func localizedUnitName(for value: Int) -> String {
        let isSingular = value == 1
        switch self {
        case .minutes:
            return isSingular ? "minute" : "minutes"
        case .hours:
            return isSingular ? "hour" : "hours"
        case .days:
            return isSingular ? "day" : "days"
        case .weeks:
            return isSingular ? "week" : "weeks"
        }
    }

    func localizedBeforeText(for value: Int, locale: Locale) -> String {
        let clamped = max(1, value)
        switch self {
        case .minutes:
            return clamped == 1
                ? String(localizedResource: "\(clamped) minute before", locale: locale)
                : String(localizedResource: "\(clamped) minutes before", locale: locale)
        case .hours:
            return clamped == 1
                ? String(localizedResource: "\(clamped) hour before", locale: locale)
                : String(localizedResource: "\(clamped) hours before", locale: locale)
        case .days:
            return clamped == 1
                ? String(localizedResource: "\(clamped) day before", locale: locale)
                : String(localizedResource: "\(clamped) days before", locale: locale)
        case .weeks:
            return clamped == 1
                ? String(localizedResource: "\(clamped) week before", locale: locale)
                : String(localizedResource: "\(clamped) weeks before", locale: locale)
        }
    }
}

enum EventReminder: Hashable {
    case none
    case atTime
    case tenMinutesBefore
    case thirtyMinutesBefore
    case oneHourBefore
    case oneDayBefore
    case custom(value: Int, unit: ReminderUnit)

    static let presets: [EventReminder] = [
        .none,
        .atTime,
        .tenMinutesBefore,
        .thirtyMinutesBefore,
        .oneHourBefore,
        .oneDayBefore
    ]

    init(preset: EventReminderOption) {
        switch preset {
        case .none:
            self = .none
        case .atTime:
            self = .atTime
        case .tenMinutesBefore:
            self = .tenMinutesBefore
        case .thirtyMinutesBefore:
            self = .thirtyMinutesBefore
        case .oneHourBefore:
            self = .oneHourBefore
        case .oneDayBefore:
            self = .oneDayBefore
        }
    }

    var isCustom: Bool {
        if case .custom = self {
            return true
        }
        return false
    }

    var displayTitle: String {
        switch self {
        case .none:
            return "None"
        case .atTime:
            return "At time of event"
        case .tenMinutesBefore:
            return "10 minutes before"
        case .thirtyMinutesBefore:
            return "30 minutes before"
        case .oneHourBefore:
            return "1 hour before"
        case .oneDayBefore:
            return "1 day before"
        case .custom(let value, let unit):
            let clamped = max(1, value)
            return "\(clamped) \(unit.localizedUnitName(for: clamped)) before"
        }
    }

    func localizedDisplayTitle(locale: Locale) -> String {
        switch self {
        case .none:
            return String(localizedResource: "None", locale: locale)
        case .atTime:
            return String(localizedResource: "At time of event", locale: locale)
        case .tenMinutesBefore:
            return String(localizedResource: "10 minutes before", locale: locale)
        case .thirtyMinutesBefore:
            return String(localizedResource: "30 minutes before", locale: locale)
        case .oneHourBefore:
            return String(localizedResource: "1 hour before", locale: locale)
        case .oneDayBefore:
            return String(localizedResource: "1 day before", locale: locale)
        case .custom(let value, let unit):
            return unit.localizedBeforeText(for: value, locale: locale)
        }
    }

    var relativeOffset: TimeInterval? {
        switch self {
        case .none:
            return nil
        case .atTime:
            return 0
        case .tenMinutesBefore:
            return -10 * 60
        case .thirtyMinutesBefore:
            return -30 * 60
        case .oneHourBefore:
            return -60 * 60
        case .oneDayBefore:
            return -24 * 60 * 60
        case .custom(let value, let unit):
            return -TimeInterval(max(1, value)) * unit.secondsPerUnit
        }
    }

    func makeEKAlarm() -> EKAlarm? {
        guard let relativeOffset else { return nil }
        return EKAlarm(relativeOffset: relativeOffset)
    }

    static func from(alarms: [EKAlarm]?, eventStartDate: Date?) -> EventReminder {
        guard let firstAlarm = alarms?.first else {
            return .none
        }

        let offset: TimeInterval
        if let absoluteDate = firstAlarm.absoluteDate, let eventStartDate {
            offset = absoluteDate.timeIntervalSince(eventStartDate)
        } else {
            offset = firstAlarm.relativeOffset
        }

        return from(relativeOffset: offset)
    }

    static func from(relativeOffset offset: TimeInterval) -> EventReminder {
        let presetOffsets: [(EventReminder, TimeInterval)] = [
            (.atTime, 0),
            (.tenMinutesBefore, -10 * 60),
            (.thirtyMinutesBefore, -30 * 60),
            (.oneHourBefore, -60 * 60),
            (.oneDayBefore, -24 * 60 * 60)
        ]

        if let exactMatch = presetOffsets.first(where: { abs($0.1 - offset) < 1 }) {
            return exactMatch.0
        }

        if offset >= 0 {
            return .atTime
        }

        let totalSeconds = Int(round(abs(offset)))
        if totalSeconds == 0 {
            return .atTime
        }

        let weekSeconds = Int(ReminderUnit.weeks.secondsPerUnit)
        let daySeconds = Int(ReminderUnit.days.secondsPerUnit)
        let hourSeconds = Int(ReminderUnit.hours.secondsPerUnit)

        if totalSeconds % weekSeconds == 0 {
            return .custom(value: totalSeconds / weekSeconds, unit: .weeks)
        }
        if totalSeconds % daySeconds == 0 {
            return .custom(value: totalSeconds / daySeconds, unit: .days)
        }
        if totalSeconds % hourSeconds == 0 {
            return .custom(value: totalSeconds / hourSeconds, unit: .hours)
        }

        let minutes = max(1, Int(round(abs(offset) / ReminderUnit.minutes.secondsPerUnit)))
        return .custom(value: minutes, unit: .minutes)
    }
}
