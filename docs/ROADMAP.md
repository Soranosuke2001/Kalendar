# Kalendar Roadmap

Bilingual (English & Japanese) iOS calendar app built with SwiftUI and EventKit—fast, private, ad-free, and synced natively with Apple Calendar with zero backend overhead. Keep this file concise and update it in the same PR when a milestone ships.

**Commercial Goal:** Launch Kalendar 1.0 on the App Store (JP + EN), validate initial revenue ($100–$500/month), and build a reusable foundation for future indie apps.

## Shipped
- [x] Year, Month, and Week/Day views with dynamic EventKit fetching (`YearCalendarView`, `CalendarGridView`, `WeekTimelineView`, `HourlyTimelineView`, `AgendaListView`)
- [x] Create, edit, and delete events with native `EKAlarm` reminders and recurring `EKSpan` support
- [x] Event search with configurable date windows (`EventSearchView`)
- [x] Calendar source filtering persisted in `UserDefaults` (`CalendarFilterView`)
- [x] Repo-specific agent skills under `.agents/skills/`
- [x] **Settings v1** (PR #1, spec: [docs/specs/settings.md](./specs/settings.md)): Appearance (System / Light / Dark), default launch view, start of week, 12h/24h time format, default reminder & duration, and updated toolbar layout
- [x] **Sample Dummy Data Mode & `CalendarServicing` seam** (PR #3): `DEBUG` toggle + Reset Sample Data in Settings, rich multi-month sandbox fixtures, and initial `KalendarTests` unit tests
- [x] **Custom Reminder Time & Custom Event Recurrence** (PR #4, spec: [docs/specs/custom-reminder-and-recurrence.md](./specs/custom-reminder-and-recurrence.md)): Custom relative `EKAlarm` offsets (`minutes`/`hours`/`days`/`weeks`), recurrence presets + custom `EKRecurrenceRule` (interval, weekly weekdays, end Never/On Date/After N times), and preservation of unsupported Apple Calendar rules
- [x] **Expanded Unit Test Suite** (PR #5): Deterministic `@MainActor` Swift Testing coverage across `AppSettings`, `CalendarViewModel`, `CalendarService`/`MockCalendarService`, `EventReminder`, and `EventRecurrence`
- [x] **Calendar Theming** (PR #6, updated PR #14, spec: [docs/specs/theming.md](./specs/theming.md)): Custom date text color and current-day highlight color
- [x] **Shared Xcode Scheme & Test Plan** (PR #7): Shared `Kalendar.xcscheme` and `Kalendar.xctestplan` running `KalendarTests` on a single simulator without parallel simulator cloning
- [x] **Vertical Month Scrolling & Header Date Pickers** (PR #9, spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Continuous vertical month scrolling with pinned weekday header, adjacent-month prefetching, tappable Month/Year header pickers, smooth Today/Search scrolling, and horizontal swipe in Week/Day timeline view
- [x] **Custom Holiday Date Color** (PR #11, spec: [docs/specs/theming.md](./specs/theming.md)): Auto-detect EventKit holiday calendars and customize holiday date text color (default red) with presets, `ColorPicker`, live theme preview, optional holiday calendar color sync, and Year/Month/Week support
- [x] **Calendar Reliability, Concurrency & Performance Fixes** (PR #12): Read-only event details in `AddEventView`, recurring event delete `EKSpan` confirmation, day-indexed event lookup, debounced search, and `@MainActor` isolation fixes
- [x] **ViewModel Helper Split & Shared View/Service Deduplication** (PR #13): Extracted `CalendarDateHelper`, `TimelineLayoutEngine`, `CalendarActiveSheet`, `CalendarServicing` default implementations, shared `EventRowView`, and `.onHorizontalSwipe` modifier
- [x] **Header Toolbar Customization & Today Toggle** (PR #16, spec: [docs/specs/settings.md](./specs/settings.md)): Customized header toolbar layout, removed Liquid Glass border, and added Today button toggle in Settings
- [x] **Move Calendar Visibility into Settings** (PR #18, spec: [docs/specs/settings.md](./specs/settings.md)): Removed the bottom toolbar footer from `CalendarView` and moved `CalendarFilterView` into `SettingsView` as a pushed `NavigationLink` with a live visibility summary (`All`, `X of Y`, `None`, or `Access Needed`)
- [x] **Customer Support in Settings** (PR #19, spec: [docs/specs/customer-support.md](./specs/customer-support.md)): New Customer Support section in `SettingsView` with an expandable 5-question FAQ modal (`SupportFAQView`) and Contact Support form (`SupportFormView`) with topic dropdown, details box, `PhotosPicker` image attachments, and `MessageUI` mail composer + fallback alert
- [x] **Year View & Vertical Scrolling** (PR #17, PR #21, spec: [docs/specs/year-view.md](./specs/year-view.md)): Continuous vertically scrolling 3×4 mini-month grid with tappable inline year headers, sliding year window, 3-year adjacent holiday pre-fetching, themed Today highlight, tap-to-open Month view, and removal of redundant standalone Day view
- [x] **MainActor Isolation & Test Fixes** (PR #23): Fixed `SupportConfiguration` actor isolation warnings and `CalendarViewModelTests` DST helper call
- [x] **In-App Language Settings** (PR #20, spec: [docs/specs/app-language.md](./specs/app-language.md)): In-app language switcher (`System`, `English`, `日本語`) in `SettingsView` backed by `Localizable.xcstrings`, live SwiftUI `.locale` environment switching, and localized calendar/date formatting across all user-facing screens
- [x] **Day View Header & Interactive Horizontal Paging** (PR #25, spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Display the selected date's full month, day, and year in Day view while keeping Month and Year tappable, with touch-tracking horizontal paging on the week strip and day timeline backed by adjacent-week pre-fetching
- [x] **UI Polish — Custom Theme Badge, Selected Date Highlight & Blue Submission Buttons** (PR #26, spec: [docs/specs/theming.md](./specs/theming.md)): Show `Custom` in Settings when the calendar theme is customized, style selected non-today dates with the same highlight circle/contrast color as selected Today, and use prominent blue-tinted buttons for primary submission actions
- [x] **Smooth Day View Timeline Transitions** (PR #29, spec: [docs/specs/vertical-scroll-and-date-pickers.md](./specs/vertical-scroll-and-date-pickers.md)): Smooth directional crossfade + subtle slide across day switches (respecting Reduce Motion) while preserving vertical time-of-day scroll offset
- [x] **Mode Zoom Transitions** (PR #27, spec: [docs/specs/mode-zoom-transitions.md](./specs/mode-zoom-transitions.md)): Directional, reversible focal zoom transitions across Year ↔ Month and Year ↔ Day, and 1:1 vertical week-slide for Month ↔ Day, with Reduce Motion opacity fallback

## In Progress
- [ ] **Remove login gate from Contact Support** (spec: [docs/specs/customer-support.md](./specs/customer-support.md)): Open `SupportFormView` directly without requiring sign-in and remove `AppSettings.isUserLoggedIn` and the `DEBUG` "Simulate Logged In" toggle

## Phase 1: Kalendar 1.0 Release Blockers & Core Differentiators

### Release Blockers
- [ ] **Fix Bundle Identifier before App Store Connect**: Replace `pprogect.Kalendar` in `project.pbxproj` with a permanent reverse-DNS bundle ID before registering the app in App Store Connect
- [ ] **Decide iPhone-only vs. iPad for 1.0**: `TARGETED_DEVICE_FAMILY` is currently `"1,2"` (iPhone + iPad)—either verify iPad layout and screenshots or switch to `"1"` (iPhone-only) for 1.0
- [ ] **Lower iOS deployment target**: Drop `IPHONEOS_DEPLOYMENT_TARGET` from `26.5` (e.g., to iOS 17/18) and guard iOS 26-only modifiers (`.sharedBackgroundVisibility(.hidden)`) with `#available`
- [ ] **Replace placeholder support email**: Replace `"support@kalendar.app"` in `SupportConfiguration.recipientEmail` with a dedicated production support alias before App Store submission
- [ ] **Localize calendar permission prompt (`ja`)**: Add `InfoPlist.xcstrings` to localize `NSCalendarsFullAccessUsageDescription` for Japanese users
- [ ] **Privacy Policy & Support URLs**: Publish simple Privacy Policy (zero data collection, EventKit-only) and Support pages (e.g., on GitHub Pages) required by App Store Connect

### High-Impact Launch Features
- [ ] **Richer Month view cells**: Display compact color-coded event titles and multi-day bars instead of dots only
- [ ] **Home Screen & Lock Screen widgets (`WidgetKit`)**: Small (Today / Next Event), Medium (Upcoming Agenda), and Large (Themed Month Grid)
- [ ] **Japan market calendar polish**: Optional Saturday blue / Sunday red date styling and optional Rokuyo (六曜) display

## Phase 2: Monetization & App Store Launch
- [ ] **Finalize pricing & monetization model (TBD)**: Decide between paid upfront, free full-app trial with single one-time unlock, or freemium (no forced subscriptions)
- [ ] **Implement StoreKit 2 purchase flow** *(if using IAP/unlock)*: Products, entitlement checks, and Restore Purchases
- [ ] **In-app App Store review prompt**: Gently trigger `requestReview` after meaningful usage (e.g., 3+ created events or 5+ active days)
- [ ] **App Store Connect & ASO launch prep**: Enroll in Apple Small Business Program (15% commission), prepare native `en-US` and `ja` titles, subtitles, keywords, and value-first screenshots, and submit Kalendar 1.0

## Phase 3: Post-1.0 Growth & Retention Updates
- [ ] **Organic JP + EN launch & conversion tracking**: Publish launch posts (note.com / Zenn / X `#個人開発` in JP; Reddit / Product Hunt / X in EN) and iterate on screenshots/keywords using App Store Connect funnel metrics
- [ ] **Timeline interactions**: Tap an empty hour slot to quick-add; drag events to reschedule
- [ ] **Custom app icon selector**: Let users pick alternate icons from Settings
- [ ] **Quick-add events via speech-to-text & natural-language parsing**
- [ ] **Siri integration (`AppIntents` / Shortcuts)**
- [ ] **Location search & autocomplete**: Native `MapKit` (`MKLocalSearchCompleter`) location suggestions in `AddEventView`

## Future Backlog (Lower Priority)
- [ ] Edit existing calendars (change name and color)
- [ ] Custom date range picker in event search
- [ ] Horizontal touch scroll between months *(maybe)*

> **Intentionally Deferred:** Social login and custom cloud backup are removed from the active roadmap—EventKit already syncs with iCloud, Google, and Exchange at $0 server cost.

## Post-Launch Decision Gate (Month 3+)
- **Strong traction ($200+/mo & growing):** Continue investing in Kalendar (iPad layout, templates, advanced widgets).
- **Modest plateau ($30–$150/mo):** Keep Kalendar live as low-maintenance passive income and reuse its SwiftUI/localization/StoreKit/Widget foundation to ship **App #2** in a tighter, higher-intent niche.
