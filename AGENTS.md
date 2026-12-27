# Kalendar Project Rules

## Architecture
- Use MVVM with the existing folder layout under `Kalendar/`: `Models`, `Views`, `ViewModels`, and `Services`.
- Use Apple frameworks only (SwiftUI + EventKit). Do not add third-party packages unless explicitly approved.

## Conventions
- Always go through `CalendarService` for `EKEventStore` access; never instantiate or access `EKEventStore` directly from a View.
- Use EventKit's `EKAlarm` for event reminders rather than `UserNotifications`, so alerts sync natively with Apple Calendar.

## Guardrails
- Do not modify `Info.plist` or `.xcodeproj` settings without asking first. (`Kalendar/` uses Xcode's file-system synchronized group, so adding/removing Swift files does not require editing `project.pbxproj`.)
- Always keep SwiftUI `#Preview` blocks compiling (use `CalendarViewModel(previewEvents: ...)` so previews do not rely on live EventKit access).
