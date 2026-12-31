# Vertical Month Scrolling & Header Date Pickers

**Status:** Shipped (PR #9)

## Overview

Replaces the `<` / `>` chevron buttons in `CalendarView` with touch-first navigation across all display modes:

- **Month mode:** Continuous vertical touch scrolling between months (free scrolling with no paging snap) with a pinned weekday header (`SUN MON TUE ...`) and adjacent-month event pre-fetching.
- **Header Month & Year pickers:** Tapping the month label opens a 12-month selection menu; tapping the year label opens a scrollable year picker popover centered on the current year (±50 years). Both keep the existing plain bold header text style.
- **Day mode interactive horizontal paging:** Both the week strip (`weekStripPager`, stepping by week while preserving weekday offset) and the day timeline (`dayTimelinePager`, stepping by day with its all-day banner) use native horizontal paging `ScrollView`s that track touch motion 1:1 with adjacent-week event pre-fetching.
- **Smooth programmatic scrolling:** Jumping via **Today**, **Search**, or Month/Year selection smoothly scrolls the Month grid to the target month when within the loaded window.

## Architecture & Key Types

- **`CalendarDateHelper`** (`Kalendar/Models/CalendarDateHelper.swift`)
  - Pure date and header formatting helpers extracted from `CalendarViewModel`: `daysInMonthGrid(for:calendar:)`, `monthWindow(centeredOn:radius:calendar:)`, `weekStart(for:calendar:)`, `weekWindow(centeredOn:radius:calendar:)`, `dayWindow(centeredOn:radius:calendar:)`, `daysInWeek(containing:calendar:)`, `weekdaySymbols(calendar:)`, `headerMonthLabel(...)`, `headerDayLabel(...)`, and `headerYearLabel(...)`.
- **`CalendarViewModel`** (`Kalendar/ViewModels/CalendarViewModel.swift`)
  - `visibleDateRange`: In `.month` mode, expands to cover `[displayedMonth - 1, displayedMonth, displayedMonth + 1]`; in `.week` (Day) mode, expands to cover `[previousWeek, currentWeek, nextWeek]` so event dots and timelines are already populated while dragging horizontally.
  - Delegates `daysInMonthGrid(for:)`, `monthWindow(centeredOn:radius:)`, `weekStart(for:)`, `weekWindow(centeredOn:radius:)`, `dayWindow(centeredOn:radius:)`, `daysInWeek(containing:)`, `headerMonthLabel`, `headerDayLabel`, and `headerYearLabel` to `CalendarDateHelper`.
  - `setDisplayedMonth(_:)`: Normalizes any date to its month start and reloads events only when the month actually changes.
  - `goToPreviousDay()` / `goToNextDay()` / `selectWeek(startingAt:)`: Step `selectedDate` by `±1` day or jump to another week while preserving the current weekday offset via `selectDate(_:)`.
  - `selectMonth(_:)` / `selectYear(_:)`: Direct jump actions. In `.month` mode, updates `displayedMonth` without mutating `selectedDate`. In `.week` (Day view) mode, updates `selectedDate` (clamping days like Jan 31 to Feb 28 or Feb 29) and aligns `displayedMonth`.
  - Additional header helpers: `displayedMonthNumber`, `displayedYear`, `monthNames`, `selectableYears(radius:)`.
- **`CalendarGridView`** (`Kalendar/Views/CalendarGridView.swift`)
  - Pins `weekdayHeader` above a fixed-height (`316pt`) continuous `ScrollView(.vertical)` using `LazyVStack(spacing: 0)`, `.scrollTargetLayout()`, and `.scrollPosition(id: $scrolledMonth, anchor: .center)` without paging snap so users can rest midway between months.
  - Each month occupies the full viewport height (`316pt`, top-aligned) so landing on any 4-, 5-, or 6-week month shows only that month with no adjacent-month dates peeking in at the top or bottom, while keeping `AgendaListView` anchored below.
  - Renders only each month's own days (leading/trailing out-of-month slots are empty spacer cells) so dates, selection circles, and event dots are never duplicated across adjacent months.
  - Automatically recenters the sliding month window when scrolling within 4 months of either edge.
  - Uses `ScrollViewReader` with `anchor: .top` on programmatic jumps (`Today`, `Search`, and Month/Year pickers via `scrollToDisplayedMonthTrigger`) so upward and downward jumps land identically flush to the top.
- **`CalendarView`** (`Kalendar/Views/CalendarView.swift`)
  - Removes `chevron.left` and `chevron.right` buttons across all modes.
  - Renders `headerMonthLabel` as a `Menu` (12 months with checkmark on active month) and `headerYearLabel` as a `Button` opening `YearPickerPopoverView` (`.presentationCompactAdaptation(.popover)`), preserving the original `.title3.weight(.bold)` plain styling.
  - In Day (`.week`) mode, displays the selected date's full month, static day number, and year (`December 31, 2026` in English; `2026年 12月 31日` in Japanese) while keeping Month and Year tappable.
- **`WeekTimelineView`**
  - Uses two synchronized native horizontal paging `ScrollView`s (`.scrollTargetBehavior(.paging)` + `.scrollPosition(id:)` + `.containerRelativeFrame(.horizontal)`) backed by sliding windows (`weekWindow` ±12 weeks, `dayWindow` ±21 days) that recenter on `.idle` scroll phase.
  - Dragging `weekStripPager` tracks touch 1:1 across weeks and calls `selectWeek(startingAt:)` (preserving weekday offset); dragging `dayTimelinePager` tracks touch 1:1 across days (including each day's `AllDayBannerView` and `HourlyTimelineView`) and calls `selectDate(_:)`.
  - Programmatic jumps (day taps, Today, Month/Year pickers, Search) smoothly animate within the loaded window (respecting `accessibilityReduceMotion`) or recenter directly for distant jumps.

## Edge Cases Handled

- **Day clamping on month/year jumps in Day mode:** Jan 31 to February clamps to Feb 28 (or Feb 29 in leap years); Feb 29, 2028 to 2027 clamps to Feb 28, 2027.
- **Invalid month/year inputs:** Out-of-range values (`month < 1`, `month > 12`, `year < 1`) are safely ignored.
- **Cross-month & cross-year weeks in Day mode:** `headerMonthLabel`, `headerDayLabel`, and `headerYearLabel` always reflect the currently selected date (updating cleanly as the user taps days on either side of a month or year boundary).
- **Distant year jumps:** Jumping outside the ±24-month window recenters `anchorMonth` directly on the target month without broken scroll positions.
- **Custom themes:** Header labels preserve `theme.resolvedDateTextColor(isCurrentMonth: true)` with no added button chrome.

## Verification

- Unit tests in `KalendarTests/CalendarViewModelTests.swift` and `KalendarTests/CalendarHelperTests.swift` cover adjacent-month prefetching, `monthWindow` across year rollovers, `setDisplayedMonth`, `selectMonth`/`selectYear` with leap-year and end-of-month clamping, and header labels across Year, Month, and Day modes (including cross-month, cross-year, and Japanese locale formatting).
