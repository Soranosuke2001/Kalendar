# Mode Zoom Transitions

**Status:** In Progress

## Overview

Replaces the uniform `.opacity` crossfade between **Year**, **Month**, and **Day** views with directional, focal-anchored zoom transitions that reverse symmetrically when navigating back:

- **Hierarchy & direction:** `Year (0) → Month (1) → Day (2)` zooms **in**; `Day → Month → Year` zooms **out** using the exact reverse geometry.
- **Year ↔ Month:**
  - **Year → Month:** Zooms into the tapped (or currently displayed) month cell in the 4×3 Year grid. The Year grid scales up around that month's focal anchor while fading out, and the Month view expands from that cell to fill the screen.
  - **Month → Year:** Exact reverse — the Month view shrinks back into its cell in the 4×3 Year grid while the Year grid zooms out from that month cell back to `1.0`.
- **Month ↔ Day:**
  - **Month → Day:** Anchors on the week row containing `selectedDate` in the displayed month grid. The Month view scales up around that week row and lifts it vertically to the top week-strip slot while fading out, and the Day view (`WeekTimelineView`) expands from that week row into the top week strip and hourly timeline.
  - **Day → Month:** Exact reverse — the Day view's week strip scales down and descends into `selectedDate`'s week row inside the Month grid while the Month view zooms out from that week row into the full grid and agenda.
- **Direct Year ↔ Day:** Switching directly between Year and Day via the segmented control zooms directly in or out around the active month cell in the Year grid without an intermediate Month step.
- **Triggers:** Triggered by the top `Year | Month | Day` segmented control and by tapping a mini-month in `YearCalendarView`. Single-tapping a date in `CalendarGridView` continues to select that date for the Agenda list.
- **Pacing & Accessibility:** Uses a crisp critically damped spring (`.spring(duration: 0.32, bounce: 0.0)`). When `accessibilityReduceMotion` is enabled, all mode transitions fall back to a pure `.opacity` crossfade (`0.14s` ease-in-out) with no scaling or vertical travel.

## Architecture & Key Types

- **`CalendarDisplayMode.hierarchyDepth`** (`Kalendar/Models/CalendarEvent.swift`)
  - Defines numeric depth (`year = 0`, `month = 1`, `week = 2`) used for zoom direction and deterministic `zIndex` layering (the deeper view always renders above the shallower view during transitions).
- **`CalendarDateHelper.monthWeekRow(for:in:calendar:)`** (`Kalendar/Models/CalendarDateHelper.swift`)
  - Returns the 0-based visible week row index (`0...5`) of a date within `daysInMonthGrid(for:calendar:)`, matching only `isCurrentMonth == true` cells (padding days outside the month return `nil`) and honoring `settings.weekStart`.
- **`CalendarModeTransition`** (`Kalendar/Models/CalendarModeTransition.swift`)
  - `CalendarModeCoordinateSpace`: Shared named coordinate space (`"calendarModeContainer"`) for measuring tapped mini-month frames relative to `CalendarView`'s mode container.
  - `CalendarZoomDirection` (`.zoomIn`, `.zoomOut`), `CalendarTransitionStyle` (`.yearGridZoom`, `.monthWeekZoom`), `CalendarLayerRole` (`.outgoing`, `.incoming`), `CalendarNormalizedRect`, and `CalendarLayerTransform`.
  - `CalendarModeTransitionSpec`: Pure, deterministic resolver computing direction, style, fixed-point Year grid anchor (`fixedPointAnchor(forCellCenter:miniScale:)` so the Month view stays locked to the expanding mini-month cell across the entire spring curve), `weekRowIndex`, and start/end `CalendarLayerTransform` for both outgoing and incoming layers.
- **`CalendarViewModel` mode-parameterized header helpers** (`Kalendar/ViewModels/CalendarViewModel.swift`)
  - `activeHeaderDate(for:)`, `displayedMonthNumber(for:)`, `displayedYear(for:)`, `headerMonthLabel(for:)`, `headerDayLabel(for:)`, and `headerYearLabel(for:)` keep outgoing Month/Day headers displaying their own mode's date text throughout the transition even after `viewModel.displayMode` has switched.
- **`CalendarView`** (`Kalendar/Views/CalendarView.swift`)
  - Uses three stable conditional slots (`.year`, `.month`, `.week`) inside a `.clipped()` `GeometryReader` + `ZStack` so the outgoing view preserves its exact structural identity and scroll position during the zoom instead of being recreated.
  - Commits the start frame in a non-animated transaction, triggers `withAnimation(modeSwitchAnimation, completionCriteria: .removed)` on the next main run-loop turn, and cleans up the outgoing slot via a transition `UUID` guard so rapid mid-flight mode changes never leave stale layers.
- **Scroll-handler guards** (`YearCalendarView.swift`, `CalendarGridView.swift`, `WeekTimelineView.swift`)
  - Each mode view guards its `.onChange` and `.onScrollPhaseChange` handlers on `viewModel.displayMode == <own mode>` so outgoing layers stay frozen while animating out.
  - `YearCalendarView` reports the tapped mini-month's `CGRect` in `CalendarModeCoordinateSpace.name` on tap (zero per-frame geometry overhead while scrolling).

## Edge Cases Handled

- **Scrolled Year view tap:** Tapping any mini-month (including in a partially scrolled adjacent year) captures its exact screen frame in the mode container coordinate space and anchors the zoom directly on the tapped cell.
- **Selected date outside scrolled Month view:** If the user scrolls `CalendarGridView` away from `selectedDate`'s month and taps Day, `monthWeekRow(for:in:calendar:)` returns `nil` and falls back cleanly to row `0` (`offsetY == 0`).
- **Day → Month / Day → Year alignment:** Uses `selectedDate`'s month as the reference month when resolving the zoom anchor, matching `CalendarViewModel.displayMode`'s alignment of `displayedMonth` to `selectedDate`.
- **Rapid consecutive switches:** Every transition carries a unique `UUID`; starting a new transition mid-flight cleanly supersedes the previous one and ignores stale completion callbacks.
- **Header & popover stability:** Outgoing `.month`/`.week` layers bind headers to their own mode and scope `YearPickerPopoverView` presentation to `viewModel.displayMode == mode`, preventing blanked headers or competing popovers.
- **Reduce Motion:** Respects `accessibilityReduceMotion` by disabling scale and vertical offset transforms in favor of a `0.14s` opacity crossfade.

## Verification

- Deterministic `@MainActor` Swift Testing unit tests in `KalendarTests/CalendarModeTransitionTests.swift` verify hierarchy ordering, direction/style resolution for all 6 mode pairs, `monthWeekRow` across Sunday- and Monday-first calendars (including padding day exclusion), Year grid anchor progression, exact forward/reverse transform symmetry for Year ↔ Month and Month ↔ Day, out-of-month fallback, direct Year ↔ Day anchoring, measured `CalendarNormalizedRect` overrides, Reduce Motion fallback, and mode-parameterized header stability.
