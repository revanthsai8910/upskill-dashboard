# Upskill — Product guide

> Who it is for, what problems it solves, how each screen works and why the scope is what it is.
> Technical details live in [TECHNICAL.md](./TECHNICAL.md). Project overview: [README](../README.md).

**Live demo:** https://pathsaathi-upskill-t3rr.onrender.com/. Use the *Demo identity* switcher in the header to act as a learner (Aisha, Rohan, Priya), the Demo Coach or the Demo Admin.

## 1. The problem

| Who | Today's pain | Upskill's answer |
| --- | --- | --- |
| **Learner** | Does not know which course to take next or why a course is "locked" | One recommended next step, with the reason and the blocker spelled out |
| **Coach** | Cannot tell quickly who is falling behind | A roster sorted by risk, with the reason for each learner |
| **Admin** | Adding people or opening a new center means editing data by hand | A small People & Centers page |

**Non-goal:** Upskill is not a course catalog or content player. The six supplied courses are the whole catalog.

## 2. Personas and the questions each screen answers

```mermaid
flowchart LR
    L(("Learner")) --> O["Overview<br/>Where do I stand?"]
    L --> C["My Courses<br/>How far along am I? Am I at risk?"]
    L --> R["My Roadmap<br/>What is blocking me?"]
    L --> A["Learning Activity<br/>Am I consistent?"]
    K(("Coach")) --> CC["Coach Center<br/>Who needs attention first?"]
    CC --> LD["Learner detail<br/>Why at risk? What did I do?"]
    D(("Admin")) --> P["People & Centers<br/>Who belongs where?"]
    D --> CC
```

## 3. Business rules in plain language

| Rule | Meaning | Example (supplied data) |
| --- | --- | --- |
| **Progress** | completed lessons ÷ total lessons | 10 of 12 → 83.3% |
| **Skill earned** | at least one course teaching it is ≥ 80% complete | JavaScript Essentials at 83.3% earns *JavaScript* and *Frontend* |
| **Course complete** | 100% of lessons | 83.3% is **not** complete |
| **Eligible** | every prerequisite is 100% complete (not enrolled = incomplete) | React Basics stays locked until JavaScript Essentials hits 100% |
| **At risk** | no learning activity for **more than** 72 hours (exactly 72 h is still on track) | Last activity 5 Oct, viewed 26 Nov → at risk |
| **Active days** | distinct calendar days (Asia/Kolkata) with real learning in the last 7 days | Two sessions on one day = 1 active day |

```mermaid
flowchart TD
    A["Course progress = completed ÷ total"] --> B{"≥ 80%?"}
    B -- yes --> S["Skills taught by this course are EARNED"]
    B -- no --> N["Skills not earned yet"]
    A --> C{"= 100%?"}
    C -- yes --> U["Course COMPLETE → courses that require it can unlock"]
    C -- no --> L["Courses that require it stay LOCKED"]
```

```mermaid
flowchart LR
    X["Latest learning activity"] --> Y{"Any activity?"}
    Y -- no --> R["AT RISK"]
    Y -- yes --> Z{"More than 72 h ago?"}
    Z -- yes --> R
    Z -- "no (≤ 72 h)" --> T["ON TRACK"]
```

> **Why every learner starts "at risk".** The seed gives one last-active time per course, not a history. Upskill records exactly those timestamps and invents nothing. Viewed on 26 Nov 2026, the latest activity is 52–59 days old, so every learner is correctly at risk with 0 active days. Recording one session makes them on track again.

## 4. Recommend next — how the one top course is chosen

```mermaid
flowchart TD
    S([Start]) --> G{"Learner has goals?"}
    G -- no --> N1["NONE: set a goal"]
    G -- yes --> E{"All goal skills earned?"}
    E -- yes --> N2["NONE: goals achieved<br/>(mention any unfinished course)"]
    E -- no --> A{"Un-enrolled course at my center<br/>teaches an unearned goal skill<br/>and all prerequisites are 100%?"}
    A -- yes --> EN["ENROLL in that course"]
    A -- no --> B{"A goal course is blocked<br/>by an incomplete prerequisite?"}
    B -- yes --> U["Work on the nearest open prerequisite:<br/>CONTINUE if enrolled, ENROLL if not"]
    B -- no --> C{"Unfinished, unblocked<br/>enrolled course?"}
    C -- yes --> CO["CONTINUE the most goal-relevant one"]
    C -- no --> N3["NONE: nothing available at this center"]
```

Ties are broken by fixed rules (goal skills taught, courses unlocked, path depth, course code), so the same data always gives the same answer. The reason text is built from the same numbers used for the decision.

| Learner | Recommendation on the supplied data |
| --- | --- |
| Aisha (React, Frontend) | **Continue JavaScript Essentials** — 2 more lessons unlock React Basics |
| Rohan (SQL, Dashboards) | **Continue Building Dashboards** — 7 more lessons earn Dashboards |
| Priya (Product, User Research) | **Continue User Research 101** — 3 more lessons earn both goals |

## 5. Key journeys

### Learner: enroll and see the update

```mermaid
sequenceDiagram
    actor L as Learner
    participant UI as Upskill
    participant API as Server
    L->>UI: Click "Enroll in X" (recommendation or "Available to enroll")
    UI->>API: Enroll request
    API->>API: Re-check: offered at my center? not enrolled? prerequisites 100%?
    alt not allowed
        API-->>UI: Clear reason (already enrolled / prerequisite missing)
        UI-->>L: Error toast, nothing changes
    else allowed
        API-->>UI: Enrollment saved
        UI->>API: Refresh courses, roadmap, recommendation
        UI-->>L: Course appears and the next recommendation is shown
    end
```

### Learner: record a session

