# Calendar Theming Specification

Living spec for Kalendar's visual customization features.

## Current Behavior

### Entry Point (`SettingsView` -> `ThemeSettingsView`)
- Accessible from **Settings -> Appearance -> Calendar Theme** via a `NavigationLink` showing a compact summary of active custom colors (or `Default` when using automatic colors).
- Includes a live **Preview** card at the top of `ThemeSettingsView` reflecting date text color and today highlight color in real time.

### Date Text & Current-Day Highlight Colors
- **Date Text Color (`AppSettings.dateTextColor`):** `nil` (`Auto` / system `.primary`) by default, or user-selected via `ThemeColor.dateTextPresets` or `ColorPicker`.
  - Applied to Month grid day numbers (adjacent-month dates render at `40%` opacity), Week strip day numbers, and the `CalendarView` navigation header title.
  - Selected non-today day circles use automatic luminance-based foreground contrast (`ThemeColor.contrastingForegroundColor`).
- **Current Day Highlight (`AppSettings.todayHighlightColor`):** `nil` (`Auto` / system `.accentColor`) by default, or user-selected via `ThemeColor.todayHighlightPresets` or `ColorPicker`.
  - Applied to Today's cell or circle in `CalendarGridView` and `WeekTimelineView` (including Today's weekday label in `WeekTimelineView`, with `ThemeColor.contrastingForegroundColor` on selected Today circles), the "Today" pill in `AgendaListView`, and the current-time indicator in `HourlyTimelineView` (defaults to `.red` when Automatic).

### Persistence, Reset & Testability
- Owned by `AppSettings` (`Kalendar/Models/AppSettings.swift`).
- **Reset Theme** resets only theming preferences; **Reset to Defaults** in `SettingsView` also clears the theme.
- Covered by unit tests in `KalendarTests/CalendarThemeTests.swift`.
