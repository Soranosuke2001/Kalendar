# Kalendar Roadmap

Personal daily-driver iOS calendar app built with SwiftUI and EventKit. Keep this file short and update it in the same PR when a milestone ships.

## Shipped
- [x] Month, Week, and Day views with dynamic EventKit fetching (`CalendarGridView`, `WeekTimelineView`, `DayTimelineView`, `HourlyTimelineView`, `AgendaListView`)
- [x] Create, edit, and delete events with native `EKAlarm` reminders and recurring `EKSpan` support
- [x] Event search with configurable date windows (`EventSearchView`)
- [x] Calendar source filtering persisted in `UserDefaults` (`CalendarFilterView`)
- [x] Repo-specific agent skills under `.agents/skills/`
- [x] **Settings v1** (PR #1, spec: [docs/specs/settings.md](./specs/settings.md)): Appearance (System / Light / Dark), default launch view, start of week, 12h/24h time format, default reminder & duration, and updated toolbar layout
- [x] **Sample Dummy Data Mode & `CalendarServicing` seam** (PR #3): `DEBUG` toggle + Reset Sample Data in Settings, rich multi-month sandbox fixtures, subtle "Sample Data" banner, and initial `KalendarTests` unit tests

## In Progress
- [ ] **Custom Reminder Time & Custom Event Recurrence** (PR #4, spec: [docs/specs/custom-reminder-and-recurrence.md](./specs/custom-reminder-and-recurrence.md))
  - Custom relative reminder offset (`EKAlarm`: minutes / hours / days / weeks before event)
  - Event recurrence presets (Never / Daily / Weekly / Monthly / Yearly) + Custom (`EKRecurrenceRule`: interval, weekly weekdays, end Never / On Date / After N times)
  - Safe preservation of unsupported Apple Calendar recurrence rules

## Future Backlog (Unordered)

### Theming & Visual Customization
- [ ] Custom app icon selector
- [ ] Custom calendar background color
- [ ] Custom calendar background image
- [ ] Custom default date text color
- [ ] Custom highlight color for the current day
- [ ] Custom date color for holidays

### Calendar Views, Navigation & Motion
- [ ] Home Screen / Lock Screen widgets (`WidgetKit`)
- [ ] Year view showing all 12 months and dates (Apple Calendar style)
- [ ] Vertical touch scroll between months
- [ ] Horizontal touch scroll between months *(maybe)*
- [ ] Transitions and animations when switching between Year / Month / Week / Day
- [ ] Timeline interactions (tap empty hour slot to quick-add, drag to reschedule)
- [ ] Richer Month view cells (event titles and multi-day bars instead of dots only)

### Events, Search & Voice
- [ ] Custom date range picker in event search
- [ ] Location search and autocomplete via Apple Maps, Google Maps, or another location service
- [ ] Quick-add events using speech-to-text (and natural-language parsing)
- [ ] Siri integration (App Intents / Shortcuts)

### Settings, Localization, Account & Support
- [ ] Change default app language in Settings
- [ ] Support page with a ticket submission form for bug reports and feature requests
- [ ] Social login and cloud backup option

### Engineering & Quality
- [ ] Sample dummy data mode/fixtures for testing and UI development
- [ ] Baseline unit tests in `KalendarTests` (`events(for:)`, `timelineLayout(for:)`, `daysInMonthGrid`, `EventReminderOption`)
- [ ] Extract `CalendarService` protocol seam and split `CalendarViewModel` helpers as features grow
