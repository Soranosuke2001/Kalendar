//
//  EventReminderTests.swift
//  KalendarTests
//

import EventKit
import Foundation
import Testing
@testable import Kalendar

@MainActor
struct EventReminderTests {

    @Test func presetRelativeOffsetsAndAlarms() {
        #expect(EventReminder.none.relativeOffset == nil)
        #expect(EventReminder.none.makeEKAlarm() == nil)
        #expect(EventReminder.atTime.makeEKAlarm()?.relativeOffset == 0)
        #expect(EventReminder.tenMinutesBefore.makeEKAlarm()?.relativeOffset == -600)
        #expect(EventReminder.thirtyMinutesBefore.makeEKAlarm()?.relativeOffset == -1800)
        #expect(EventReminder.oneHourBefore.makeEKAlarm()?.relativeOffset == -3600)
        #expect(EventReminder.oneDayBefore.makeEKAlarm()?.relativeOffset == -86_400)
    }

    @Test func customRelativeOffsetsAndDisplayTitles() {
        let fifteenMinutes = EventReminder.custom(value: 15, unit: .minutes)
        #expect(fifteenMinutes.displayTitle == "15 minutes before")
        #expect(fifteenMinutes.relativeOffset == -900)
        #expect(fifteenMinutes.makeEKAlarm()?.relativeOffset == -900)

        let oneHour = EventReminder.custom(value: 1, unit: .hours)
        #expect(oneHour.displayTitle == "1 hour before")
        #expect(oneHour.relativeOffset == -3600)

        let threeDays = EventReminder.custom(value: 3, unit: .days)
        #expect(threeDays.displayTitle == "3 days before")
        #expect(threeDays.relativeOffset == -259_200)

        let twoWeeks = EventReminder.custom(value: 2, unit: .weeks)
        #expect(twoWeeks.displayTitle == "2 weeks before")
        #expect(twoWeeks.relativeOffset == -1_209_600)

        let clamped = EventReminder.custom(value: 0, unit: .minutes)
        #expect(clamped.displayTitle == "1 minute before")
        #expect(clamped.relativeOffset == -60)
    }

