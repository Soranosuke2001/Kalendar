---
name: code-review
description: >-
  Two-axis code review of local changes in Kalendar against AGENTS.md standards
  and the intended feature/fix behavior. Use before committing or opening a PR.
---

# Code Review (Kalendar)

Review the current diff (`git diff` + untracked files via `git ls-files --others --exclude-standard`) along two separate axes: **Standards** and **Intent/Spec**.

## Axis 1: Kalendar Standards & Guardrails

Check every changed file against `AGENTS.md` and `swift-swiftui-best-practices`:

1. **Architecture & boundaries**
   - Follows `Kalendar/` MVVM layout (`Models`, `Views`, `ViewModels`, `Services`).
   - Zero `EKEventStore` imports or instantiations in Views (all access goes through `CalendarService`).
   - Uses `EKAlarm` for reminders, never `UserNotifications`.
   - Zero third-party dependencies added without explicit approval.
2. **Project guardrails**
   - `Info.plist` and `Kalendar.xcodeproj/` are untouched unless explicitly approved.
   - All modified or added SwiftUI Views keep `#Preview` blocks compiling with `CalendarViewModel(previewEvents: ...)`.
3. **Swift & Calendar correctness**
   - Date math uses `Calendar` APIs (no hardcoded `86_400` day math).
   - Edge cases handled: all-day events, midnight-spanning events, recurring `EKSpan`, empty/denied EventKit access, read-only calendars.
   - No force-unwraps (`!`), retain cycles in closures, or off-main UI mutations.
4. **UI chrome & mode transitions**
   - Flag any `displayMode`-conditional insertion/removal of headers, dividers, or sibling views outside `CalendarView`'s `activeModeContent` `ZStack` as **Must fix** (it breaks the in-place `.opacity` crossfade and causes layout jumps).
   - Inspect parent (`CalendarView`) and child mode views (`YearCalendarView`, `CalendarGridView`, `WeekTimelineView`) together to catch duplicated headers, dividers, or pickers.
5. **Tests**
   - Pure logic / ViewModel changes have deterministic Swift Testing coverage (fixed `Calendar`, `TimeZone`, `referenceDate`).

## Axis 2: Intent / Spec Adherence

- Compare the diff against the user's request, `docs/specs/<feature>.md` (if one exists), or the agreed `grill-me` / `architect` summary.
- Check that documentation is synced with the change: `docs/specs/<feature>.md` matches the final implementation, `docs/ROADMAP.md` has no stale shipped/backlog duplicates, and `AGENTS.md` / `README.md` are updated if architecture or conventions changed.
- Flag missing requirements, unintended scope creep, or dead code left behind.
- If no spec was provided, review against the commit messages or ask the user what the change is intended to accomplish.

## Output Format

Group findings by severity:
- **Must fix** (bugs, guardrail violations, broken previews/tests)
- **Should improve** (clarity, edge cases, testability)
- **Looks good** (brief confirmation of verified guardrails)

Cite exact file paths and line numbers for every finding.
