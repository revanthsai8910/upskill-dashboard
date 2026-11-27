# ADR-004: Never fabricate historical learning activity

* **Status:** Accepted
* **Date:** 2026-11-26

## Context

`progress.json` provides a single `lastActiveAt` per enrollment — not a history of sessions. Active days, streaks and risk all depend on activity history. It would be easy to generate plausible sessions (or shift dates to "recently") so the dashboard looks lively.

## Decision

* Import **exactly one** `learning_activities` row per progress record, at its exact `lastActiveAt`, marked `source = SEED_IMPORT` and `durationMinutes = NULL`.
* Never create activity from enrollments, dashboard visits or page loads.
* Activities created in the app are timestamped by the **server clock**; the API rejects a client-supplied `occurredAt` (strict schema), so history cannot be back-dated.
* Lesson progress only advances when the learner explicitly marks a lesson complete; the increment is conditional (`completedLessons < totalLessons`) so it can never exceed the total.
* The UI labels imported rows ("Imported") and explains the gap on the Activity page.

## Consequences

* On 26 Nov 2026 every supplied learner correctly shows **0 active days**, **0-day current streak** and **AT_RISK** (last activity 52–59 days earlier). Aisha's longest streak is **2 days** (4 and 5 Oct are consecutive real events).
* Coaches see an honest picture: everyone needs attention.
* As soon as a learner records a session, active days, streak and risk update from real data.
