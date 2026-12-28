# Kalendar Roadmap

Personal daily-driver iOS calendar app built with SwiftUI and EventKit. Keep this file short and update it in the same PR when a milestone ships.

## Shipped
- [x] Month, Week, and Day views with dynamic EventKit fetching (`CalendarGridView`, `WeekTimelineView`, `DayTimelineView`, `HourlyTimelineView`, `AgendaListView`)
- [x] Create, edit, and delete events with native `EKAlarm` reminders and recurring `EKSpan` support
- [x] Event search with configurable date windows (`EventSearchView`)
- [x] Calendar source filtering persisted in `UserDefaults` (`CalendarFilterView`)
- [x] Repo-specific agent skills under `.agents/skills/`

## In Progress
- [ ] **Settings v1** (PR #1, spec: [docs/specs/settings.md](./specs/settings.md))
  - Appearance (System / Light / Dark) + Dark Mode contrast pass
  - Default launch view, start of week, and 12h/24h time format
  - Default reminder and default duration for new events
  - Toolbar layout update (Search left of Today, Settings right of Add)

## Next Candidates
- [ ] Baseline unit tests in `KalendarTests` (`events(for:)`, `timelineLayout(for:)`, `daysInMonthGrid`, `EventReminderOption`)
- [ ] Creating and editing recurrence rules (`EKRecurrenceRule`: Daily, Weekly, Monthly, Yearly)
- [ ] Settings v2+ additions (see [docs/specs/settings.md](./specs/settings.md#planned--later-for-settings))
- [ ] Timeline interactions (tap empty hour slot to quick-add, drag to reschedule)

## Later
- [ ] Richer Month view cells (event titles and multi-day bars instead of dots only)
- [ ] Natural-language quick event entry
- [ ] Extract `CalendarService` protocol seam and split `CalendarViewModel` helpers as features grow