```mermaid
flowchart LR
    A["Record session<br/>(course + minutes)"] --> B{"I completed a lesson?"}
    B -- yes --> C["+1 lesson (never above total)"]
    B -- no --> D["Progress unchanged"]
    C & D --> E["Activity saved with server time"] --> F["Active days, streak, risk<br/>and recommendation refresh"]
```

### Coach: triage and follow up

```mermaid
flowchart TD
    A["Coach Center"] --> B["Roster: at risk first,<br/>longest inactive on top"]
    B --> C["Open learner"]
    C --> D["See why: last activity, active-day trend,<br/>courses, goals, recommendation"]
    D --> E["Add follow-up note"]
    E --> F["Later: 'N activities since last note'<br/>shows whether they recovered"]
    A --> G["Add learner to my center"]
```

### Admin: people and centers

```mermaid
flowchart LR
    A["People & Centers"] --> B["Add center<br/>(offers the whole catalog)"]
    A --> C["Add person<br/>learner or coach → any center"]
    A --> D["Move learner<br/>(confirm: coach visibility changes)"]
    D --> E["Old membership ends · new one starts<br/>history keeps its original center"]
```

## 6. Screens

| Screen | Who | What it shows / does |
| --- | --- | --- |
| **Student picker** (header) | everyone | Clearly labelled *Demo identity* switcher; switching refreshes every view |
| **Overview** | learner | Goals, earned skills, active days (last 7), streak, at-risk banner, recommendation, course and activity summary |
| **My Courses** | learner | % complete with an 80% marker, on-track/at-risk, prerequisites, *Continue*, eligible courses with *Enroll* |
| **My Roadmap** | learner | Goal completion ring, earned / in-progress / missing skills, blockers, connected learning paths |
| **Learning Activity** | learner | Active days vs last week, current and longest streak, minutes, 4-week heatmap, session list, *Record session* |
| **Coach Center** | coach, admin | Totals, search, risk filter, prioritised roster, *Add learner* |
| **Learner detail** | coach, admin | Risk reason, trend, goals, skills, courses, activity, recommendation (read-only), notes |
| **People & Centers** | admin | Centers with counts, people list, *Add person*, *Add center*, *Move* learner |

Every list has loading skeletons, an empty state and a friendly error with *Try again* where retrying helps. All screens work at 360 px wide.

## 7. Add-ons, and why these three

| Add-on | Helps | Why it earns its place |
| --- | --- | --- |
| **1. Goal roadmap** | Learner | Turns "locked" into a concrete next step, using the real prerequisite chain |
| **2. Activity & streaks** | Learner, coach | At-risk status is about consistency; this makes it visible and fixable (record a session) |
| **3. Coach intervention center** | Coach | Prioritised roster, reasons, notes and a recovery signal, the "fast view" the brief asks for |

**Roster management** (add learner/coach/center, move learner) is deliberately minimal plumbing so the product can be explored beyond the three seeded students. It is not counted as an add-on.

## 8. What we chose not to build

| Not built | Why |
| --- | --- |
| Course catalog / authoring, lesson content | Explicitly out of scope; six courses are enough |
| Real login (SSO/passwords) | Needs an identity provider; a clearly labelled demo switcher shows the role and center rules instead |
| Editing or deleting people, courses or notes | Adds risk (audit, history) without helping the core job |
| Notifications (email, push) | Needs infrastructure; the coach roster already surfaces who needs attention |
| Gamification (badges, leaderboards) | Can discourage struggling learners; streaks stay personal |
| Multi-org / multi-tenant admin | One organization today; the schema already supports many centers |
| Charts or analytics dashboards | The roster and trend arrows answer the coach's question faster |
| Invented activity history | The data must stay honest (see §3) |

## 9. Known product gaps (from QA on the live deploy)

| Gap | Effect | Planned fix |
| --- | --- | --- |
| A new enrollment with no activity is marked *at risk* straight away | Coach at-risk counts go up as soon as a learner enrolls | Measure inactivity from `max(lastActivityAt, enrolledAt)` for courses that have not started |
| A locked course (prerequisite < 100%) still shows *Continue* | Mixed message about the prerequisite rule | Hide *Continue* on locked courses or explain why practice is allowed |
| The *Prerequisites satisfied* badge on the recommendation refers to the recommended course, not the course it unlocks | Reads as a contradiction next to "waiting on…" | Reword the badge, e.g. "Ready to continue" |
| Course summary counts *Not started* under *In progress* | Small count mismatch | Add a *Not started* bucket |

## 10. Future ideas (ranked by value ÷ effort)

1. **Coach follow-up tasks** with due dates and done/open status, turning notes into tracked interventions.
2. **Weekly targets** per learner (e.g. 3 active days) with progress shown to the learner and the coach.
3. **Learner check-ins**: a one-line "what's blocking you?" visible to the coach.
4. **Roster CSV export** for coach reporting.
5. **Per-center course availability toggles** in the UI (already supported by the data model).
6. **Center trends**: % at risk per week, to show whether interventions work.

## 11. Three-minute demo script

| Time | Show |
| --- | --- |
| 0:00 | **Aisha**: at-risk banner, 0/7 active days, "Finish JavaScript Essentials to unlock React Basics" |
| 0:40 | **Roadmap**: Web Foundations ✓ → JavaScript Essentials (83.3%) → React Basics 🔒 |
| 1:10 | **Record session** with a completed lesson → active days 1/7, on track |
| 1:40 | **Priya**: add goal SQL → recommendation switches to *Enroll in SQL Fundamentals* → enroll → UI updates |
| 2:10 | **Coach**: roster sorted by risk → open Rohan → add note |
| 2:40 | **Admin**: add a center, move a learner → the coach's roster changes |
