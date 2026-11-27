# Upskill Dashboard — Assignment Report

| | |
| --- | --- |
| **Assignment** | Upskill dashboard take-home (2 days, open stack) |
| **Repository** | https://github.com/revanthsai8910/upskill-dashboard |
| **Live deployment** | https://pathsaathi-upskill-t3rr.onrender.com/ |
| **Docs** | [README](../README.md) · [Product README](PRODUCT.md) · [Technical README](TECHNICAL.md) · [Database](database.md) · [ADRs](decisions/) |

---

## 1. Summary

Upskill is an internal learning dashboard. **Learners** see goals, earned skills, course progress and one recommended next step. **Coaches** get a fast, risk-sorted view of who is on track and who is at risk.

Everything the brief required is built, deployed and tested:

- the 5 must-build features;
- both business rules;
- a normalized 13-table PostgreSQL schema designed for multiple centers;
- 3 add-ons (goal roadmap, activity & streaks, coach intervention center).

The work is covered by 113 automated tests (102 unit/integration/UI + 11 end-to-end) and an independent QA pass on the live deployment.

```mermaid
flowchart LR
    R["Brief<br/>(task.txt + seed JSON)"] --> D["Design<br/>schema · rules · ADRs"]
    D --> B["Build<br/>React + Express + Prisma"]
    B --> T["Test<br/>113 automated tests + live QA"]
    T --> S["Ship<br/>Render + Neon, CI on GitHub"]
```

---

## 2. What was asked vs. what was delivered

### 2.1 Must-build

| # | Requirement | Delivered | Status |
| --- | --- | --- | --- |
| 1 | **Student picker** showing goals, earned skills, active days in last 7 days | Header *Demo identity* switcher (3 learners + coach + admin). The Overview shows goal progress, earned skills, active days (x/7), streak and an at-risk banner. | ✅ |
| 2 | **My courses** with % complete and on-track / at-risk (> 3 days inactive) | Course cards with lesson counts, % bar with an 80% marker, status, risk badge, last activity, prerequisites | ✅ |
| 3 | **Recommend next**: one top course + short reason, using prerequisites and goals | Deterministic engine returns one action (ENROLL / CONTINUE / NONE), a headline, a reason built from real numbers, the goal it supports and any blocker | ✅ |
| 4 | **Enroll** and update the UI | *Enroll* on eligible courses and on the recommendation. The server re-checks eligibility, then courses, roadmap and recommendation refresh. | ✅ |
| 5 | **≥ 3 seeded students; empty/loading/error states; phone-usable** | Aisha, Rohan, Priya (+ demo coach and admin). Skeleton loaders, empty states, error cards with *Try again*, 404 page. Responsive down to 360 px. | ✅ |

### 2.2 Rules

| Rule | Implementation | Check on seed data |
| --- | --- | --- |
| Skill earned when its course is **≥ 80%** | `domain/skills.ts`, integer comparison `completed×100 ≥ 80×total` | JavaScript Essentials 10/12 = 83.3% → *JavaScript* earned. React Basics 25% → *React* not earned. |
| Course **eligible** only when **all** prerequisites are complete | `domain/prerequisites.ts`: complete = 100%; not enrolled = incomplete | React Basics locked (JS Essentials 83.3%). Building Dashboards not offered to Aisha (no SQL Fundamentals). |
| At-risk = inactive **> 3 days** | `domain/risk.ts`: > 72 h; exactly 72 h is on track | Seeded last activity is 53–60 days old → all at risk |

```mermaid
flowchart TD
    P["completedLessons ÷ totalLessons"] --> E{"≥ 80%?"}
    E -- yes --> SK["Skills taught → EARNED"]
    P --> C{"= 100%?"}
    C -- yes --> UN["Course COMPLETE → dependants can unlock"]
    C -- no --> LK["Dependants stay LOCKED"]
    A["Latest activity"] --> R{"> 72 h ago or none?"}
    R -- yes --> AR["AT RISK"]
    R -- no --> OT["ON TRACK"]
```

