# Year View

**Status:** Shipped (PR #17, vertical scrolling PR #21)

## Overview

Provides a **Year** view alongside **Month** and **Day** (week-strip + daily timeline) views, replacing the standalone Day view:

- **Top segmented control & Settings:** `CalendarDisplayMode` defines `.year`, `.month`, and `.week`, displayed as `Year | Month | Day` (`CalendarDisplayMode.displayName`, preserving `.week`'s `"Week"` raw value for `UserDefaults` compatibility). Year view is accessible from the top segmented control and selectable as the **Default Launch View** in `SettingsView` (default remains `.month`; any legacy `"Day"` preference falls back cleanly to `.month`).
- **Continuous vertical scrolling with inline year headers:** `YearCalendarView` renders a vertically scrolling list of years (Apple Calendar style, free scrolling with no forced page snap). Each year section displays an inline bold year header (accented with `todayHighlightColor` for the current year) and subtle divider above its 4×3 mini-month grid, sized to fit cleanly in the viewport.
- **Clean Apple Calendar visual language:** Each mini-month displays day numbers aligned to `settings.weekStart` with themed **Today** highlighting (filled circle using `todayHighlightColor`) and **holiday date coloring** (`holidayDateTextColor`), without event dots.
- **Tap month to open Month view:** Tapping any mini-month in any visible year switches to **Month** view for that exact month and year, selecting today if it is the current month or the 1st of that month otherwise.
- **Header & Today integration:** In Year mode, `CalendarView` hides the top `navigationHeader` so each year appears once. Tapping any inline year header opens `YearPickerPopoverView`, and picking a year or tapping **Today** smoothly scrolls to that year (or recenters the sliding window directly for distant jumps).
- **Directional mode transitions:** Switching between Year, Month, and Day (via the segmented control or tapping a mini-month in Year view) uses reversible focal zoom transitions for Year ↔ Month and Year ↔ Day and a 1:1 vertical week slide for Month ↔ Day, with an `.opacity` crossfade fallback (`0.14s`) when Reduce Motion is enabled (see [docs/specs/mode-zoom-transitions.md](./mode-zoom-transitions.md)).

## Architecture & Key Types

- **`CalendarDisplayMode`** (`Kalendar/Models/CalendarEvent.swift`)
  - Defines `.year`, `.month`, and `.week` (`displayName`: `"Year"`, `"Month"`, `"Day"`; standalone `DayTimelineView.swift` removed).
- **`CalendarDateHelper`** (`Kalendar/Models/CalendarDateHelper.swift`)
  - `yearWindow(centeredOn:radius:)`: Generates a contiguous sliding window of years clamped at year `>= 1`.
  - `monthsInYear(_:calendar:)`: Produces the 12 normalized month-start `Date`s for a given year.
  - `shortMonthLabel(for:calendar:)` / `wideMonthLabel(for:calendar:)`: Locale- and calendar-aware month names for mini-month headers and VoiceOver labels.
  - `headerMonthLabel` returns `""` and `headerYearLabel` returns `String(displayedYear)` in `.year` mode.
- **`CalendarViewModel`** (`Kalendar/ViewModels/CalendarViewModel.swift`)
  - Uses `displayedMonth` as the single source of truth for the displayed year (no duplicated year state).
  - `visibleDateRange` in `.year` mode fetches a 3-year window `[Jan 1 of max(1, displayedYear - 1), Jan 1 of displayedYear + 2)` (safely within EventKit's 4-year predicate cap) so holiday coloring is pre-loaded for adjacent years while scrolling.
  - `yearWindow(centeredOn:radius:)` & `isCurrentYear(_:referenceNow:)`: Support `YearCalendarView`'s sliding window and current-year header highlighting.
  - `setDisplayedYear(_:)`: Updates the active year and refreshes the 3-year event window.
  - `selectYear(_:)` / `jumpTo(month:year:)`: Updates the active year and increments `scrollToDisplayedMonthTrigger` so Year view realigns to the top of the selected year even if already partially scrolled within it.
  - `openMonthFromYear(_:referenceNow:)`: Switches to `.month`, sets `displayedMonth`, selects today (if current month) or the 1st of the month, and triggers Month grid alignment.
- **`YearCalendarView`** (`Kalendar/Views/YearCalendarView.swift`)
  - Renders a continuous vertical `ScrollView` (`LazyVStack(spacing: 0)`, `.scrollTargetLayout()`, `.scrollPosition(id: $scrolledYear, anchor: .center)`) over a sliding ±10-year window (`recenterEdgeThreshold = 3`, deferred until scroll `.idle` with a hard-edge fallback and guarded against year `1`).
  - Each year section renders a tappable inline year header (opening `YearPickerPopoverView`), divider, and 4×3 grid of `MiniMonthView` items (`MiniMonthDaysCanvas`), sized to the available viewport height (`max(geometry.size.height, 420)`).
  - Syncs `scrolledYear` back to `viewModel.setDisplayedYear(_:)` during user drags, ignores intermediate years during animated programmatic jumps, respects `accessibilityReduceMotion`, and recenters `anchorYear` for distant jumps.
  - Accepts an optional `onSelectMonth` callback passing the tapped month start and its frame in `CalendarModeCoordinateSpace.name` so `CalendarView` drives focal zoom transitions for both segmented-control and Year → Month taps.
- **`CalendarView`** (`Kalendar/Views/CalendarView.swift`)
  - Hides `navigationHeader` and renders `YearCalendarView(viewModel:onSelectMonth:)` directly when `displayMode == .year`, while keeping Month and Week views unchanged.
  - Shares `YearPickerPopoverView` with `YearCalendarView`.
  - Applies reversible focal zoom transitions for `Year` ↔ `Month`/`Week` switches (and Year → Month mini-month taps) and a 1:1 vertical week slide for `Month` ↔ `Week`, falling back to an `.opacity` crossfade under Reduce Motion (see [docs/specs/mode-zoom-transitions.md](./mode-zoom-transitions.md)).

## Edge Cases Handled

- **EventKit 4-year predicate cap:** The `.year` fetch window spans 3 years (`[displayedYear - 1, displayedYear + 2)`), safely below EventKit's 4-year predicate limit while pre-fetching holidays for adjacent years.
- **Year 1 lower bound:** Both `yearWindow(centeredOn:radius:)` and `.year` `visibleDateRange` clamp at year `>= 1`, and recentering skips the lower edge once year `1` is already at the start of the window.
- **Programmatic vs. interactive scrolling:** `programmaticTargetYear` suppresses intermediate year reloads during animated jumps and clears immediately if the user touches the scroll view (`onScrollPhaseChange`).
- **Mode switching alignment:** Switching between `.month` and `.year` via the segmented control preserves the currently displayed month/year; switching from `.week` to `.year` or `.month` aligns `displayedMonth` with `selectedDate`.
- **Legacy launch view fallback:** Existing users who previously saved `"Day"` as `defaultLaunchView` automatically fall back to `.month` via `CalendarDisplayMode(rawValue:) ?? .month`.
- **Leap years & week start:** Mini-month grids reuse `daysInMonthGrid(for:)`, automatically honoring `settings.weekStart` (System / Sunday / Monday) and Feb 29 in leap years.
- **Observation updates:** `CalendarViewModel.events(for:)` reads `events` so holiday highlights refresh immediately when EventKit finishes loading or calendar filters change.
- **Accessibility:** Each year header carries `.isHeader`; each mini-month is grouped as a single button labeled `"<Full Month> <Year>"` with hint `"Opens month view"`; crossfade duration shortens when `accessibilityReduceMotion` is enabled.

## Verification

- Deterministic Swift Testing unit tests in `KalendarTests/CalendarHelperTests.swift`, `KalendarTests/CalendarViewModelTests.swift`, and `KalendarTests/AppSettingsTests.swift` cover `yearWindow`, `monthsInYear`, month labels, `.year` header labels, 3-year adjacent holiday fetching and year-1 clamping, `isCurrentYear`, `setDisplayedYear`, `selectYear` scroll trigger increments, `goToPrevious`/`goToNext`, mode-switching alignment, `openMonthFromYear`, `.year` `defaultLaunchView` persistence, and legacy `"Day"` fallback to `.month`.
