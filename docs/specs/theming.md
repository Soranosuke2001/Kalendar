# Calendar Theming Specification

Living spec for Kalendar's visual customization features.

## Current Behavior

### Entry Point (`SettingsView` -> `ThemeSettingsView`)
- Accessible from **Settings -> Appearance -> Calendar Theme** via a `NavigationLink` showing `Default` when `CalendarTheme.isDefault` is true, or active custom color swatches beside `Custom` whenever any theme setting differs from defaults.
- Includes a live **Preview** card at the top of `ThemeSettingsView` reflecting date text color, holiday date color (including holiday calendar color sync), and today highlight color in real time.

### Date Text, Holiday Date & Current-Day Highlight Colors
- **Date Text Color (`AppSettings.dateTextColor`):** `nil` (`Auto` / system `.primary`) by default, or user-selected via `ThemeColor.dateTextPresets` or `ColorPicker`.
  - Applied to Month grid day numbers, Week strip day numbers, and the `CalendarView` navigation header pickers.
- **Holiday Date Color (`AppSettings.holidayDateTextColor`):** `nil` (`Default` / system `.red`) by default, or user-selected via `ThemeColor.holidayDateTextPresets` or `ColorPicker`.
  - Holidays are auto-detected from read-only or subscribed EventKit holiday calendars (`CalendarItem.detectHolidayCalendar`, matching localized holiday calendar titles such as "Holidays", "US Holidays", "Japanese Holidays", and "日本の祝日", while excluding writable personal calendars) and exposed via `CalendarEvent.isHoliday` and `CalendarViewModel.isHoliday(_:)`.
  - Applied to holiday day numbers in `CalendarGridView` (Month grid), `WeekTimelineView` (Week header strip), and the live `ThemePreviewCard` in `ThemeSettingsView`.
  - **Match Holiday Calendar Color (`AppSettings.syncHolidayCalendarColor`):** `true` by default. When enabled, holiday event indicators (Month/Week event dots, all-day banners, timeline blocks, agenda rows, search results) and the Holidays calendar swatch in `CalendarFilterView` adopt the active Holiday Date Color via `CalendarTheme.resolvedEventColor(for:)` and `CalendarTheme.resolvedCalendarColor(for:)`. When disabled, they keep their original EventKit calendar color.
  - **Precedence:** Selected day circles and Today highlight take precedence over the holiday date color. Disabling a holiday calendar in `CalendarFilterView` removes holiday coloring for its dates.
- **Current Day Highlight (`AppSettings.todayHighlightColor`):** `nil` (`Auto` / system `.accentColor`) by default, or user-selected via `ThemeColor.todayHighlightPresets` or `ColorPicker`.
  - Applied to Today's cell or circle in `CalendarGridView` and `WeekTimelineView` (including Today's weekday label in `WeekTimelineView`, with `ThemeColor.contrastingForegroundColor` on selected circles), non-today selected day circles (`resolvedSelectedDayCircleColor` / `resolvedSelectedDayTextColor` match Today's selected fill and contrasting text), the "Today" pill in `AgendaListView`, and the current-time indicator in `HourlyTimelineView` (defaults to `.red` when Automatic).
- **Shared Day Styling Helpers:** `CalendarTheme.dayForegroundColor(isSelected:isToday:isHoliday:isCurrentMonth:)` and `CalendarTheme.dayBackgroundColor(isSelected:isToday:)` centralize day cell styling across `CalendarGridView`, `WeekTimelineView`, and `ThemePreviewCard`.

### Persistence, Reset & Testability
- Owned by `AppSettings` (`Kalendar/Models/AppSettings.swift`).
- **Reset Theme** resets only theming preferences (including restoring Holiday Date Color to default red and Match Holiday Calendar Color to enabled); **Reset to Defaults** in `SettingsView` also clears the theme.
- Covered by unit tests in `KalendarTests/CalendarThemeTests.swift`, `KalendarTests/CalendarServiceAndModelTests.swift`, and `KalendarTests/CalendarViewModelTests.swift`.