    @Test func mapsEKAlarmsToPresetsAndCustomUnits() {
        #expect(EventReminder.from(alarms: nil, eventStartDate: nil) == .none)
        #expect(EventReminder.from(alarms: [], eventStartDate: nil) == .none)

        #expect(EventReminder.from(alarms: [EKAlarm(relativeOffset: 0)], eventStartDate: nil) == .atTime)
        #expect(EventReminder.from(alarms: [EKAlarm(relativeOffset: -600)], eventStartDate: nil) == .tenMinutesBefore)
        #expect(EventReminder.from(alarms: [EKAlarm(relativeOffset: -3600)], eventStartDate: nil) == .oneHourBefore)
        #expect(EventReminder.from(alarms: [EKAlarm(relativeOffset: -86_400)], eventStartDate: nil) == .oneDayBefore)

        // Custom offsets pick the largest clean unit.
        #expect(
            EventReminder.from(alarms: [EKAlarm(relativeOffset: -900)], eventStartDate: nil)
                == .custom(value: 15, unit: .minutes)
        )
        #expect(
            EventReminder.from(alarms: [EKAlarm(relativeOffset: -7200)], eventStartDate: nil)
                == .custom(value: 2, unit: .hours)
        )
        #expect(
            EventReminder.from(alarms: [EKAlarm(relativeOffset: -259_200)], eventStartDate: nil)
                == .custom(value: 3, unit: .days)
        )
        #expect(
            EventReminder.from(alarms: [EKAlarm(relativeOffset: -1_209_600)], eventStartDate: nil)
                == .custom(value: 2, unit: .weeks)
        )
    }

    @Test func mapsAbsoluteDateAlarmUsingEventStartDate() throws {
        let calendar = TestFixtures.calendar()
        let start = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 5, day: 10, hour: 14, minute: 0))
        )
        let alarmDate = try #require(calendar.date(byAdding: .minute, value: -45, to: start))
        let alarm = EKAlarm(absoluteDate: alarmDate)

        #expect(EventReminder.from(alarms: [alarm], eventStartDate: start) == .custom(value: 45, unit: .minutes))
    }

    @Test func convertsEverySettingsPresetOption() {
        #expect(EventReminder(preset: .none) == .none)
        #expect(EventReminder(preset: .atTime) == .atTime)
        #expect(EventReminder(preset: .tenMinutesBefore) == .tenMinutesBefore)
        #expect(EventReminder(preset: .thirtyMinutesBefore) == .thirtyMinutesBefore)
        #expect(EventReminder(preset: .oneHourBefore) == .oneHourBefore)
        #expect(EventReminder(preset: .oneDayBefore) == .oneDayBefore)
    }

    @Test func handlesEdgeOffsetsRoundingAndMultipleAlarms() {
        // Positive offsets clamp to .atTime.
        #expect(EventReminder.from(relativeOffset: 300) == .atTime)

        // Sub-second drift still matches presets.
        #expect(EventReminder.from(relativeOffset: -600.4) == .tenMinutesBefore)
        #expect(EventReminder.from(relativeOffset: -1799.6) == .thirtyMinutesBefore)

        // Short negative offsets clamp to at least 1 minute; fractional minutes round cleanly.
        #expect(EventReminder.from(relativeOffset: -20) == .custom(value: 1, unit: .minutes))
        #expect(EventReminder.from(relativeOffset: -90) == .custom(value: 2, unit: .minutes))

        // Negative custom values clamp to 1.
        let negativeCustom = EventReminder.custom(value: -5, unit: .hours)
        #expect(negativeCustom.displayTitle == "1 hour before")
        #expect(negativeCustom.relativeOffset == -3600)

        // Multiple alarms read the first alarm.
        let alarms = [
            EKAlarm(relativeOffset: -900),
            EKAlarm(relativeOffset: -3600)
        ]
        #expect(EventReminder.from(alarms: alarms, eventStartDate: nil) == .custom(value: 15, unit: .minutes))
    }

    @Test func customFlagDistinguishesPresetsFromCustom() {
        for preset in EventReminder.presets {
            #expect(preset.isCustom == false)
        }
        #expect(EventReminder.custom(value: 25, unit: .minutes).isCustom == true)
    }

    @Test func localizedDisplayTitlesSupportEnglishAndJapanese() {
        let english = Locale(identifier: "en")
        let japanese = Locale(identifier: "ja")

        #expect(EventReminder.none.localizedDisplayTitle(locale: english) == "None")
        #expect(EventReminder.atTime.localizedDisplayTitle(locale: english) == "At time of event")
        #expect(EventReminder.custom(value: 1, unit: .hours).localizedDisplayTitle(locale: english) == "1 hour before")
        #expect(EventReminder.custom(value: 15, unit: .minutes).localizedDisplayTitle(locale: english) == "15 minutes before")

        #expect(EventReminder.none.localizedDisplayTitle(locale: japanese) == "なし")
        #expect(EventReminder.atTime.localizedDisplayTitle(locale: japanese) == "予定の時刻")
        #expect(EventReminder.tenMinutesBefore.localizedDisplayTitle(locale: japanese) == "10分前")
        #expect(EventReminder.custom(value: 15, unit: .minutes).localizedDisplayTitle(locale: japanese) == "15分前")
        #expect(EventReminder.custom(value: 2, unit: .hours).localizedDisplayTitle(locale: japanese) == "2時間前")
        #expect(EventReminder.custom(value: 3, unit: .days).localizedDisplayTitle(locale: japanese) == "3日前")
        #expect(EventReminder.custom(value: 1, unit: .weeks).localizedDisplayTitle(locale: japanese) == "1週間前")
    }
}
