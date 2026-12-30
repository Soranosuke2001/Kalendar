# Year View

**Status:** In Progress

## Overview

Adds a clean, single-year **Year** view alongside **Month** and **Week** views (and removes the standalone **Day** view since **Week** already renders the selected day's hourly timeline):

- **Top segmented control & Settings:** `CalendarDisplayMode` is now `Year | Month | Week` (`.year`, `.month`, `.week`), making Year view accessible directly from the top segmented control and selectable as the **Default Launch View** in `SettingsView` (default remains `.month`; any legacy `"Day"` preference falls back cleanly to `.month`).
- **Single-year 3×4 mini-month grid:** `YearCalendarView` renders all 12 mini-months for the currently displayed year in a flexible 4×3 grid without multi-year vertical scrolling.
- **Clean Apple Calendar visual language:** Each mini-month displays day numbers aligned to `settings.weekStart` with themed **Today** highlighting (filled circle using `todayHighlightColor`) and **holiday date coloring** (`holidayDateTextColor`), without event dots.
- **Tap month to open Month view:** Tapping any mini-month switches to **Month** view for that month, selecting today if it is the current month or the 1st of that month otherwise.
- **Header & Today integration:** In Year mode, `CalendarView`'s navigation header displays only the tappable Year picker button (`YearPickerPopoverView`). Picking a year or tapping **Today** updates the displayed year immediately.
- **Simple crossfade transitions:** Switching between Year, Month, and Week (via the segmented control or tapping a mini-month in Year view) uses a simple `.opacity` crossfade (`0.2s` ease-in-out, `0.14s` when Reduce Motion is enabled).

## Architecture & Key Types

- **`CalendarDisplayMode`** (`Kalendar/Models/CalendarEvent.swift`)
  - Defines `.year`, `.month`, and `.week` (`Day` removed, along with `DayTimelineView.swift`).
- **`CalendarDateHelper`** (`Kalendar/Models/CalendarDateHelper.swift`)
  - `monthsInYear(_:calendar:)`: Produces the 12 normalized month-start `Date`s for a given year.
  - `shortMonthLabel(for:calendar:)` / `wideMonthLabel(for:calendar:)`: Locale- and calendar-aware month names for mini-month headers and VoiceOver labels.
  - `headerMonthLabel` returns `""` and `headerYearLabel` returns `String(displayedYear)` in `.year` mode.
- **`CalendarViewModel`** (`Kalendar/ViewModels/CalendarViewModel.swift`)
  - Uses `displayedMonth` as the single source of truth for the displayed year (no duplicated year state).
  - `visibleDateRange` in `.year` mode fetches the single displayed year `[Jan 1 of displayedYear, Jan 1 of displayedYear + 1)` (well within EventKit's 4-year predicate cap) so holiday coloring is loaded for all 12 months.
  - `setDisplayedYear(_:)`: Updates the active year and refreshes the 1-year event window.
  - `openMonthFromYear(_:referenceNow:)`: Switches to `.month`, sets `displayedMonth`, selects today (if current month) or the 1st of the month, and triggers Month grid alignment.
- **`YearCalendarView`** (`Kalendar/Views/YearCalendarView.swift`)
  - Renders the active `viewModel.displayedYear` in a 4×3 `VStack`/`HStack` of `MiniMonthView` items, drawing each mini-month's 7×6 day grid with a lightweight `Canvas` (`MiniMonthDaysCanvas`).
  - Accepts an optional `onSelectMonth` callback so `CalendarView` owns the single mode-switch animation for both segmented-control and Year → Month transitions.
- **`CalendarView`** (`Kalendar/Views/CalendarView.swift`)
  - Renders `YearCalendarView(viewModel:onSelectMonth:)` when `displayMode == .year` and hides `monthPickerButton` in `navigationHeader` for Year mode while keeping Month and Week views unchanged.
  - Applies a uniform `.opacity` crossfade (`modeSwitchAnimation`) across all display mode switches (`Year`, `Month`, `Week`) and Year → Month mini-month taps.

## Edge Cases Handled

- **EventKit 4-year predicate cap:** The `.year` fetch window spans 1 year (`displayedYear`), safely below EventKit's 4-year predicate limit.
- **Mode switching alignment:** Switching between `.month` and `.year` via the segmented control preserves the currently displayed month/year; switching from `.week` to `.year` or `.month` aligns `displayedMonth` with `selectedDate`.
- **Legacy launch view fallback:** Existing users who previously saved `"Day"` as `defaultLaunchView` automatically fall back to `.month` via `CalendarDisplayMode(rawValue:) ?? .month`.
- **Leap years & week start:** Mini-month grids reuse `daysInMonthGrid(for:)`, automatically honoring `settings.weekStart` (System / Sunday / Monday) and Feb 29 in leap years.
- **Observation updates:** `CalendarViewModel.events(for:)` reads `events` so holiday highlights refresh immediately when EventKit finishes loading or calendar filters change.
- **Accessibility:** Each mini-month is grouped as a single button labeled `"<Full Month> <Year>"` with hint `"Opens month view"`; crossfade duration shortens when `accessibilityReduceMotion` is enabled.

## Verification

- Deterministic Swift Testing unit tests in `KalendarTests/CalendarHelperTests.swift`, `KalendarTests/CalendarViewModelTests.swift`, and `KalendarTests/AppSettingsTests.swift` cover `monthsInYear`, month labels, `.year` header labels, single-year holiday fetching and year switching, `setDisplayedYear`, `selectYear`, `goToPrevious`/`goToNext`, mode-switching alignment, `openMonthFromYear`, `.year` `defaultLaunchView` persistence, and legacy `"Day"` fallback to `.month`.
