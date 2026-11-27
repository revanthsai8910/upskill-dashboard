# Upskill — Technical guide

> Architecture, data model, rules engine, API, setup, testing and deployment.
> Project overview: [README](../README.md). Product behaviour and rationale: [PRODUCT.md](./PRODUCT.md). Full constraint reference: [database.md](./database.md). Decisions: [ADRs](./decisions/).

## 1. Stack

| Layer | Technology |
| --- | --- |
| Client | React 19, TypeScript 5.9, Vite 7, Tailwind CSS 4, Radix primitives, Lucide, React Router 7, TanStack Query 5, React Hook Form + Zod |
| Server | Node 22, Express 5, Zod 4, Prisma 6.12, helmet, compression, express-rate-limit, pino |
| Database | PostgreSQL 16 (Neon in the cloud; any PostgreSQL ≥ 14 locally) |
| Shared | `@upskill/shared`: API response types + Zod request schemas used by both client and server |
| Tests | Vitest 5, Supertest, React Testing Library |
| Delivery | npm workspaces, Render (live) with a Vercel Express runtime option and a Dockerfile, GitHub Actions CI |

## 2. Architecture

```mermaid
flowchart LR
    subgraph Browser
        UI["React SPA<br/>TanStack Query · Router"]
    end
    subgraph App["Node service (single origin)"]
        ST["Static client build<br/>+ SPA fallback"]
        MW["helmet · rate limit · pino<br/>Zod validation · demo identity → Actor"]
        CT["Controllers (thin)"]
        SV["Services<br/>use cases · transactions · authorization"]
        DM["Domain (pure functions)<br/>progress · skills · prerequisites<br/>risk · activity · recommendation"]
        RP["Repositories<br/>batched Prisma reads"]
    end
    DB[("PostgreSQL<br/>Neon")]
    UI -->|"/, /courses, /coach …"| ST
    UI -->|"/api/* JSON + X-Demo-User"| MW --> CT --> SV
    SV --> DM
    SV --> RP -->|"pooled DATABASE_URL"| DB
    MIG["prisma migrate deploy"] -->|"DIRECT_URL"| DB
```

* **Single origin:** Express serves the built client and `/api`, so production needs no CORS. Unknown `/api/*` routes return JSON 404s; other GETs fall back to `index.html`.
* **Stateless app tier:** all state is in PostgreSQL; the instance can sleep or restart without losing data.
* **One rules path:** `insightsService.buildLearnerInsights()` turns stored facts into every derived number. Learner and coach endpoints share it, so screens never disagree.
* **Injected clock:** `AppContext.clock` lets tests pin "now" and hit exact boundaries (72 h, IST midnight).

### Request lifecycle and authorization

```mermaid
sequenceDiagram
    autonumber
    participant B as Browser
    participant M as demoIdentity
    participant C as Controller
    participant A as Access rules
    participant S as Service
    participant D as PostgreSQL
    B->>M: GET /api/coach/learners/s2 (X-Demo-User: coach-1)
    M->>D: user + ACTIVE memberships
    M->>C: req.actor = {userId, role, centerId}
    C->>C: Zod-validate params/body/query
    C->>A: learner s2 ACTIVE in actor.centerId?
    alt no
        A-->>B: 403 FORBIDDEN
    else yes
        C->>S: use case
        S->>D: fixed number of batched queries
        S-->>B: 200 { data }
    end
```

| Action | Learner | Coach | Admin |
| --- | --- | --- | --- |
| Read own dashboard, courses, roadmap, activity | ✅ self | — | — |
| Enroll, record session, edit goals | ✅ self only | ❌ | ❌ |
| Read a learner / roster / notes | ❌ | ✅ own center only | ✅ own center only |
| Add coach note | ❌ | ✅ own center | ✅ own center |
| Add learner | ❌ | ✅ own center (center taken from membership, never the body) | ✅ any center in org |
| Add coach, add center | ❌ | ❌ | ✅ own organization |
| Move learner to another center | ❌ | ✅ learners of own center | ✅ any center in org |

## 3. Data model

13 normalized tables, no JSON columns. Progress is stored as lesson counts; every percentage is derived.

