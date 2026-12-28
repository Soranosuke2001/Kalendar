---
name: grill-me
description: >-
  Relentlessly interview the user about a feature, design, or change in
  Kalendar until every open decision and calendar edge case is resolved. Use
  before implementing ambiguous or multi-part features.
---

# Grill Me (Kalendar)

Interview the user about their plan or feature until you and the user share a concrete, unambiguous design. Do not write code during this phase.

## Rules

- Read relevant files in `Kalendar/` first so you never ask questions the codebase already answers.
- Ask **one focused question at a time** (or a short grouped batch of 2–3 tightly related questions).
- Provide a **recommended default** for each question when one exists.
- Push on vague answers until every branch of the decision tree is resolved.
- Stop as soon as the remaining decisions are trivial implementation details.

## Kalendar Edge-Case Checklist

Only ask the items that apply to the feature being discussed:

1. **Display modes:** How should this behave across Month, Week, and Day modes?
2. **All-day vs. timed events:** How do all-day, multi-day, zero-duration, or midnight-spanning events behave?
3. **Recurring events (`EKSpan`):** Should edits/deletes affect `.thisEvent`, `.futureEvents`, or prompt the user?
4. **Calendar permissions & read-only sources:** What happens when EventKit access is `.denied`/`.notDetermined` or the target calendar has `allowsContentModifications == false`?
5. **Reminders:** Does this touch `EKAlarm` / `EventReminderOption`? (Remember: never use `UserNotifications`.)
6. **External changes:** How should the UI react if Apple Calendar modifies an event while Kalendar is open (`EKEventStoreChanged`)?
7. **Previews & tests:** What mock data in `CalendarEvent.mockEvents` or deterministic unit test cases prove the behavior?

## Output

End the interview with a concise **Decision Summary** (bullet list of agreed behavior, out-of-scope items, and edge cases) and ask for confirmation before moving to `architect` or `build-feature`.

For non-trivial or multi-iteration features, offer to save the confirmed Decision Summary to `docs/specs/<feature>.md` and update `docs/ROADMAP.md` so future sessions share the same context.
