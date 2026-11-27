# Upskill — learning progress & coaching dashboard

Upskill is an internal learning dashboard for **PathSaathi**. Learners see their goals, progress and **one** recommended next step. Coaches get a fast, risk-sorted view of who is on track and who is falling behind.

**Live demo:** https://pathsaathi-upskill-t3rr.onrender.com/
(free Render instance: the first request after idle can take ~30–60 s to wake up)

| Document | Read it for |
| --- | --- |
| **[Product README](docs/PRODUCT.md)** | Problem, personas, business rules, screens, add-ons, what we chose not to build |
| **[Technical README](docs/TECHNICAL.md)** | Architecture, API, rules engine, setup, testing, deployment, security |
| [Database design](docs/database.md) | Every table, key, constraint, index and the seed-file mapping |
| [Decisions (ADRs)](docs/decisions/) | Database, multi-center, recommendation engine, no fabricated history |

---

## At a glance

```mermaid
flowchart LR
    subgraph Users
        L(("Learner"))
        C(("Coach"))
        A(("Admin"))
    end
    L --> LV["Overview · My Courses<br/>Roadmap · Activity"]
    C --> CV["Coach Center<br/>risk-sorted roster + notes"]
    A --> AV["People & Centers<br/>add center/person · move learner"]
    LV & CV & AV --> API["Express API<br/>rules engine"]
    API --> DB[("PostgreSQL<br/>13 normalized tables")]
```

| Requirement (brief) | Where it lives |
| --- | --- |
| 1. Student picker — goals, earned skills, active days (last 7) | Header *Demo identity* switcher + **Overview** |
| 2. My courses — % complete, on-track / at-risk (> 3 days inactive) | **My Courses** |
| 3. Recommend next — one course + reason (prerequisites + goals) | Recommendation card on **Overview**, **Roadmap**, coach learner detail |
| 4. Enroll — UI updates after enroll | **My Courses → Available to enroll**, recommendation card |
| 5. ≥ 3 seeded students; empty/loading/error states; phone-usable | Aisha, Rohan, Priya; skeletons, empty states, error + retry; tested at 360 px |
| Rules: skill earned at ≥ 80%; eligible only when all prerequisites are complete (100%) | `server/src/domain/` (unit-tested at the boundaries) |
| Normalized DB, documented | PostgreSQL + Prisma, [database.md](docs/database.md) |
| 2–3 add-ons | Goal roadmap · Activity & streaks · Coach intervention center |
| Multi-center | Shared catalog, per-center memberships/availability/notes, learner transfer ([ADR-002](docs/decisions/ADR-002-multi-center.md)) |

## Screenshots

| Learner overview | Coach center |
| --- | --- |
| ![Learner overview](docs/screenshots/learner-overview.png) | ![Coach center](docs/screenshots/coach-dashboard.png) |

| My courses | Roadmap | Phone |
| --- | --- | --- |
| ![My courses](docs/screenshots/learner-courses.png) | ![Roadmap](docs/screenshots/learner-roadmap.png) | ![Mobile overview](docs/screenshots/mobile-overview.png) |

More in [`docs/screenshots/`](docs/screenshots/).

## Try it in 1 minute

1. Open the live demo. The header has a **Demo identity** switcher (this is not authentication).
2. **Aisha Rahman** → Overview: at-risk banner, 1/2 goals, and the recommendation *"Finish JavaScript Essentials to unlock React Basics"*.
3. **My Courses**: React Basics is locked behind JavaScript Essentials (83.3%, needs 100%).
4. Switch to **Demo Coach**: all three learners are listed, longest-inactive first, each with a reason.
5. Switch to **Demo Admin** → People & Centers: centers, people, *Move* learner.

> Every seeded learner shows **at risk** with **0 active days**. That is correct: the seed's last activity is from Sept/Oct 2026 and no history is invented ([ADR-004](docs/decisions/ADR-004-no-fabricated-history.md)).

## Run locally

Requirements: Node ≥ 22.12 and a PostgreSQL ≥ 14 database (local or Neon).

```bash
cp .env.example .env        # set DATABASE_URL and DIRECT_URL (and TEST_DATABASE_URL for tests)
npm install
npm run db:setup            # migrate + idempotent seed from data/seed/*.json
npm run dev                 # web http://localhost:5173 · API http://localhost:3000
```

```bash
npm test                    # 102 unit + integration + UI tests
npm run test:e2e            # 11 Playwright tests (desktop + 360 px phone)
```

Full details: [Technical README](docs/TECHNICAL.md).

## Stack

React 19 · TypeScript · Vite · Tailwind CSS 4 · TanStack Query · Express 5 · Zod · Prisma 6 · PostgreSQL (Neon) · Vitest · Playwright · GitHub Actions · Render.

## Repository layout

```text
client/        React SPA (features: dashboard, courses, roadmap, activity, coach, people)
server/        Express API: routes → controllers → services → domain (pure rules) → repositories
shared/        Request schemas (Zod) and response types used by client and server
prisma/        schema.prisma, SQL migration (with CHECKs + partial indexes), seed
data/seed/     The supplied JSON files (imported once; never the source of truth)
e2e/           Playwright journeys (learner, coach/admin, mobile)
docs/          Product + technical READMEs, database design, ADRs, screenshots
```

## How AI was used

| Tool | Used for |
| --- | --- |
| **GitHub Copilot** | Development of the code. Generated files carry a `Generated by GitHub Copilot` header. |
| **Claude** | Testing: an independent QA pass on the live deployment (functional, rules, API, access control, responsive layouts at 375–1920 px, security headers, performance). Findings are in the [assignment report](docs/ASSIGNMENT_REPORT.md#8-testing--quality). |

All rules, numbers and recommendations were checked against the seed data by hand.

## Known limitations

- The *Demo identity* switcher is not authentication. A production deployment needs an identity provider; only `server/src/middleware/demoIdentity.ts` would change.
- A brand-new enrollment with no activity yet is shown as *at risk* (the rule treats "no activity" as at risk).
- Free hosting (Render + Neon) makes API calls take ~2–5 s and cold starts slow.

More in the [Technical README §13](docs/TECHNICAL.md#13-known-limitations).