```mermaid
erDiagram
    organizations ||--o{ centers : has
    users ||--o{ center_memberships : holds
    centers ||--o{ center_memberships : has
    centers ||--o{ center_courses : offers
    courses ||--o{ center_courses : "offered at"
    courses ||--o{ course_skills : teaches
    skills ||--o{ course_skills : "taught by"
    courses ||--o{ course_prerequisites : "requires (courseId)"
    courses ||--o{ course_prerequisites : "unlocks (prerequisiteCourseId)"
    users ||--o{ learner_goals : sets
    skills ||--o{ learner_goals : targets
    users ||--o{ enrollments : "learner"
    courses ||--o{ enrollments : "course"
    center_courses ||--o{ enrollments : "center snapshot (composite FK)"
    users ||--o{ learning_activities : "learner"
    centers ||--o{ learning_activities : "center snapshot"
    courses |o--o{ learning_activities : "about"
    users ||--o{ coach_notes : "author / subject"
    centers ||--o{ coach_notes : scopes

    center_memberships {
        text id PK
        text userId FK
        text centerId FK
        enum role "LEARNER COACH ADMIN"
        enum status "ACTIVE INACTIVE"
        timestamp joinedAt
        timestamp endedAt "null while ACTIVE"
    }
    enrollments {
        text id PK
        text learnerId FK "UK with courseId"
        text courseId FK
        text centerId FK "snapshot"
        int completedLessons "0..totalLessons"
        int totalLessons "> 0"
        timestamp enrolledAt
    }
    learning_activities {
        text id PK
        text learnerId FK
        text centerId FK "snapshot"
        text courseId FK "nullable"
        enum activityType "SESSION_RECORDED LESSON_COMPLETED"
        enum source "LEARNER SEED_IMPORT"
        int durationMinutes "1..600 or null"
        timestamp occurredAt
    }
```

| Table | Primary key | Foreign keys | Unique / check |
| --- | --- | --- | --- |
| organizations | id | — | slug |
| centers | id | organizationId → organizations | (organizationId, slug) |
| users | id | — | email |
| center_memberships | id | userId → users, centerId → centers | one ACTIVE learner center per user (partial unique); ACTIVE ⇔ endedAt null |
| skills | id | — | key |
| courses | id | — | code; totalLessons > 0 |
| course_skills | (courseId, skillId) | courseId → courses, skillId → skills | — |
| course_prerequisites | (courseId, prerequisiteCourseId) | both → courses | courseId ≠ prerequisiteCourseId; cycles rejected at import |
| center_courses | (centerId, courseId) | centerId → centers, courseId → courses | — |
| learner_goals | id | learnerId → users, skillId → skills | (learnerId, skillId) |
| enrollments | id | learnerId → users, courseId → courses, (centerId, courseId) → center_courses | (learnerId, courseId); 0 ≤ completed ≤ total |
| learning_activities | id | learnerId → users, centerId → centers, courseId → courses | duration 1–600 or null |
| coach_notes | id | coachId → users, learnerId → users, centerId → centers | content 3–2000 chars |

Deletion behaviour, indexes and the seed-file mapping are in [database.md](./database.md).

## 4. Multi-center

```mermaid
flowchart TB
    ORG["Organization"] --> C1["Center A"] & C2["Center B"]
    subgraph Shared["Shared (organization-wide)"]
        U["users (one identity per person)"]
        CAT["courses · skills · course_skills · course_prerequisites"]
        G["learner_goals"]
    end
    subgraph PerCenter["Per center"]
        M["center_memberships (role, status, joinedAt, endedAt)"]
        CC["center_courses (availability)"]
        N["coach_notes"]
        SNAP["enrollments.centerId · learning_activities.centerId<br/>(historical snapshots, never rewritten)"]
    end
    C1 & C2 --> M & CC & N
    U --> M
    CAT --> CC
```

**Learner move** (`POST /api/learners/:id/transfer`, serializable transaction):

