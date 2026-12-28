---
name: tdd
description: >-
  Test-driven development with Swift Testing for Kalendar. Use when building
  features or fixing bugs test-first, writing unit tests in KalendarTests, or
  verifying date math, layout, search, and ViewModel logic.
---

# Test-Driven Development (Kalendar)

Use a strict **red -> green** loop with **Swift Testing** (`import Testing`, `@Test`, `#expect`) in `KalendarTests/`.

## Seams: Where Tests Live

Test behavior through public interfaces—never private helpers or SwiftUI view internals. High-value seams in Kalendar:

- **Models:** `EventReminderOption.from(alarms:eventStartDate:)`, `EventReminderOption.makeEKAlarm()`, `CalendarEvent` mapping.
- **ViewModel & pure logic:** `CalendarViewModel` initialized with `previewEvents` (or a protocol-backed fake service) for:
  - `daysInMonthGrid`, `daysInSelectedWeek`, `visibleDateRange`
  - `events(for:)`, `allDayEvents(for:)`, `eventColors(for:)`
  - `timelineLayout(for:)` (overlapping clusters, column assignment, midnight clamping, 15-min minimum height)
  - `groupedSearchResults(query:window:)`, navigation (`selectDate`, `goToPrevious`, `goToNext`, `goToToday`), and CRUD state updates.
- **Never hit live `EKEventStore` in unit tests.**

Before writing tests for a new area, state the seam(s) you plan to test and what each seam catches.

## Calendar Determinism Rules

- **Always inject** a fixed `Calendar` (with an explicit `TimeZone`, e.g., `TimeZone(identifier: "UTC")!` or `"America/Los_Angeles"` for DST tests) and a fixed `referenceDate`.
- **Never** rely on `Date.now` or `Calendar.current` inside test assertions.
- **Annotate test suites touching app types with `@MainActor`** (the `Kalendar` app target uses `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, while `KalendarTests` is nonisolated by default).
- Include boundary cases where relevant: month/year rollovers, leap days, DST spring-forward/fall-back, all-day events, zero-duration events, and events spanning midnight.

## Rules of the Loop

1. **Red before green:** Write one failing `@Test` first, run it, and confirm it fails for the expected reason.
2. **Vertical slices:** One test -> minimal production code to pass -> repeat. Never write a giant batch of tests up front.
3. **Avoid anti-patterns:**
   - No tautological assertions (expected values must be known-good literals, not recomputed with the same formula).
   - No implementation-coupled tests that break when internals are refactored without behavior changing.
4. **Refactor after green:** Clean up structure only after tests pass (or during `code-review`).

## Running Tests (macOS with Xcode)

```bash
xcodebuild test \
  -project Kalendar.xcodeproj \
  -scheme Kalendar \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:KalendarTests
```

*(If `iPhone 16` is unavailable on the host, pick an available iOS Simulator from `xcrun simctl list devices available`.)*

## Finishing Up: Commit, Push, and Open a PR

When `/tdd` is invoked as a standalone task (not already wrapped by `build-feature`):

1. Before committing on an existing branch, check its PR status (`gh pr view --json state` or `git fetch origin`); if the PR is already merged or closed, pull the latest `main` and cut a new branch instead.
2. If currently on `main`, create and switch to a descriptive branch (e.g., `test/<topic>`).
3. Stage and commit the changes with a clear, concise commit message.
4. Push the branch to `origin` (`git push -u origin <branch>`).
5. Open a pull request against `main` using `gh pr create` with a clear title, summary of tested seams, and verification notes.