### 2.3 Schema (normalized, documented)

- PostgreSQL + Prisma with **13 tables and no JSON columns**. The seed JSON is imported once and is not the source of truth.
- Progress is stored as lesson counts; every percentage is derived.
- Integrity is enforced in the database: FKs, unique keys, CHECKs (`0 ≤ completed ≤ total`, duration 1–600, note length), and partial unique indexes (one active learner center per user).

```mermaid
erDiagram
    organizations ||--o{ centers : has
    users ||--o{ center_memberships : holds
    centers ||--o{ center_memberships : has
    centers ||--o{ center_courses : offers
    courses ||--o{ center_courses : "offered at"
    courses ||--o{ course_skills : teaches
    skills ||--o{ course_skills : "taught by"
    courses ||--o{ course_prerequisites : requires
    users ||--o{ learner_goals : sets
    skills ||--o{ learner_goals : targets
    users ||--o{ enrollments : enrolls
    center_courses ||--o{ enrollments : "composite FK"
    users ||--o{ learning_activities : logs
    centers ||--o{ learning_activities : "snapshot"
    users ||--o{ coach_notes : "author / subject"
    centers ||--o{ coach_notes : scopes
```

Full tables, keys and relationships: [database.md](database.md).

### 2.4 Multi-center

| Shared (organization-wide) | Per center |
| --- | --- |
| `users` (one identity per person) | `center_memberships` (role, ACTIVE/INACTIVE, joinedAt/endedAt) |
| `courses`, `skills`, `course_skills`, `course_prerequisites` | `center_courses` (which courses a center offers) |
| `learner_goals` (personal, travel with the learner) | `coach_notes` |
| | `enrollments.centerId`, `learning_activities.centerId` (history snapshots) |

- **A coach sees only their center:** every coach query starts from ACTIVE memberships in the coach's center and is re-checked server-side. A request outside that scope returns 403.
- **A learner can move:** `POST /api/learners/:id/transfer` ends the old membership and starts a new one in a single serializable transaction. History keeps its original center.

```mermaid
sequenceDiagram
    participant A as Admin / current coach
    participant S as transferService
    participant DB as PostgreSQL
    A->>S: move learner → Center B
    S->>DB: old membership → INACTIVE, endedAt = now
    S->>DB: new ACTIVE membership at Center B
    Note over DB: past enrollments/activities keep Center A
    S-->>A: Center A coaches lose access, Center B coaches gain it
```

---

## 3. Add-ons (the brief asked for 2–3)

| Add-on | For | What it does | Why |
| --- | --- | --- | --- |
| **1. Goal roadmap** | Learner | Goal completion ring; earned / in-progress / missing skills; the prerequisite path per goal with locked steps and "what is blocking you" | Turns "locked" into a concrete next step |
| **2. Activity & streaks** | Learner, coach | *Record session* (minutes + optional completed lesson); active days vs. last week; current/longest streak; 4-week heatmap | At-risk is about consistency; this makes it visible and fixable |
| **3. Coach intervention center** | Coach | Totals, search, risk filter, roster sorted by risk and inactivity with a reason per learner, learner detail, follow-up notes with an "activities since last note" recovery signal | The "fast view of who is on track and who is at risk" the brief asks for |

## 4. Extra work beyond the brief

| Extra | Purpose |
| --- | --- |
| **People & Centers (admin)**: add center, add learner/coach, move learner | Lets the multi-center model be tried in the UI (the brief needed only a README note) |
| **Coach: add learner** to own center | Lets the product be explored beyond the 3 seeded students |
| **Learner goal management** (add/remove, max 8) | Shows that recommendations react to goals |
| **4 ADRs** (database, multi-center, recommendation, no fabricated history) | Records the reasoning behind each design choice |
| **113 automated tests + GitHub Actions CI** (audit, build, migrate, seed, unit, integration, UI, E2E) | Correctness is proven, not just claimed |
| **Security hardening**: CSP, HSTS, rate limiting, strict Zod validation, uniform error envelope | Safe public demo |
| **Health endpoints** (`/api/health/live`, `/api/health`) | Platform checks without waking the database |
| **Honest data**: one imported activity per seed record, never invented ([ADR-004](decisions/ADR-004-no-fabricated-history.md)) | Coaches see the true state |

