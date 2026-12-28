---
name: diagnosing-bugs
description: >-
  Disciplined debugging loop for Kalendar bugs, layout glitches, date/timezone
  mismatches, and EventKit issues. Use when the user reports something broken,
  wrong, crashing, or behaving unexpectedly.
---

# Diagnosing Bugs (Kalendar)

Follow every phase in order. Do not jump straight to a speculative fix before reproducing the bug.

## Phase 1: Build a Tight Reproduction Loop

Construct the smallest reliable pass/fail check that goes **red** on this exact bug, in this order of preference:

1. **Deterministic Swift Testing unit test** in `KalendarTests/` with pinned `Calendar`, `TimeZone`, and `Date` fixtures (best for date grids, all-day/midnight filtering, `timelineLayout(for:)`, search, and reminder mapping).
2. **SwiftUI `#Preview` reproduction** using custom `CalendarEvent` fixtures in `CalendarViewModel(previewEvents: ...)` (best for `HourlyTimelineView`, `WeekTimelineView`, `CalendarGridView`, and sheet/navigation layout glitches).
3. **Minimal EventKit / Simulator repro** (best for `EKEventStoreChanged` refresh races, `resolveEKEvent` recurring occurrence lookups, or authorization transitions).

## Phase 2: Isolate & Hypothesize

- Shrink the failing input to the smallest case that still reproduces (e.g., 2 overlapping events, 1 midnight-crossing event, 1 recurring instance).
- Trace the symptom back to the **root cause**—never patch a View to hide bad data produced by `CalendarViewModel` or `CalendarService`.
- Check common Kalendar culprits first:
  - Inclusive vs. exclusive day boundaries (`< dayEnd` vs. `<= dayEnd`)
  - All-day events vs. timed events in `events(for:)`
  - Recurring event `id` (`"\(baseIdentifier)_\(occurrenceTimestamp)"`) and `resolveEKEvent` ±60s window
  - Missing `loadEventsForVisibleRange()` after state or store changes
  - `isPreviewMode` diverging from live `CalendarService` behavior

## Phase 3: Fix & Add a Regression Test

- Apply the smallest fix at the root cause.
- Keep the failing test from Phase 1 as a permanent regression test in `KalendarTests/` and verify it now passes.
- Run `verify-kalendar` to confirm the full build and test suite stay green.
