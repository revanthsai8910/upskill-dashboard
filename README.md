# Upskill

A learning dashboard for PathSaathi. Learners see their goals, progress and the one course to take next. Coaches see who is on track and who is at risk.

**Live demo:** https://pathsaathi-upskill.onrender.com/
The app runs on free hosting, so the first load after a quiet period can take up to a minute.

## Documentation

| Document | What's in it |
| --- | --- |
| [Product README](docs/PRODUCT.md) | Users, rules, screens, add-ons, what we chose not to build |
| [Technical README](docs/TECHNICAL.md) | Architecture, API, setup, testing, deployment |
| [Database](docs/database.md) | Tables, keys, relationships, multi-center design |
| [Assignment report](docs/ASSIGNMENT_REPORT.md) | Brief vs. delivered, extras, testing results |
| [Decisions](docs/decisions/) | Why we chose the database, multi-center model and recommendation logic |

## Try it

The header has a **Demo identity** switcher. It is for the demo only and is not a login.

1. **Aisha Rahman**: Overview shows her goals, earned skills, active days and the next step: *Finish JavaScript Essentials to unlock React Basics*.
2. **My Courses**: progress for each course, at-risk badges, and courses she can enroll in.
3. **Demo Coach**: every learner, sorted with the longest-inactive first.
4. **Demo Admin**: centers and people, and moving a learner to another center.

Every seeded learner shows as at risk. That is expected: their last activity in the seed data is from September and October 2026.

## How it works

```mermaid
flowchart LR
    L(("Learner")) --> APP["React app"]
    C(("Coach")) --> APP
    A(("Admin")) --> APP
    APP -->|"/api"| API["Express API<br/>business rules"]
    API --> DB[("PostgreSQL")]
```

- **Skill earned:** a course that teaches it is at least 80% complete.
- **Eligible course:** every prerequisite is 100% complete.
- **At risk:** no learning activity for more than 3 days.

## Screenshots

| Learner | Coach |
| --- | --- |
| ![Learner overview](docs/screenshots/learner-overview.png) | ![Coach center](docs/screenshots/coach-dashboard.png) |

## Run locally

You need Node 22.12+ and PostgreSQL 14+.

```bash
cp .env.example .env     # add your database URLs
npm install
npm run db:setup         # create tables and load the seed data
npm run dev              # http://localhost:5173
npm test                 # unit, integration and UI tests
```

## Tech stack

React, TypeScript, Tailwind CSS, Express, Prisma, PostgreSQL (Neon), Vitest, Playwright, GitHub Actions, Render.

## Use of AI

- **GitHub Copilot:** used to develop the code.
- **Claude:** used for testing the live application.
