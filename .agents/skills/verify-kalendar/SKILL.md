---
name: verify-kalendar
description: >-
  Verify that Kalendar actually builds, passes unit tests, and works across core
  user journeys. Use after implementing a feature or bug fix, before declaring
  work done.
---

# Verify Kalendar

Never declare a task done based on reading code alone. Prove the change works against the real build and test suite.

## 1. Check Environment

- If running on **macOS with Xcode**, run all build and test commands below.
- If running in a **non-macOS environment** (where `xcodebuild` is unavailable), state explicitly that Xcode build/test verification could not run here, perform a thorough static check (types, imports, `#Preview` constructors, `AGENTS.md` guardrails), and give the user the exact `xcodebuild` commands to run locally.

## 2. Build & Unit Tests

Pick an available iOS Simulator (`xcrun simctl list devices available`), then run:

```bash
xcodebuild build \
  -project Kalendar.xcodeproj \
  -scheme Kalendar \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

```bash
xcodebuild test \
  -project Kalendar.xcodeproj \
  -scheme Kalendar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KalendarTests
```

If UI flows changed, also run UI tests:

```bash
xcodebuild test \
  -project Kalendar.xcodeproj \
  -scheme Kalendar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KalendarUITests
```

## 3. Core Feature Verification Map

Whenever a change touches one of these areas, confirm the corresponding journey (via unit tests, UI tests, or Simulator check):

- **Mode & Date Navigation (`CalendarView`, `YearCalendarView`, `CalendarGridView`, `WeekTimelineView`):**
  - Switch Year / Month / Week; scroll or swipe between years/months/weeks; tap Today and Month/Year pickers; select a date in an adjacent month and confirm `displayedMonth` and visible events update.
  - Visually confirm in Simulator (especially when UI chrome or headers change) that Year ↔ Month ↔ Week transitions stay a pure in-place `.opacity` crossfade with no vertical frame jump and no duplicated headers or dividers.
- **Event Creation, Editing & Deletion (`AddEventView`, `AgendaListView`, `HourlyTimelineView`):**
  - Create timed and all-day events with reminders (`EKAlarm`); edit and delete both single and recurring events (`EKSpan`); confirm read-only calendars are handled safely.
- **Search (`EventSearchView`):**
  - Search by title, location, and notes across `EventSearchWindow` options; tap a result and confirm navigation + pending detail presentation.
- **Calendar Source Filtering (`CalendarFilterView`, `CalendarService`):**
  - Toggle individual calendars and Show/Hide All; confirm disabled identifiers persist in `UserDefaults` and immediately refresh visible events.

## 4. Report Evidence

Report the exact commands run, pass/fail counts, and any unverified gaps (e.g., live EventKit permissions on device vs. preview/simulator).
