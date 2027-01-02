# Customer Support Specification

Living spec for Kalendar's Customer Support section in Settings.

## Entry Point (`SettingsView`)
- Located in a dedicated **Customer Support** section inside `SettingsView` (below **New Event Defaults**).
- Contains two actions managed by a single `SupportSheet` enum (`faq`, `contactSupport`):
  1. **FAQ** (`questionmark.circle`) — presents `SupportFAQView` as a modal sheet.
  2. **Contact Support** (`envelope`) — presents `SupportFormView` as a modal sheet.
- Both modal sheets inherit `settings.appearance.colorScheme` via `.preferredColorScheme(...)`.

## FAQ Modal (`SupportFAQView`)
- Displays 5 expandable `DisclosureGroup` rows backed by `FAQItem.defaultItems` (`Kalendar/Models/CustomerSupport.swift`):
  1. How Kalendar syncs with Apple Calendar (EventKit)
  2. Why some events are read-only
  3. How to choose visible calendars
  4. How reminders (`EKAlarm`) and recurring events work
  5. How to customize theme colors, start of week, and time format
- Tapping any question expands or collapses its answer independently.

## Contact Support Modal (`SupportFormView` + `SupportFormViewModel`)
- Opens directly to the support request form without requiring an account or sign-in.
- **Topic dropdown (`SupportTopic`):**
  - Bug Report
  - Feature Request
  - Calendar Sync & Permissions
  - Reminders & Recurrence
  - Account & Billing
  - General Question
- **Details:** Multi-line `TextEditor` (`minHeight: 160`) with placeholder guidance. Submission requires non-whitespace details.
- **Attachments:** Native `PhotosPicker` (`PhotosUI`, no `Info.plist` permission changes required) allowing up to `SupportConfiguration.maxAttachments` (`5`) images with horizontal thumbnail previews and per-image remove buttons. Images are normalized to JPEG (`0.85` quality) when possible.
- **Email Delivery (`MailComposerView`):**
  - Uses Apple's `MessageUI` (`MFMailComposeViewController`) when `MFMailComposeViewController.canSendMail()` is `true`.
  - Pre-fills recipient (`SupportConfiguration.recipientEmail`, currently placeholder `"support@kalendar.app"`), subject (`"[Kalendar Support] <Topic>"`), body (category, trimmed details, app version, and iOS version), and all attached images.
  - On `.sent`, resets the form and displays a confirmation alert before dismissing.
  - On `.cancelled` or `.saved`, preserves the user's draft in the form.
  - **Fallback when Apple Mail is not configured** (e.g., iOS Simulator or third-party mail client): shows an alert with **Open Mail App** (opens percent-encoded `mailto:` URL via `SupportSubmission.mailtoURL(...)`, noting image attachments must be re-attached) and **Copy Support Email** (`UIPasteboard`).

## Architecture & Files
- `Kalendar/Models/CustomerSupport.swift`: `SupportConfiguration`, `FAQItem`, `SupportTopic`, `SupportAttachment`, `SupportSubmission`
- `Kalendar/ViewModels/SupportFormViewModel.swift`: `@MainActor @Observable` form state, validation, attachment slot enforcement, and submission construction
- `Kalendar/Views/SupportFAQView.swift`: FAQ modal sheet
- `Kalendar/Views/SupportFormView.swift`: Support form modal
- `Kalendar/Views/MailComposerView.swift`: `UIViewControllerRepresentable` wrapper for `MFMailComposeViewController`
- `KalendarTests/CustomerSupportTests.swift`: Unit tests for FAQ defaults, topics, submission formatting, `mailto:` URL encoding, and `SupportFormViewModel`