```mermaid
sequenceDiagram
    participant U as Coach (current center) / Admin (same org)
    participant T as transferService
    participant DB as PostgreSQL
    U->>T: targetCenterId
    T->>DB: find ACTIVE learner membership
    T->>T: authorize · same org · not the same center
    T->>DB: old membership → INACTIVE, endedAt = now
    T->>DB: new ACTIVE membership in target
    Note over DB: enrollments and activities keep their original centerId.<br/>New activity and enrollments use the new center.
    T-->>U: previous and new center
```

The old center's coaches lose access immediately (rosters are queries on ACTIVE memberships).

## 5. Rules engine (`server/src/domain`)

| File | Responsibility | Boundary handling |
| --- | --- | --- |
| `progress.ts` | percentage, completion, 80% threshold | integer comparison `completed×100 ≥ 80×total`; rejects total ≤ 0; display rounds **down** to 0.1 |
| `skills.ts` | earned skills via course_skills | any teaching course ≥ 80% |
| `prerequisites.ts` | eligibility, graph validation, topological order | unenrolled = incomplete; cycles and self-references rejected |
| `risk.ts` | ON_TRACK / AT_RISK | exactly 72 h = ON_TRACK; no activity = AT_RISK |
| `activity.ts` | active days, streaks, heatmap | calendar days in `APP_TIMEZONE`; future events ignored |
| `recommendation.ts` | next step + reason | deterministic ordering; see [PRODUCT.md §4](./PRODUCT.md#4-recommend-next--how-the-one-top-course-is-chosen) |

Writes that must be atomic use transactions: enrollment (serializable; unique key is the final guard), session recording (conditional `+1` so progress never exceeds total), person creation (user + membership + goals), center creation (center + availability), transfer (serializable).

## 6. API

Responses are `{ "data": … }` or `{ "error": { "code", "message", "details?" } }`. Everything except `health` and `demo/identities` requires `X-Demo-User`.

| Method | Path | Access | Purpose |
| --- | --- | --- | --- |
| GET | `/api/health/live` | public | liveness, no database call (platform health checks) |
| GET | `/api/health` | public | readiness: liveness + DB (`200`/`503`) |
| GET | `/api/demo/identities` | public (demo) | selectable identities |
| GET | `/api/demo/context` | any | resolved identity + timezone |
| GET | `/api/skills` | any | skill catalog |
| GET | `/api/learners` | any | self, or own-center roster |
| GET | `/api/learners/:id` · `/dashboard` · `/courses` · `/enrollments` · `/skills` · `/goals` · `/roadmap` · `/recommendation` · `/eligible-courses` · `/activities?limit=` | self / own-center coach | learner views |
| POST | `/api/learners/:id/enrollments` | self | `{courseId}` → 201 · 404 · 409 `ENROLLMENT_CONFLICT` · 422 `NOT_ELIGIBLE` |
| POST | `/api/learners/:id/activities` | self | `{courseId, durationMinutes 1–600, completedLesson?}` → 201 · 404 · 409 |
| POST · DELETE | `/api/learners/:id/goals` · `/goals/:skillId` | self | manage goals (max 8) |
| POST | `/api/learners/:id/transfer` | coach of current center / org admin | `{targetCenterId}` → 200 · 403 · 404 · 409 |
| GET | `/api/coach/dashboard?search=&risk=` · `/coach/learners` | coach/admin | totals + prioritised roster |
| POST | `/api/coach/learners` | coach/admin | `{name, email, goalSkillIds[]}` → learner in own center · 409 duplicate email |
| GET | `/api/coach/learners/:id` · `/notes` | own-center coach | detail, notes |
| POST | `/api/coach/learners/:id/notes` | own-center coach | `{content 3–2000}` |
| GET | `/api/admin/overview` | admin | centers with counts + active people |
| POST | `/api/admin/people` | admin | `{name, email, role LEARNER/COACH, centerId, goalSkillIds[]}` |
| POST | `/api/admin/centers` | admin | `{name}` → center offering the whole catalog |

Status codes: 400 validation (field details), 401 no/unknown identity, 403 scope, 404 not found, 409 conflict, 422 ineligible or unknown skill, 429 rate limited, 500 generic (no internals).

## 7. Configuration

Every setting is an environment variable with a portable default; nothing machine-specific is hard-coded. `.env.example` lists them all with placeholders. Values are validated with Zod at boot; invalid settings stop startup with a message that never echoes secrets.

| Variable | Default | Purpose |
| --- | --- | --- |
| `DATABASE_URL` | **required** | pooled connection (Neon `-pooler` host, `pgbouncer=true`) |
| `DIRECT_URL` | **required** | direct connection for `prisma migrate` |
| `TEST_DATABASE_URL` | — | integration-test database, **wiped**; must differ from `DATABASE_URL` |
| `NODE_ENV` | `development` | `development` · `test` · `production` |
| `HOST` / `PORT` | `0.0.0.0` / `3000` | bind address and port (platforms inject `PORT`) |
| `DEMO_MODE` | `false` | `true` enables the demo identity header; otherwise protected routes return 401 |
| `APP_TIMEZONE` | `Asia/Kolkata` | calendar-day rules (active days, streaks) |
| `LOG_LEVEL` | `info` | pino level |
| `TRUST_PROXY` | `1` | reverse-proxy hops trusted for client IPs (rate limiting) |
| `RATE_LIMIT_PER_MINUTE` | `300` | API requests per IP per minute |
| `JSON_BODY_LIMIT` | `10kb` | max request body |
| `CATALOG_CACHE_TTL_SECONDS` | `60` | in-memory course catalog cache; `0` disables |
| `COMPRESSION_THRESHOLD_BYTES` | `1024` | only larger responses are gzip-compressed |
| `STATIC_DIR` | `client/dist` | location of the built client |
| `CLIENT_URL` | — | dev-only CORS for a separately hosted client |
| `SEED_ON_START` | `true` | production start runs the idempotent seed; `false` = faster cold start |
| `SEED_ORG_NAME` · `SEED_CENTER_NAME` · `SEED_EMAIL_DOMAIN` | `PathSaathi` · `PathSaathi Learning Hub` · `upskill.example` | names and demo email domain used when the seed first creates records |
| `CLIENT_PORT` · `API_PROXY_TARGET` | `5173` · `http://localhost:$PORT` | Vite dev server only |
| `E2E_BASE_URL` · `E2E_BROWSER_CHANNEL` · `E2E_READ_ONLY` · `E2E_EXPECT_SEED` | `http://localhost:3000` · bundled Chromium · `false` · `true` | end-to-end tests |

### Performance and cost choices

| Choice | Effect |
| --- | --- |
| `/api/health/live` (no DB) for platform health checks; `/api/health` (DB) for humans and monitoring | frequent checks never keep a scale-to-zero database awake |
| Catalog cache (TTL) on read paths; transactions always read fresh | removes 2 queries from most requests |
| Batched repository reads | fixed query count per request regardless of learner count (no N+1) |
| `SEED_ON_START=false` option | skips the seed step on cold starts |
| Route-level code splitting + vendor chunks | learners never download admin/coach screens; vendor chunks stay cached across deploys |
| Compression above 1 KB only | no CPU spent on tiny JSON |
| Logs without hostname, pid, headers, IPs or user agents | smaller logs, no device or personal data |

## 8. Local setup with Neon (same database service as deployment)

```mermaid
flowchart LR
    P["Neon project"] --> MB["main branch<br/>Vercel Production"]
    P --> PV["preview branch<br/>Vercel Preview"]
    P --> DV["dev branch<br/>local app"]
    P --> TS["test branch<br/>automated tests (wiped)"]
    DV -->|"DATABASE_URL + DIRECT_URL"| LOCAL["npm run dev"]
    TS -->|"TEST_DATABASE_URL"| TESTS["npm test"]
    MB -->|"Vercel Production secrets"| DEPLOY["Production app"]
    PV -->|"Vercel Preview secrets"| PREVIEW["Preview app"]
```

1. Create a Neon project in the region closest to the Vercel Function region. Create `preview`, `dev` and `test` branches from `main`.
2. `cp .env.example .env`. For the **dev** branch paste the pooled URL into `DATABASE_URL` and the direct URL into `DIRECT_URL`. Paste the **test** branch's direct URL into `TEST_DATABASE_URL`. Keep the query parameters shown in `.env.example`.
3. Install and run:

```bash
npm install
npm run db:check      # reachability + latency for each URL (credentials never printed)
npm run db:setup      # migrate + idempotent seed
npm run dev           # http://localhost:5173 (API on :3000 via the Vite proxy)
```

If `db:check` times out, the network probably blocks outbound port 5432. Point `.env` at a local PostgreSQL instead; nothing else changes.

Production-like run: `npm run build && npm start` → http://localhost:3000.

## 9. Migrations and seed

| Command | Use |
| --- | --- |
| `npm run db:migrate` | create/apply a migration while developing |
| `npm run db:migrate:deploy` | apply committed migrations (CI, deploy) |
| `npm run db:seed` | idempotent import of `data/seed/*.json` + demo coach and admin |
| `npx prisma migrate reset` | drop, migrate and re-seed a **dev** database |

The initial migration adds hand-written CHECK constraints and partial unique indexes that Prisma cannot express. The seed validates the files first (ids, consistency, prerequisite cycles), then upserts in one transaction. It never overwrites progress, activity, notes, new enrollments, goal edits, new people or moves.

## 10. Testing

```bash
npm test             # shared build → server (unit + integration) → client   (102 tests)
npm run typecheck    # server, client, shared and the E2E suite
npm run test:e2e     # Playwright against a running app                       (11 tests)
```

```mermaid
flowchart LR
    U["Unit: rules, recommendation,<br/>config, cache (49)"] --> I["Integration: real PostgreSQL,<br/>fixed clock (40)"] --> C["UI: React Testing Library (11)"] --> E["E2E: Playwright,<br/>desktop + 360 px phone (11)"]
```

| Suite | Tests | Covers |
| --- | --- | --- |
| `server/tests/unit/rules.test.ts` | 31 | progress, 79/80/100% skills, prerequisites (99%, unenrolled, multiple), graph validation, risk at 24/72/72h+1ms/none, active days and streaks in IST |
| `server/tests/unit/recommendation.test.ts` | 11 | seeded outcomes, ENROLL preference, never re-offering enrolled or blocked courses, availability, all-goals-met, determinism, reason consistency |
| `server/tests/unit/config-cache.test.ts` | 7 | env defaults/overrides, fail-fast without leaking secrets, seed settings, catalog cache TTL / disable / no caching of failures |
| `server/tests/integration/learner-api.test.ts` | 20 | seeded state, enrollment persist / duplicate / concurrent / ineligible / other learner, sessions, lesson cap, validation, goals, 401s, both health endpoints, headers, SPA vs API 404 |
| `server/tests/integration/multi-center.test.ts` | 12 | coach isolation, server-side filters, notes + recovery, transfer history, roster switch, DB single-active guard, seed idempotency, exact import |
| `server/tests/integration/people.test.ts` | 8 | coach adds learner (roster, identities, empty state, recommendation), duplicate email, unknown skill, validation, admin centers / people / move, admin-only and org scope |
| `server/tests/vercel-entry.test.ts` | 2 | root Vercel adapter exports the Express app without listening/connecting eagerly; health works and unknown API paths stay JSON |
| `client/src/test/app.test.tsx` | 7 | enroll → dashboard refresh, conflict toast, action visibility, read-only coach view, form validation, error retry |
| `client/src/test/people.test.tsx` | 3 | add-person dialog: coach vs admin payloads, validation, duplicate-email message |
| `client/src/test/identity-isolation.test.tsx` | 1 | switching identity never shows the previous coach's roster while loading (regression for a bug found in browser QA) |
| `e2e/learner.spec.ts` | 4 | health, seeded learners' rules and recommendations, new learner journey (empty → enroll → session → goal), role guards |
| `e2e/coach-admin.spec.ts` | 4 | risk-sorted roster, add learner + duplicate email + note, admin center/coach/move with visibility switch, role guard |
| `e2e/mobile.spec.ts` | 3 | 360 px: no horizontal overflow on every screen and dialog, drawer navigation, skip link, 404 |

Integration tests run against real PostgreSQL with a fixed clock (`2026-11-26T10:00+05:30`) and are skipped with a warning if `TEST_DATABASE_URL` is unset.

The E2E suite is safe to re-run against the same database: data-creating tests only touch people and centers they create with unique names. Use `E2E_READ_ONLY=true` against a shared deployment (3 tests skip), and `E2E_EXPECT_SEED=false` if the seeded learners have been modified. Locally, `E2E_BROWSER_CHANNEL=msedge` (or `chrome`) uses an installed browser; CI uses Playwright's bundled Chromium.

## 11. Deployment

### Live deployment: Render + Neon

**URL:** https://pathsaathi-upskill.onrender.com/ (defined by [`render.yaml`](../render.yaml))

```mermaid
flowchart LR
    GH["GitHub main"] -->|"auto-deploy"| RB["Render build<br/>build · migrate · seed"]
    RB --> D[("Neon PostgreSQL")]
    B["Browser"] --> W["Render web service<br/>Express: API + React app"]
    W --> D
```

| Setting | Value |
| --- | --- |
| Build | `npm run render:build` (install with dev deps, build, `prisma migrate deploy`, idempotent seed) |
| Start | `npm start` |
| Health check | `/api/health/live` (does not touch the database) |
| Env (dashboard, not committed) | `DATABASE_URL`, `DIRECT_URL` |
| Env (in `render.yaml`) | `NODE_ENV=production`, `DEMO_MODE=true`, `APP_TIMEZONE=Asia/Kolkata`, `NODE_VERSION=22` |

The free plan sleeps when idle, so the first request after a sleep takes about 30–60 s.

### Other options

- **Vercel:** root `server.ts` exports the Express app as a single Function, and `vercel.json` handles static files and SPA routing. Build with `npm run build`; run `npm run db:migrate:deploy` and `npm run db:seed` separately with the target database's `DIRECT_URL`. Use separate Neon branches for Production and Preview.
- **Docker:** the `Dockerfile` runs the same build and `scripts/start-prod.mjs`.

After any deploy, check `/api/health/live` (app) and `/api/health` (database).

## 12. Security

| Area | Control |
| --- | --- |
| Headers | Helmet CSP (`default-src 'self'`, no inline scripts, `frame-ancestors 'none'`), HSTS, nosniff, Referrer-Policy, Permissions-Policy |
| Input | Zod on every body/param/query; strict objects reject unknown fields; 10 kB JSON limit; email normalised to lower case |
| Authorization | server-side role + center checks on every route (§2); centers never taken from a coach's request body |
| Abuse | 300 req/min/IP on `/api` |
| Errors | uniform envelope; stack traces and SQL only in server logs |
| Logging | structured JSON (pino) with no hostname, pid, headers, IP addresses or user agents; only request id, method, URL, status and timing |
| Secrets | Vercel encrypted environment variables (Production and Preview scoped); `.env` is ignored and never packaged |
| Identity | ⚠️ demo header only. Production needs an identity provider (OIDC), sessions and audited authorization. Only `middleware/demoIdentity.ts` would change. |

## 13. Known limitations

| Limitation | Notes |
| --- | --- |
| A new enrollment shows *at risk* until the first session | `classifyRisk(null)` returns `AT_RISK` (`domain/risk.ts`). Fix: for courses that have not started, measure from `enrolledAt`. |
| API calls take about 1–4 s on free hosting; cold starts are slower | Free Render instance + Neon free compute. An always-on instance near the database fixes it. |
| An unknown learner id returns 403, not 404 | Access is checked first, so the API doesn't reveal which ids exist |
| Demo identity is not authentication | Deploy demo data only. Real sign-in replaces `middleware/demoIdentity.ts` only. |
| Seed history is sparse | One imported activity per enrollment; nothing is invented |
| No edit/delete for people, courses or notes; per-center course availability is not editable in the UI | Out of scope |
| Prisma does not track the hand-written constraints | Review generated migrations so they are not dropped |
| Rate limiter and catalog cache are in memory | Per instance; use a shared store when running more than one instance |
