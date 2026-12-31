# Kalendar Roadmap

Personal daily-driver iOS calendar app built with SwiftUI and EventKit. Keep this file short and update it in the same PR when a milestone ships.

## Shipped
- [x] Year, Month, and Week/Day views with dynamic EventKit fetching (`YearCalendarView`, `CalendarGridView`, `WeekTimelineView`, `HourlyTimelineView`, `AgendaListView`)
- [x] Create, edit, and delete events with native `EKAlarm` reminders and recurring `EKSpan` support
- [x] Event search with configurable date windows (`EventSearchView`)
- [x] Calendar source filtering persisted in `UserDefaults` (`CalendarFilterView`)
- [x] Repo-specific agent skills under `.agents/skills/`
- [x] **Settings v1** (PR #1, spec: [docs/specs/settings.md](./specs/settings.md)): Appearance (System / Light / Dark), default launch view, start of week, 12h/24h time format, default reminder & duration, and updated toolbar layout
- [x] **Sample Dummy Data Mode & `CalendarServicing` seam** (PR #3): `DEBUG` toggle + Reset Sample Data in Settings, rich multi-month sandbox fixtures, and initial `KalendarTests` unit tests
- [x] **Custom Reminder Time & Custom Event Recurrence** (PR #4, spec: [docs/specs/custom-reminder-and-recurrence.md](./specs/custom-reminder-and-recurrence.md)): Custom relative `EKAlarm` offsets (`minutes`/`hours`/`days`/`weeks`), recurrence presets + custom `EKRecurrenceRule` (interval, weekly weekdays, end Never/On Date/After N times), and preservation of unsupported Apple Calendar rules
- [x] **Expanded Unit Test Suite** (PR #5): Deterministic `@MainActor` Swift Testing coverage across `AppSettings`, `CalendarViewModel`, `CalendarService`/`MockCalendarService`, `EventReminder`, and `EventRecurrence`
- [x] **Calendar Theming** (PR #6, updated PR #14, spec: [docs/specs/theming.md](./specs/theming.md)): Custom date text color and current-day highlight color
- [x] **Shared Xcode Scheme & Test Plan** (PR #7): Shared `Kalendar.xcscheme` and `Kalendar.xctestplan` running `KalendarTests` on a single simulator without parallel simulator cloning
- [x] **Vertical Month Scrolling & Header Date Pickers** (PR #9, spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Continuous vertical month scrolling with pinned weekday header, adjacent-month prefetching, tappable Month/Year header pickers, smooth Today/Search scrolling, and horizontal swipe in Week/Day timeline view
- [x] **Custom Holiday Date Color** (PR #11, spec: [docs/specs/theming.md](./specs/theming.md)): Auto-detect EventKit holiday calendars and customize holiday date text color (default red) with presets, `ColorPicker`, live theme preview, optional holiday calendar color sync, and Year/Month/Week support
- [x] **Calendar Reliability, Concurrency & Performance Fixes** (PR #12): Read-only event details in `AddEventView`, recurring event delete `EKSpan` confirmation, day-indexed event lookup, debounced search, and `@MainActor` isolation fixes
- [x] **ViewModel Helper Split & Shared View/Service Deduplication** (PR #13): Extracted `CalendarDateHelper`, `TimelineLayoutEngine`, `CalendarActiveSheet`, `CalendarServicing` default implementations, shared `EventRowView`, and `.onHorizontalSwipe` modifier
- [x] **Header Toolbar Customization & Today Toggle** (PR #16, spec: [docs/specs/settings.md](./specs/settings.md)): Customized header toolbar layout, removed Liquid Glass border, and added Today button toggle in Settings
- [x] **Move Calendar Visibility into Settings** (PR #18, spec: [docs/specs/settings.md](./specs/settings.md)): Removed the bottom toolbar footer from `CalendarView` and moved `CalendarFilterView` into `SettingsView` as a pushed `NavigationLink` with a live visibility summary (`All`, `X of Y`, `None`, or `Access Needed`)
- [x] **Customer Support in Settings** (PR #19, spec: [docs/specs/customer-support.md](./specs/customer-support.md)): New Customer Support section in `SettingsView` with an expandable 5-question FAQ modal (`SupportFAQView`) and a login-gated Contact Support form (`SupportFormView`) with topic dropdown, details box, `PhotosPicker` image attachments, `MessageUI` mail composer + fallback alert, and a `DEBUG` "Simulate Logged In" toggle
- [x] **Year View & Vertical Scrolling** (PR #17, PR #21, spec: [docs/specs/year-view.md](./specs/year-view.md)): Continuous vertically scrolling 3×4 mini-month grid with tappable inline year headers, sliding year window, 3-year adjacent holiday pre-fetching, themed Today highlight, tap-to-open Month view, pure opacity crossfade across Year / Month / Day, and removal of redundant standalone Day view
- [x] **MainActor Isolation & Test Fixes** (PR #23): Fixed `SupportConfiguration` actor isolation warnings and `CalendarViewModelTests` DST helper call
- [x] **In-App Language Settings** (PR #20, spec: [docs/specs/app-language.md](./specs/app-language.md)): In-app language switcher (`System`, `English`, `日本語`) in `SettingsView` backed by `Localizable.xcstrings`, live SwiftUI `.locale` environment switching, and localized calendar/date formatting across all user-facing screens
- [x] **Day View Header & Interactive Horizontal Paging** (PR #25, spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Display the selected date's full month, day, and year in Day view (`December 31, 2026` / `2026年 12月 31日`) while keeping Month and Year tappable, with touch-tracking horizontal paging on the week strip (by week) and day timeline (by day) backed by adjacent-week pre-fetching
- [x] **UI Polish — Custom Theme Badge, Selected Date Highlight & Blue Submission Buttons** (PR #26, spec: [docs/specs/theming.md](./specs/theming.md)): Show `Custom` in Settings when the calendar theme is customized, style selected non-today dates with the same highlight circle/contrast color as selected Today, and use prominent blue-tinted buttons (`.borderedProminent` + `.tint(.blue)`) for `Add`, `Save`, `Done`, and `Send Support Request` actions
- [x] **Smooth Day View Timeline Transitions** (PR #29, spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Replace multi-day pager skips on week-strip swipes, day taps, Today, and Month/Year/Search jumps with a smooth directional crossfade + subtle slide (respecting Reduce Motion), preserve 1:1 timeline paging, and synchronize the vertical time-of-day scroll offset consistently across day switches without resetting to 12 AM

## In Progress
- [ ] **Mode Zoom Transitions** (spec: [docs/specs/mode-zoom-transitions.md](./specs/mode-zoom-transitions.md)): Directional, reversible transitions across Year ↔ Month and Year ↔ Day (focal zoom on the selected/tapped month cell) and Month ↔ Day (1:1 vertical week-slide moving the selected week row into Day view's week strip), with Reduce Motion opacity fallback

## Future Backlog (Unordered)

### Theming & Visual Customization
- [ ] Custom app icon selector

### Calendar Views, Navigation & Motion
- [ ] Home Screen / Lock Screen widgets (`WidgetKit`)
- [ ] Horizontal touch scroll between months *(maybe)*
- [ ] Timeline interactions (tap empty hour slot to quick-add, drag to reschedule)
- [ ] Richer Month view cells (event titles and multi-day bars instead of dots only)

### Events, Search & Voice
- [ ] Edit existing calendars (change name and color)
- [ ] Custom date range picker in event search
- [ ] Location search and autocomplete via Apple Maps, Google Maps, or another location service
- [ ] Quick-add events using speech-to-text (and natural-language parsing)
- [ ] Siri integration (App Intents / Shortcuts)

### Settings, Localization & Account
- [ ] Social login and cloud backup option