## 5. What was deliberately not built

| Not built | Reason |
| --- | --- |
| Course catalog, authoring, lesson content | Out of scope per the brief; the 6 supplied courses are the whole catalog |
| Real login / SSO | Needs an identity provider. A clearly labelled demo switcher shows the role and center rules instead. |
| Edit/delete people, courses, notes | Audit/history risk without helping the core job |
| Notifications (email/push) | Needs infrastructure; the risk-sorted roster already surfaces who needs attention |
| Gamification (badges, leaderboards) | Can discourage struggling learners |
| Analytics charts | The roster and trend arrows answer the coach's question faster |
| Invented activity history | The data must stay honest |

---

## 6. Recommendation engine

```mermaid
flowchart TD
    S([Start]) --> G{"Has goals?"}
    G -- no --> N1["NONE: set a goal"]
    G -- yes --> E{"All goal skills earned?"}
    E -- yes --> N2["NONE: goals achieved"]
    E -- no --> A{"Un-enrolled, eligible course<br/>teaches an unearned goal skill?"}
    A -- yes --> EN["ENROLL"]
    A -- no --> B{"Goal course blocked<br/>by a prerequisite?"}
    B -- yes --> U["CONTINUE / ENROLL the nearest open prerequisite"]
    B -- no --> C{"Unfinished enrolled course?"}
    C -- yes --> CO["CONTINUE the most goal-relevant"]
    C -- no --> N3["NONE"]
```

| Learner (goals) | Result on seed data |
| --- | --- |
| Aisha (React, Frontend) | **Continue JavaScript Essentials**: 2 more lessons unlock React Basics |
| Rohan (SQL, Dashboards) | **Continue Building Dashboards**: 7 more lessons reach 80% |
| Priya (Product, User Research) | **Continue User Research 101**: 3 more lessons earn both goals |

## 7. Architecture

```mermaid
flowchart LR
    UI["React SPA<br/>TanStack Query"] -->|"/api + X-Demo-User"| MW["Express middleware<br/>helmet · rate limit · Zod · identity"]
    MW --> CT["Controllers"] --> SV["Services<br/>authorization · transactions"]
    SV --> DM["Domain (pure)<br/>progress · skills · prerequisites<br/>risk · activity · recommendation"]
    SV --> RP["Repositories<br/>batched Prisma reads"] --> DB[("PostgreSQL / Neon")]
```

| Layer | Technology |
| --- | --- |
| Client | React 19, TypeScript, Vite 7, Tailwind CSS 4, Radix, TanStack Query 5, React Router 7, React Hook Form + Zod |
| Server | Node 22, Express 5, Zod 4, Prisma 6.12, helmet, pino, express-rate-limit |
| Database | PostgreSQL 16 (Neon) |
| Quality | Vitest, Supertest, React Testing Library, Playwright, GitHub Actions |
| Hosting | Render (free web service) + Neon |

---

## 8. Testing & quality

### 8.1 Automated tests (in the repo, run in CI)

| Suite | Tests | Focus |
| --- | --- | --- |
| Unit: rules | 31 | 79/80/100% boundaries, prerequisites, 72 h / 72 h + 1 ms, IST day boundaries, streaks |
| Unit: recommendation | 11 | Seed outcomes, never recommends enrolled/blocked, determinism |
| Unit: config & cache | 7 | Env validation, cache TTL |
| Integration (real PostgreSQL, fixed clock) | 40 | Enroll (duplicate, concurrent, ineligible), sessions, goals, coach isolation, transfer, seed idempotency |
| Vercel entry | 2 | Adapter exports app without side effects |
| UI (React Testing Library) | 11 | Enroll refresh, conflict toast, validation, identity isolation |
| E2E (Playwright, desktop + 360 px) | 11 | Learner, coach/admin and mobile journeys |
| **Total** | **113** | |

