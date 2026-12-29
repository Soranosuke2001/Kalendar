# Custom Reminder Time & Custom Event Recurrence Specification

**Status:** Shipped (PR #4)

Living spec for Kalendar's custom reminder time and event recurrence features.

## Scope & Architecture

- **Models:**
  - `Kalendar/Models/EventReminder.swift` — `ReminderUnit` (`Minutes`, `Hours`, `Days`, `Weeks`) and `EventReminder` (`none`, `atTime`, `tenMinutesBefore`, `thirtyMinutesBefore`, `oneHourBefore`, `oneDayBefore`, `custom(value:unit:)`).
  - `Kalendar/Models/EventRecurrence.swift` — `RecurrenceFrequency` (`Daily`, `Weekly`, `Monthly`, `Yearly`), `RecurrenceWeekday`, `RecurrenceEnd` (`never`, `onDate(Date)`, `afterCount(Int)`), `CustomRecurrenceRule`, and `EventRecurrence` (`never`, `daily`, `weekly`, `monthly`, `yearly`, `custom(CustomRecurrenceRule)`, `unsupportedExisting`).
  - `EventReminderOption` in `CalendarEvent.swift` remains a preset-only enum for `AppSettings.defaultReminder` and `SettingsView`.
  - `CalendarEvent` stores `reminder: EventReminder` and `recurrence: EventRecurrence`, deriving `isRecurring` from `recurrence != .never`.
- **Services:**
  - `CalendarServicing` protocol defines `saveEvent` and `updateEvent` with `EventReminder`, `EventRecurrence`, and `Calendar` (plus convenience overloads).
  - `CalendarService` remains the sole owner of `EKEventStore` access and applies `EKAlarm` from `EventReminder.makeEKAlarm()` and `EKRecurrenceRule` from `EventRecurrence.makeEKRecurrenceRule(calendar:)`.
  - `MockCalendarService` and `SampleCalendarData` support `EventReminder`, `EventRecurrence`, and `.unsupportedExisting` preservation in DEBUG Sample Data Mode and previews.
- **Views:**
  - `AddEventView` replaces the inline reminder `Picker` with `NavigationLink` rows for **Reminder** and **Repeat** showing concise summaries (and clamps custom `.onDate` recurrence end dates if `startDate` moves past them).
  - `Kalendar/Views/ReminderPickerView.swift` — dedicated sub-view for selecting a preset or custom relative offset.
  - `Kalendar/Views/RecurrencePickerView.swift` — dedicated sub-view for selecting a preset or configuring custom recurrence (frequency, interval, weekly weekdays, and end condition).

## Feature Behavior

### Custom Reminder Time (`EKAlarm`)
- Single reminder per event in `AddEventView`.
- Presets: `None`, `At time of event`, `10 minutes before`, `30 minutes before`, `1 hour before`, `1 day before`.
- Custom option: positive integer value (`1...999`) + unit (`Minutes`, `Hours`, `Days`, `Weeks`) before the event.
- Syncs natively with Apple Calendar via `EKAlarm(relativeOffset:)` (never `UserNotifications`).
- Loading existing events from EventKit maps exact preset offsets to presets and other negative offsets to the largest clean custom unit (`weeks` -> `days` -> `hours` -> `minutes`).
- `SettingsView` keeps **Default Reminder** as presets only (`EventReminderOption`).

### Custom Event Recurrence (`EKRecurrenceRule`)
- Presets: `Never`, `Daily`, `Weekly`, `Monthly`, `Yearly`.
- Custom option:
  - **Frequency:** Daily, Weekly, Monthly, Yearly.
  - **Interval:** Every `N` days / weeks / months / years (`1...999`).
  - **Weekly days of week:** Multi-select weekdays (defaults to the event's start weekday; prevents deselecting the last remaining day).
  - **End condition:** `Never`, `On Date` (`EKRecurrenceEnd(end:)` inclusive through end of the selected day), or `After N occurrences` (`EKRecurrenceEnd(occurrenceCount:)`).
- Displays a concise human-readable summary in `AddEventView` (e.g., `"Every 2 weeks on Mon, Wed"`).

## Edge Cases & Compatibility

- **Unsupported Apple Calendar recurrence rules** (e.g., multiple rules, monthly nth-weekday rules, yearly month/week/day rules, or `setPositions`):
  - Represented as `EventRecurrence.unsupportedExisting` and displayed as `"Custom (Existing)"`.
  - Preserved untouched on save unless the user explicitly selects a different Repeat option.
- **Recurring event edits and deletions (`EKSpan`):**
  - The `"This Event Only"` / `"Future Events"` confirmation dialog applies when editing or deleting any recurring event (in `AddEventView` and `AgendaListView`).
- **Read-only calendars & denied permissions:**
  - `AddEventView` opens events from read-only calendars in read-only `"Event Details"` mode (with a lock notice and editing/deletion disabled), while `CalendarService` and `MockCalendarService` guard all reads and writes.
- **Previews & Tests:**
  - `CalendarEvent.mockEvents` includes custom reminder and recurring examples.
  - `KalendarTests` covers deterministic unit tests for `EventReminder`, `EventRecurrence`, and `CalendarViewModel` create/update state transitions.

## Out of Scope
- Multiple alarms per event or absolute date/time alarms (`EKAlarm(absoluteDate:)`).
- Monthly nth-weekday or yearly month/weekday custom recurrence rules.
- Custom default reminders in `SettingsView`.
