# Year View

**Status:** In Progress

## Overview

Adds an Apple Calendar–style **Year** view alongside the existing **Month**, **Week**, and **Day** views:

- **Top segmented control & Settings:** `CalendarDisplayMode` now includes `.year` (`Year | Month | Week | Day`), making Year view accessible directly from the top segmented control and selectable as the **Default Launch View** in `SettingsView` (default remains `.month`).
- **Continuous vertical scrolling across years:** `YearCalendarView` renders a 3×4 grid of all 12 mini-months per year in a vertically scrollable `LazyVStack` with automatic window recentering.
- **Clean Apple Calendar visual language:** Each mini-month displays day numbers aligned to `settings.weekStart` with themed **Today** highlighting (filled circle using `todayHighlightColor`) and **holiday date coloring** (`holidayDateTextColor`), without event dots.
- **Tap month to open Month view:** Tapping any mini-month switches to **Month** view for that month, selecting today if it is the current month or the 1st of that month otherwise.
- **Header & Today integration:** In Year mode, `CalendarView`'s navigation header displays only the tappable Year picker button (`YearPickerPopoverView`). Tapping **Today** or picking a year smoothly scrolls `YearCalendarView` to the target year.

## Architecture & Key Types

- **`CalendarDisplayMode`** (`Kalendar/Models/CalendarEvent.swift`)
  - Adds `case year = "Year"` before `.month`, `.week`, `.day`.
- **`CalendarDateHelper`** (`Kalendar/Models/CalendarDateHelper.swift`)
  - `yearWindow(centeredOn:radius:)`: Produces a contiguous list of years (default radius `10`, clamped at year `>= 1`).
  - `monthsInYear(_:calendar:)`: Produces the 12 normalized month-start `Date`s for a given year.
  - `shortMonthLabel(for:calendar:)` / `wideMonthLabel(for:calendar:)`: Locale- and calendar-aware month names for mini-month headers and VoiceOver labels.
  - `headerMonthLabel` returns `""` and `headerYearLabel` returns `String(displayedYear)` in `.year` mode.
- **`CalendarViewModel`** (`Kalendar/ViewModels/CalendarViewModel.swift`)
  - Uses `displayedMonth` as the single source of truth for the displayed year (no duplicated year state).
  - `visibleDateRange` in `.year` mode fetches a 3-year window `[displayedYear - 1, displayedYear, displayedYear + 1]` (staying within EventKit's 4-year predicate cap) so holiday coloring is already loaded while scrolling across adjacent years.
  - `setDisplayedYear(_:)`: Updates the active year during vertical scrolling and refreshes the 3-year event window.
  - `openMonthFromYear(_:referenceNow:)`: Switches to `.month`, sets `displayedMonth`, selects today (if current month) or the 1st of the month, and triggers Month grid scrolling.
  - `scrollToDisplayedYearTrigger`: Coordinates smooth programmatic scrolling on **Today**, header **Year Picker**, and **Search** jumps.
- **`YearCalendarView`** (`Kalendar/Views/YearCalendarView.swift`)
  - Uses `ScrollViewReader` + `.scrollPosition(id: $scrolledYear, anchor: .top)` + `programmaticTargetYear` so initial appearance lands flush at the top with no mid-animation scroll jump.
  - Renders each year with a bold year heading (tinted with `todayHighlightColor` for the current year), a divider, and a 3-column `LazyVGrid` of `MiniMonthView` tiles.
  - Each `MiniMonthView` uses a fixed 6-row grid height with lightweight `VStack`/`HStack` week rows so all 3 columns align cleanly across 4-, 5-, and 6-week months, and renders only in-month days.
- **`CalendarView`** (`Kalendar/Views/CalendarView.swift`)
  - Renders `YearCalendarView(viewModel:)` when `displayMode == .year` and hides `monthPickerButton` in `navigationHeader` for Year mode while keeping Month, Week, and Day views unchanged.
  - Animates switching between Year, Month, Week, and Day with `ZoomTransitionModifier` using a critically damped spring (`.spring(duration: 0.34, bounce: 0.0)`), opaque `Color(.systemBackground)` + `.compositingGroup()` layers, `.zIndex(Double(mode.zoomLevel))` (finer view always layered over coarser view), live direction evaluation on both insertion and removal, and focal-point anchoring (to the active month's cell in the 3×4 Year grid for Year ↔ Month transitions, upper-center for Month/Week/Day). Falls back to cross-fade (`.opacity`) when Reduce Motion is enabled.

## Edge Cases Handled

- **EventKit 4-year predicate cap:** The `.year` fetch window spans 3 years (`displayedYear - 1` through `displayedYear + 1`), safely below EventKit's 4-year predicate limit.
- **Mode switching alignment:** Switching from `.month` to `.year` preserves the currently scrolled year; switching from `.week` or `.day` to `.year` aligns `displayedYear` with `selectedDate`.
- **Leap years & week start:** Mini-month grids reuse `daysInMonthGrid(for:)`, automatically honoring `settings.weekStart` (System / Sunday / Monday) and Feb 29 in leap years.
- **Distant year jumps:** Selecting a year outside the loaded ±10-year window recenters `anchorYear` directly on the target year.
- **Accessibility:** Each mini-month is grouped as a single button labeled `"<Full Month> <Year>"` with hint `"Opens month view"`; view transitions honor `accessibilityReduceMotion`.

## Verification

- Deterministic Swift Testing unit tests in `KalendarTests/CalendarHelperTests.swift`, `KalendarTests/CalendarViewModelTests.swift`, and `KalendarTests/AppSettingsTests.swift` cover `yearWindow`, `monthsInYear`, month labels, `.year` header labels, 3-year holiday prefetching, `setDisplayedYear`, `selectYear`, `goToPrevious`/`goToNext`, mode-switching alignment, `openMonthFromYear`, zoom-in/zoom-out `modeTransitionDirection`, and `.year` `defaultLaunchView` persistence.
