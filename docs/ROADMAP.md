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
- [x] **Custom Reminder Time & Custom Event Recurrence** (PR #4, spec: [docs/specs/custom-reminder-and-recurrence.md](./specs/custom-reminder-and-recurrence.md)): Custom relative `EKAlarm` offsets (`minutes`/`hours`/`days`/`weeks`), recurrence presets + custom `EKRecurrenceRule` (interval, weekly weekdays, end Never/On Date/After N times), and preservation of unsupported Apple Calendar rules
- [x] **Expanded Unit Test Suite** (PR #5): Deterministic `@MainActor` Swift Testing coverage across `AppSettings`, `CalendarViewModel`, `CalendarService`/`MockCalendarService`, `EventReminder`, and `EventRecurrence`
- [x] **Calendar Theming & Custom Backgrounds** (PR #6, spec: [docs/specs/theming.md](./specs/theming.md)): Custom background color and photo (`PhotosPicker`), dim and blur readability controls, translucent surfaces across Month, Week, and Day views, and custom date text and current-day highlight colors
- [x] **Shared Xcode Scheme & Test Plan** (PR #7): Shared `Kalendar.xcscheme` and `Kalendar.xctestplan` running `KalendarTests` on a single simulator without parallel simulator cloning

## In Progress
- [ ] **Vertical Month Scrolling & Header Date Pickers** (spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Continuous vertical month scrolling with pinned weekday header, adjacent-month prefetching, tappable Month/Year header pickers, smooth Today/Search scrolling, and horizontal swipe in Week & Day views
- [ ] **Custom Holiday Date Color** (spec: [docs/specs/theming.md](./specs/theming.md)): Auto-detect EventKit holiday calendars and customize holiday date text color (default red) with presets, `ColorPicker`, live theme preview, and Month/Week support

## Future Backlog (Unordered)

### Theming & Visual Customization
- [ ] Custom app icon selector

### Calendar Views, Navigation & Motion
- [ ] Home Screen / Lock Screen widgets (`WidgetKit`)
- [ ] Year view showing all 12 months and dates (Apple Calendar style)
- [ ] Horizontal touch scroll between months *(maybe)*
- [ ] Transitions and animations when switching between Year / Month / Week / Day
- [ ] Timeline interactions (tap empty hour slot to quick-add, drag to reschedule)
- [ ] Richer Month view cells (event titles and multi-day bars instead of dots only)

### Events, Search & Voice
- [ ] Edit existing calendars (change name and color)
- [ ] Custom date range picker in event search
- [ ] Location search and autocomplete via Apple Maps, Google Maps, or another location service
- [ ] Quick-add events using speech-to-text (and natural-language parsing)
- [ ] Siri integration (App Intents / Shortcuts)

### Settings, Localization, Account & Support
- [ ] Change default app language in Settings
- [ ] Support page with a ticket submission form for bug reports and feature requests
- [ ] Social login and cloud backup option

### Engineering & Quality
- [ ] Split `CalendarViewModel` helpers as features grow
