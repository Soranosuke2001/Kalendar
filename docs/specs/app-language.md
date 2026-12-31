# In-App Language Settings

## Overview

Users can switch Kalendar's display language directly inside **Settings → Language** without restarting the app. Both UI text and calendar dates (month names, weekday headers, and formatted dates) update immediately.

## Supported Languages

| Option (`AppLanguage`) | Stored Value | Behavior |
|---|---|---|
| **System** (default) | `"system"` | Follows the iPhone's preferred language (`Locale.autoupdatingCurrent`); falls back to English for unsupported languages. |
| **English** | `"en"` | Forces English UI copy and English date/weekday formatting (`Locale(identifier: "en")`). |
| **日本語** | `"ja"` | Forces Japanese UI copy and Japanese date/weekday formatting (`Locale(identifier: "ja")`). |

## Architecture

- **`AppLanguage` (`Kalendar/Models/AppSettings.swift`):**
  - `CaseIterable`, `Identifiable`, `Hashable` enum persisted in `UserDefaults` under `"settings.language"` (defaults to `.system`, reset in `AppSettings.resetToDefaults()`).
  - Exposes `locale`, `localizedTitle` (native names `English` / `日本語`, localized `System`), `resolvedLanguage(preferredLanguages:)`, and `configuredCalendar(from:)`.
- **Calendar & Date Formatting:**
  - `AppSettings.configuredCalendar(from:)` chains `weekStart.configuredCalendar(from:)` and `language.configuredCalendar(from:)`.
  - `CalendarViewModel.calendar` uses `settings.configuredCalendar(from: baseCalendar)` so Month, Week, Day, Search, and Agenda headers reflect the chosen language while preserving Start of Week and Time Format preferences.
  - `CalendarView` adapts its navigation header order for Japanese (`2026年 12月` / `2026年 12月 30日 (水)`).
- **String Catalog (`Kalendar/Localizable.xcstrings`):**
  - Uses Xcode's native String Catalog (`LOCALIZATION_PREFERS_STRING_CATALOGS = YES`) inside the file-system synchronized `Kalendar/` group—no `.xcodeproj` or `Info.plist` edits required.
  - Covers all user-facing screens: Calendar (Month/Week/Day/Agenda), Search, Add/Edit Event, Reminder & Recurrence pickers, Settings, Theme Settings, Calendar Filter, FAQ, Contact Support, and `CalendarServiceError` messages.
  - `#if DEBUG` Developer controls in `SettingsView` remain intentionally verbatim in English.
- **Live SwiftUI Switching:**
  - `.environment(\.locale, settings.language.locale)` is applied at `CalendarView`, its `.sheet` and `.popover` presentations, and `SettingsView` + its support sheets so changes take effect immediately across all open screens.

## Edge Cases & Limitations

- **Unsupported system language:** When set to `System` on an iPhone configured in an unsupported language (e.g., French), `Localizable.xcstrings` and `AppLanguage.resolvedLanguage(preferredLanguages:)` fall back to English (`en`).
- **System-owned dialogs:** iOS-owned prompts (such as the EventKit permission dialog and `MFMailComposeViewController`) follow iOS's system/per-app language setting rather than SwiftUI's `.locale` environment.
- **Adding future languages:** Add a new case to `AppLanguage` (and `resolvedLanguage`) and add the language's translations to `Kalendar/Localizable.xcstrings`.
