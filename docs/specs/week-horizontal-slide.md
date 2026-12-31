# Week View Horizontal Slide Animations

**Status:** In Progress

## Overview

Adds directional horizontal sliding transitions to both horizontal swipe surfaces in `WeekTimelineView`:

- **Week header strip (`weekHeaderStrip`):** Swiping left or right slides the 7-day header strip directionally between weeks (`.trailing` to `.leading` when moving forward; `.leading` to `.trailing` when moving backward).
- **Day timeline (`AllDayBannerView` + `HourlyTimelineView`):** Swiping left or right on either the week header strip or the hourly timeline slides the all-day banner and hourly timeline together in the matching direction.
- **Same-week day taps:** Tapping an earlier or later day inside `weekHeaderStrip` slides the day timeline directionally while keeping `weekHeaderStrip` stationary.
- **Reduce Motion:** When `@Environment(\.accessibilityReduceMotion)` is enabled, directional slides fall back to a short `.opacity` crossfade.

## Architecture & Key Types

- **`HorizontalSlideDirection` & `CalendarDateHelper`** (`Kalendar/Models/CalendarDateHelper.swift`)
  - `HorizontalSlideDirection`: `.forward` and `.backward` (`Equatable`, `Sendable`).
  - `CalendarDateHelper.weekStart(for:calendar:)`: Returns the normalized week start date using `calendar.dateInterval(of: .weekOfYear, for:)`, respecting `calendar.firstWeekday`. Used as the stable identity for `weekHeaderStrip` so it transitions only when the week changes.
  - `CalendarDateHelper.slideDirection(from:to:calendar:)`: Compares normalized `calendar.startOfDay(for:)` dates and returns `.forward`, `.backward`, or `nil` when both timestamps fall on the same calendar day.
- **`onHorizontalSwipe`** (`Kalendar/Views/HourlyTimelineView.swift`)
  - Adds an optional `animation: Animation? = .snappy(duration: 0.25)` parameter so `WeekTimelineView` can pass `animation: nil`, set `slideDirection`, and run `withAnimation(slideAnimation)` directly.
- **`WeekTimelineView`** (`Kalendar/Views/WeekTimelineView.swift`)
  - Wraps `weekHeaderStrip` in a clipped `ZStack` keyed by `selectedWeekStart` and `dayTimelineContent` (`AllDayBannerView` + `HourlyTimelineView`) in a clipped `ZStack` keyed by `selectedDayStart`.
  - Attaches `.onHorizontalSwipe` to `weekHeaderStrip` and `HourlyTimelineView` (leaving `AllDayBannerView`'s horizontal `ScrollView` unobstructed).
  - Syncs `slideDirection` in `.onChange(of: viewModel.selectedDate)` so external jumps (Today button, header Month/Year pickers, search results) also use the matching direction.

## Edge Cases Handled

- **Same-day timestamp changes:** `slideDirection` normalizes to `startOfDay`, avoiding spurious transitions when time components differ on the same day.
- **Custom start of week (`firstWeekday`):** `weekStart(for:calendar:)` derives the week boundary from the active `Calendar`, matching `daysInWeek(containing:calendar:)`.
- **All-day event horizontal scrolling:** Keeping `.onHorizontalSwipe` on `HourlyTimelineView` preserves horizontal scrolling inside `AllDayBannerView` while still sliding `AllDayBannerView` during week or day navigation.
- **Mode-switch stability:** All transition containers live strictly inside `WeekTimelineView`, keeping `CalendarView`'s Year / Month / Week `.opacity` crossfade untouched.

## Verification

- Deterministic Swift Testing unit tests in `KalendarTests/CalendarHelperTests.swift` cover `CalendarDateHelper.slideDirection(from:to:calendar:)` and `CalendarDateHelper.weekStart(for:calendar:)` across same-day timestamps, adjacent days/weeks, year boundaries, and Sunday vs. Monday `firstWeekday`.
