# ADR-001: PostgreSQL with Prisma

* **Status:** Accepted
* **Date:** 2026-11-26

## Context

Upskill's data is inherently relational: users belong to centers over time, courses depend on other courses, skills are shared across courses and goals, and enrollments/activities/notes reference all of them. The assessment weights database design at 30% and requires referential integrity, migrations and a free managed host.

## Decision

* Use **PostgreSQL** (Neon free tier in production, any PostgreSQL 14+ locally).
* Use **Prisma 6** for the typed client and versioned migrations.
* Add integrity rules Prisma cannot model (CHECK constraints, partial unique indexes) as hand-written SQL in the migration.
* Store progress as **lesson counts only**; every percentage is derived.
* Pin Prisma to **6.12.0**: newer 6.x releases pull a CLI dependency chain flagged by `npm audit` (high severity), and Prisma 7/8 require a driver-adapter migration that adds risk without product value for this scope.

## Consequences

* ✅ Foreign keys, unique constraints, CHECKs and partial indexes guarantee integrity even if application code has a bug (e.g. concurrent duplicate enrollments fail at the database).
* ✅ Strong typing from schema to API; migrations are reproducible in CI and on Render.
* ✅ Serializable transactions for multi-step writes (enrollment, transfer).
* ⚠️ Prisma does not know about the partial indexes/CHECKs; future generated migrations must be reviewed so they are not dropped (currently verified: diff is empty).
* ⚠️ Neon free tier suspends idle compute; first request after idle is slower.

## Alternatives considered

* **SQLite / localStorage** — explicitly disallowed and unsuitable for a hosted multi-user product.
* **Document store / JSON columns** — would lose FK integrity for the core relationships being assessed.
* **Raw SQL / query builder** — more control, but more boilerplate and no typed schema-to-client generation.
