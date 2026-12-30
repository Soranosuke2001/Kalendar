# Settings Specification

Living spec for Kalendar's Settings page. Update this file whenever new settings are designed or shipped.

## v1 (Shipped — PR #1)

### Entry Point & Toolbar Layout (`CalendarView`, updated PR #16, PR #18)
- `.topBarLeading`: **Settings** (`gearshape`) with `.sharedBackgroundVisibility(.hidden)`.
- `.topBarTrailing`: **Today** (optional, hidden by default), **Search** (`magnifyingglass`), and **Add** (`plus`) with `.sharedBackgroundVisibility(.hidden)`.
- `.bottomBar`: Removed (calendar visibility controls moved into Settings for more vertical calendar space).
- Opens `SettingsView` as a modal sheet.
- **Always enabled**, even when EventKit calendar access is denied or not yet granted.

### Included Preferences
1. **Appearance:** `System` / `Light` / `Dark`
   - Applied via `.preferredColorScheme(...)` on the root view and presented sheets.
   - Includes Dark Mode contrast adjustment for timeline event blocks and all-day pills.
2. **Calendars (Calendar Visibility, PR #18):** `NavigationLink` inside **Calendar Display** pushing `CalendarFilterView`
   - Displays a trailing summary via `CalendarServicing.calendarVisibilitySummary`: `"All"`, `"<enabled> of <total>"`, `"None"`, or `"Access Needed"` (row disabled when EventKit read access is denied/unavailable).
   - Inside `CalendarFilterView`, users can toggle individual calendars grouped by source or use **Hide All** / **Show All** in the trailing navigation bar.
   - Changes persist in `UserDefaults` via `CalendarService.disabledCalendarIdentifiers` and immediately refresh visible events across Month, Week, Day, and Search.
3. **Default Launch View:** `Month` / `Week` / `Day`
   - Applies on **next app launch only**; changing it does not switch the currently open view.
4. **Start of Week:** `System` / `Sunday` / `Monday`
   - Updates `Calendar.firstWeekday` live across `CalendarGridView`, `WeekTimelineView`, and `CalendarViewModel.visibleDateRange`, reloading visible events immediately.
5. **Time Format:** `System` / `12-Hour` / `24-Hour`
   - Applied to timeline hour labels, timeline event cards, agenda rows, search results, and `AddEventView` `DatePicker`s (via locale override when not `.system`).
6. **Show Today Button (added PR #16):** `Bool` (default: `false`)
   - Toggle in **Calendar Display** that shows or hides the **Today** button in the top-right header toolbar live.
7. **Default Reminder (New Events):** Any `EventReminderOption` (default: `.none`)
   - Pre-filled in `AddEventView` for new events only; never overrides an existing event when editing.
8. **Default Event Duration (New Events):** `30 minutes` / `1 hour` / `2 hours` (default: `1 hour`)
   - Pre-filled in `AddEventView` for new events only.

### Calendar Theme (Shipped, PR #6; updated PR #11, PR #14)
- **Calendar Theme** `NavigationLink` inside the **Appearance** section opens `ThemeSettingsView` and displays active custom color swatches (or `Default`).
- Covers date text color, holiday date color (defaulting to red, with optional holiday calendar color sync), and current-day highlight color. See [docs/specs/theming.md](./theming.md) for the full specification.

### Developer / Testing (`#if DEBUG`, Shipped, PR #3)
- **Use Sample Data** toggle (`AppSettings.useSampleData`) switches the active service to `MockCalendarService` with multi-month sandbox fixtures without touching live EventKit.
- **Reset Sample Data** action restores the baseline sample fixtures and calendar visibility.

### Persistence & Reset
- Stored locally in `UserDefaults` via `@Observable final class AppSettings` (`Kalendar/Models/AppSettings.swift`).
- Uses `AppSettings(inMemory: true)` in SwiftUI `#Preview` blocks and unit tests so they never mutate `UserDefaults.standard`.
- Includes a destructive **Reset to Defaults** button with a confirmation dialog that resets all `AppSettings` preferences, clears calendar theme customizations, and resets `useSampleData` in `DEBUG`. Calendar visibility (`CalendarService.disabledCalendarIdentifiers`) is intentionally left untouched on reset.

## Planned / Later for Settings
- **Theming & Visual Customization** *(date text color, holiday date color, and current-day highlight color; see [docs/specs/theming.md](./theming.md))*:
  - Custom app icon selector
  - Custom accent color / theme presets
- **Calendar & Event Defaults:**
  - Default calendar override for new events (when EventKit access is granted)
  - Custom default reminder time option *(events support custom reminders in `AddEventView`; Settings currently offers presets only)*
  - Default search window preference (`±6 Months`, `±1 Year`, `±2 Years`)
- **Localization, Account & Support:**
  - App language selector (override default language)
  - Social login + cloud backup option (settings and app data)
  - Support page with a form to submit bug reports and improvement tickets

