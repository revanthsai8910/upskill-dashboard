# ADR-003: Deterministic, prerequisite-aware recommendation engine

* **Status:** Accepted
* **Date:** 2026-11-26

## Context

Learners need one clear "what next" action with an honest explanation. In the supplied data all six courses are already enrolled by someone, and Aisha is enrolled in React Basics even though its prerequisite (JavaScript Essentials, 10/12) is not 100% complete. Recommending a blocked or already-enrolled course would violate the business rules; inventing courses is not allowed.

## Decision

A pure function `recommendNextStep()` (`server/src/domain/recommendation.ts`) evaluates, in order:

| # | Condition | Action |
| --- | --- | --- |
| 0 | No goals | `NONE` — ask the learner to set a goal |
| 0 | Every goal skill earned | `NONE` — "no further goal-aligned course is currently required" (mentions any unfinished course as optional) |
| 1 | An **un-enrolled**, **center-available** course teaches an **unearned goal skill** and **all prerequisites are 100% complete** | `ENROLL` |
| 2 | A goal-teaching course is **blocked by prerequisites** | Work on the nearest incomplete prerequisite whose own prerequisites are complete: `CONTINUE` if enrolled, `ENROLL` if not (and available) |
| 3 | Otherwise | `CONTINUE` the most relevant incomplete, prerequisite-satisfied enrolled course |
| 4 | Nothing actionable at this center | `NONE` with an explanation |

Ranking inside a step is fixed: unearned goal skills taught ↓, goal skills taught ↓, number of goal courses it (transitively) unlocks ↓, prerequisite depth ↑, course code ↑. Identical inputs always produce identical output.

The explanation text is generated **from the same values used for the decision** (lesson counts, thresholds, prerequisite states), and tests assert the explanation names the recommended course.

### Why prerequisite validation drives the recommendation

Skill earning (≥ 80%) and prerequisite completion (100%) are different thresholds. JavaScript Essentials at 83.3% earns *JavaScript* and *Frontend*, yet React Basics is still locked. Validating prerequisites first is what turns a naive "you're enrolled in React Basics, continue it" into the correct "finish 2 more lessons of JavaScript Essentials to unlock React Basics".

## Outcomes on the supplied data

| Learner | Recommendation |
| --- | --- |
| Aisha | CONTINUE JavaScript Essentials — "2 more lessons will unlock React Basics" |
| Rohan | CONTINUE Building Dashboards — SQL Fundamentals complete; 7 more lessons reach 80% to earn Dashboards |
| Priya | CONTINUE User Research 101 — 3 more lessons reach 80% to earn Product and User Research |

## Consequences

* ✅ Never recommends an enrolled course as a new enrollment or a blocked course as eligible.
* ✅ Fully unit-tested without a database; same engine powers learner and coach views.
* ⚠️ Rule-based, not personalised by behaviour; a learning-signal model could be layered on later behind the same interface.