### 8.2 Independent QA on the live deployment (performed with Claude, 27 Nov 2026)

| Area | Result |
| --- | --- |
| Rules & calculations | All percentages, earned skills, goal states, overall progress (65% / 59% / 50%) and coach totals match hand calculations from the seed data |
| Enroll | POST 201; the UI updates without reload; persists after refresh; coach view in sync; button disabled during the request (no double submit) |
| Validation | Duration 0 / 601 / 1.5 / empty rejected with clear messages; empty coach note rejected without a request; API `limit` validated (400 with details) |
| Access control | Learner → other learner 403; learner → coach/admin 403; coach → admin 403; no or unknown identity 401 |
| States | Skeleton loaders, empty states ("No learners match", "No coach notes yet", "No other center yet"), error card, 404 page |
| Responsive | No horizontal overflow at 375 / 390 / 768 / 1366 / 1920 px; mobile drawer; coach table becomes cards |
| Security | Strong CSP, HSTS, nosniff, frame-ancestors none, rate limit header; no secrets in bundles; XSS payload rendered as text; SQL-style payloads blocked at the edge |
| Performance | HTML TTFB ~90 ms; API 1.7–3.9 s; enroll 5.2 s (free tier) |

**Issues found**

| ID | Severity | Issue |
| --- | --- | --- |
| BUG-01 | Medium | A course enrolled moments ago shows *At risk* (no activity yet = at risk) |
| BUG-02 | Medium | Slow API responses on free hosting (1.7–5.2 s) |
| BUG-03 | Low | A locked course still shows *Continue*; summary counts *Not started* as *In progress* |
| BUG-04 | Low | *Prerequisites satisfied* badge shown next to "waiting on…" text in the recommendation |
| BUG-05 | Low | Identity dropdown text truncated at 375 px |

**QA verdict:** PASS WITH ISSUES. Every requirement works; no critical or high-severity defects.

---

## 9. Deployment

```mermaid
flowchart LR
    GH["GitHub main"] --> CI["GitHub Actions<br/>audit · build · test · E2E"]
    GH -->|"autoDeploy"| R["Render build<br/>build + migrate + seed"]
    R --> W["Render web service<br/>Express: API + SPA"]
    W --> N[("Neon PostgreSQL")]
```

Live at https://pathsaathi-upskill-t3rr.onrender.com/. A Vercel Express runtime config and a Dockerfile are also included.

## 10. AI usage

| Tool | Used for |
| --- | --- |
| GitHub Copilot | Development of the code (generated files carry a `Generated by GitHub Copilot` header) |
| Claude | Testing: independent QA of the live deployment (§8.2) |

## 11. Next steps

1. Fix BUG-01: measure inactivity from enrollment date for courses that have not started.
2. Move to an always-on instance in the same region as the database to cut latency (BUG-02).
3. Tidy the small UI inconsistencies (BUG-03/04/05).
4. Replace the demo identity with real sign-in (OIDC); only the identity middleware changes.
5. Product: coach follow-up tasks with due dates, weekly targets per learner, CSV export of the roster.

## 12. How the work maps to the scoring

| Criterion (weight) | Evidence |
| --- | --- |
| Product + add-ons (30%) | 3 focused add-ons, a deliberate "not built" list, honest data ([Product README](PRODUCT.md)) |
| Schema incl. multi-center (30%) | 13 normalized tables, DB-level constraints, shared vs. per-center split, transfer with history ([database.md](database.md), [ADR-002](decisions/ADR-002-multi-center.md)) |
| Correctness (25%) | Rules unit-tested at their boundaries; 113 tests; live QA confirms rules, states and mobile layout |
| Clarity (15%) | Root README, separate product and technical READMEs, ADRs, diagrams, this report |
| Bonus | Working deploy on Render; coach intervention center as the stand-out add-on |
