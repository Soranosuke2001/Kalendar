# Calendar Theming Specification

Living spec for Kalendar's visual customization and background theming features.

## v1 (Shipped, PR #6)

### Entry Point (`SettingsView` -> `ThemeSettingsView`)
- Accessible from **Settings -> Appearance -> Calendar Theme** via a `NavigationLink` showing a compact summary of the active background style (and color swatch or photo icon when customized).
- Includes a live **Preview** card at the top of `ThemeSettingsView` reflecting background, dim and blur, date text color, today highlight color, and translucent event surfaces in real time.

### Background Modes (`CalendarBackgroundStyle`)
1. **System (Default):** Uses `Color(.systemBackground)` and adapts automatically to System, Light, or Dark appearance.
2. **Color:** Solid custom background color selectable via curated preset swatches (`ThemeColor.backgroundPresets`) or native SwiftUI `ColorPicker`. Persisted in `UserDefaults` as RGBA `[Double]` components.
3. **Image:** Custom photo picked via native `PhotosUI` `PhotosPicker` (no `Info.plist` photo library permission changes required).
   - Downscaled to at most `2048px` on the longest edge and compressed as JPEG (`0.82` quality) off `MainActor` via `DiskThemeImageStorage.saveBackgroundImageDataAsync(_:)` under `Application Support/Kalendar/Theme/calendar-background.jpg`.
   - Includes **Dim Overlay** (`0%` to `70%`, default `25%`) and **Blur** (`0 pt` to `20 pt`, default `0 pt`) readability controls, plus a **Remove Photo** action.
   - `CalendarBackgroundView` caches the decoded `UIImage` in `@State` and re-decodes only when `theme.backgroundImageData` changes. If the stored image is missing or unreadable, it falls back to `Color(.systemBackground)`.

### Date Text, Holiday Date & Current-Day Highlight Colors
- **Date Text Color (`AppSettings.dateTextColor`):** `nil` (`Auto` / system `.primary`) by default, or user-selected via `ThemeColor.dateTextPresets` or `ColorPicker`.
  - Applied to Month grid day numbers (adjacent-month dates render at `40%` opacity), Week strip day numbers, and the `CalendarView` navigation header title.
  - Selected non-today day circles use automatic luminance-based foreground contrast (`ThemeColor.contrastingForegroundColor`).
- **Holiday Date Color (`AppSettings.holidayDateTextColor`):** `nil` (`Default` / system `.red`) by default, or user-selected via `ThemeColor.holidayDateTextPresets` or `ColorPicker`.
  - Holidays are auto-detected from read-only or subscribed EventKit holiday calendars (`CalendarItem.detectHolidayCalendar`, matching localized holiday calendar titles such as "Holidays", "US Holidays", "Japanese Holidays", and "日本の祝日", while excluding writable personal calendars) and exposed via `CalendarEvent.isHoliday` and `CalendarViewModel.isHoliday(_:)`.
  - Applied to holiday day numbers in `CalendarGridView` (Month grid), `WeekTimelineView` (Week header strip), and the live `ThemePreviewCard` in `ThemeSettingsView`.
  - **Match Holiday Calendar Color (`AppSettings.syncHolidayCalendarColor`):** `true` by default. When enabled, holiday event indicators (Month/Week event dots, all-day banners, timeline blocks, agenda rows, search results) and the Holidays calendar swatch in `CalendarFilterView` adopt the active Holiday Date Color via `CalendarTheme.resolvedEventColor(for:)` and `CalendarTheme.resolvedCalendarColor(for:)`. When disabled, they keep their original EventKit calendar color.
  - **Precedence:** Selected day circles and Today highlight take precedence over the holiday date color. Disabling a holiday calendar in `CalendarFilterView` removes holiday coloring for its dates.
- **Current Day Highlight (`AppSettings.todayHighlightColor`):** `nil` (`Auto` / system `.accentColor`) by default, or user-selected via `ThemeColor.todayHighlightPresets` or `ColorPicker`.
  - Applied to Today's cell or circle in `CalendarGridView` and `WeekTimelineView` (including Today's weekday label in `WeekTimelineView`, with `ThemeColor.contrastingForegroundColor` on selected Today circles), the "Today" pill in `AgendaListView`, and the current-time indicator in `HourlyTimelineView` (defaults to `.red` when Automatic).

### Cross-View Rendering & Translucent Surfaces
- `CalendarBackgroundView` renders behind `CalendarView` (`.ignoresSafeArea()`) across **Month**, **Week**, and **Day** views.
- When `CalendarTheme.hasCustomBackground` is `true`:
  - `AgendaListView` hides the default list background (`.scrollContentBackground(.hidden)`) and uses `.ultraThinMaterial` for the agenda header and rows.
  - `AllDayBannerView`, `TimelineEventBlock`, `CalendarView` navigation chevrons, and the `DEBUG` Sample Data banner layer `.ultraThinMaterial` for readability over photos and rich colors.

### Persistence, Reset & Testability
- Owned by `AppSettings` (`Kalendar/Models/AppSettings.swift`) with an injectable `ThemeImageStoring` seam (`DiskThemeImageStorage` in production, `InMemoryThemeImageStorage` when `AppSettings(inMemory: true)` for `#Preview` and unit tests).
- **Reset Theme** resets only theming preferences (including restoring Holiday Date Color to default red) and deletes the stored background image; **Reset to Defaults** in `SettingsView` also clears the theme and deletes the stored image.
- Covered by unit tests in `KalendarTests/CalendarThemeTests.swift`, `KalendarTests/CalendarServiceAndModelTests.swift`, and `KalendarTests/CalendarViewModelTests.swift`.
