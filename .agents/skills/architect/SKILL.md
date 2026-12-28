---
name: architect
description: >-
  Sketch types, protocols, state ownership, and MVVM module boundaries before
  writing code in Kalendar. Use before non-trivial changes that cross file
  boundaries or when refactoring growing files like CalendarViewModel.
---

# Architect (Kalendar)

Before writing code that crosses a file or module boundary, trace every part of `Kalendar/` the change touches and settle the design first.

## Process

1. **Trace the touchpoints**
   - Identify which folders are involved: `Models`, `Views`, `ViewModels`, `Services`.
   - Note any interaction with `EKEventStore`, `UserDefaults`, `#Preview`, or `CalendarViewModel`.

2. **Sketch two distinct shapes**
   - Propose two concrete designs (types, signatures, state ownership, and file placement).
   - Compare them on:
     - **Single owner of state:** no duplicated flags or out-of-sync copies.
     - **Deep modules & clean seams:** hide complexity behind a small interface that is easy to unit-test without live EventKit.
     - **Minimal caller knowledge:** Views should stay thin and declarative; pure date/layout logic should be testable without SwiftUI or `EKEventStore`.
     - **Deletion test:** avoid one-caller wrappers that scatter logic without hiding complexity.

3. **Check Kalendar guardrails**
   - Apple frameworks only (SwiftUI + EventKit); no third-party packages.
   - All `EKEventStore` access stays inside `CalendarService`.
   - Adding/removing Swift files under `Kalendar/` requires **no** `.xcodeproj` edits (file-system synchronized group).
   - Never plan changes to `Info.plist` or `.xcodeproj` settings without flagging them for explicit approval.

4. **Pick one shape and proceed**
   - Recommend the cleaner shape, state the trade-off in 2–3 lines, and confirm before implementing (or proceed directly if invoked inside `build-feature` with no major trade-offs).
