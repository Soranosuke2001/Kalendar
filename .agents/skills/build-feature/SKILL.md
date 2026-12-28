---
name: build-feature
description: >-
  End-to-end workflow for developing a new feature in Kalendar. Use when the
  user asks to build, add, or implement a new feature or user-facing behavior.
---

# Build Feature (Kalendar)

Follow this sequence for any non-trivial feature in Kalendar. Keep changes small, verifiable, and aligned with `AGENTS.md`.

## Workflow

1. **Clarify requirements (`grill-me`)**
   - If the request has open product questions or calendar edge cases (recurring events, all-day spans, read-only calendars, Month/Week/Day consistency, denied permissions), run the `grill-me` skill first until ambiguities are resolved.
   - Skip only when the user already gave an exact, unambiguous specification.

2. **Settle the shape (`architect`)**
   - If the feature touches more than one file, adds new state, or introduces a new type/protocol, run the `architect` skill before writing code.
   - Confirm where each piece lives under `Kalendar/` (`Models`, `Views`, `ViewModels`, `Services`) and verify that `EKEventStore` access stays strictly inside `CalendarService`.

3. **Implement in vertical slices (`tdd` + `swift-swiftui-best-practices`)**
   - Follow `swift-swiftui-best-practices` while reading and editing any `.swift` file.
   - Use `tdd` for date math, filtering, search, layout calculations, and view-model state transitions—one failing Swift Testing test at a time, then minimal implementation.
   - Keep SwiftUI `#Preview` blocks compiling using `CalendarViewModel(previewEvents: ...)`.
   - Do not modify `Info.plist`, `.xcodeproj` settings, or add third-party packages without asking first.

4. **Prove it works (`verify-kalendar`)**
   - Run the `verify-kalendar` skill: build the app, run `KalendarTests`, and verify the affected user journey.
   - Never declare a feature done based only on reading the code.

5. **Sync documentation**
   - Create or update `docs/specs/<feature>.md` so it reflects the final implemented behavior, types, and edge cases.
   - Update `docs/ROADMAP.md` (move merged items to **Shipped**, remove completed items from **Future Backlog**, and add/update the current feature under **In Progress**).
   - Update `AGENTS.md` or `README.md` (if present) when architecture, conventions, or setup change.

6. **Review before commit (`code-review`)**
   - Run `code-review` against the diff to catch `AGENTS.md` violations, missing edge cases, stale docs, or unintended edits before committing.

7. **Commit, push, and open a PR**
   - Before committing on an existing feature branch, check its PR status (`gh pr view --json state` or `git fetch origin`); if the PR is already merged or closed, pull the latest `main` and cut a new branch instead of pushing to a merged branch.
   - If currently on `main`, create and switch to a descriptive feature branch (e.g., `feat/<feature-name>`).
   - Stage and commit the changes with a clear, concise commit message.
   - Push the branch to `origin` (`git push -u origin <branch>`).
   - Open a pull request against `main` using `gh pr create` with a clear title, summary of changes, link to `docs/specs/<feature>.md` (if present), and verification notes.

