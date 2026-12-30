---
name: swift-swiftui-best-practices
description: >-
  Swift, SwiftUI, and EventKit best practices for Kalendar. Use when reading,
  writing, or refactoring any .swift file in this repository.
---

# Swift, SwiftUI & EventKit Best Practices (Kalendar)

Follow these rules whenever editing `.swift` files under `Kalendar/`:

| Rule | Standard for Kalendar |
|------|------------------------|
| **Apple frameworks only** | Use SwiftUI, Observation, Foundation, and EventKit. Never add third-party dependencies unless explicitly approved. |
| **EventKit boundary** | All `EKEventStore` access lives in `Kalendar/Services/CalendarService.swift`. Views must never import or instantiate `EKEventStore`. |
| **Native reminders** | Use `EKAlarm` (via `EventReminderOption`) for reminders—never `UserNotifications`. |
| **Calendar date math** | Always use the injected `Calendar` (`startOfDay`, `dateInterval`, `date(byAdding:)`, `isDate(_:inSameDayAs:)`). Never add `86_400` seconds for a day or assume 24-hour days (DST breaks this). |
| **All-day & midnight spans** | Handle `isAllDay`, zero-duration (`startDate == endDate`), and midnight-crossing events explicitly when filtering or laying out timelines. |
| **Recurring events (`EKSpan`)** | Resolve the exact occurrence before editing/deleting (`resolveEKEvent`) and respect `EKSpan` (`.thisEvent` vs. `.futureEvents`). |
| **Read-only calendars** | Guard write UI and mutations with `allowsContentModifications` / `writableCalendars` and check `hasReadAccess` before reading or writing. |
| **State ownership (`@Observable`)** | Keep a single owner for mutable state. Route `EKEventStoreChanged` callbacks back onto `@MainActor` with `[weak self]` to avoid retain cycles or off-main UI mutations. |
| **Make illegal states unrepresentable** | Prefer `enum` with associated values or `CaseIterable` enums (like `CalendarDisplayMode`, `EventReminderOption`) over bags of optional booleans/strings. Avoid force-unwraps (`!`) and force-casts (`as!`). |
| **Stable mode-switch container** | Never conditionally insert or remove sibling views (headers, dividers, toolbars) outside `CalendarView`'s `activeModeContent` `ZStack` based on `displayMode`. Keep mode-specific chrome inside each `ZStack` branch so Year ↔ Month ↔ Week stays a pure in-place `.opacity` crossfade without vertical frame jumps or `GeometryReader` reflow. |
| **Single header ownership** | Before adding or changing headers, dividers, or date pickers inside a mode view (`YearCalendarView`, `CalendarGridView`, `WeekTimelineView`), inspect `CalendarView` in the same step so labels and controls are never duplicated across parent and child views. |
| **Keep `#Preview` compiling** | Every SwiftUI view must keep `#Preview` compiling using `CalendarViewModel(previewEvents: ...)` so previews never touch live EventKit. |
| **Project files untouched** | Do not edit `Info.plist` or `.xcodeproj` settings without asking first. Adding/removing `.swift` files under `Kalendar/` works automatically via Xcode's synchronized group. |
