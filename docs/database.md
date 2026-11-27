# Database design

Upskill uses **PostgreSQL** with **Prisma** migrations. The schema lives in [`prisma/schema.prisma`](../prisma/schema.prisma); the versioned SQL is in [`prisma/migrations/`](../prisma/migrations/). Everything relational is modelled relationally — there are **no JSON columns**.

## 1. Entity-relationship diagram

```mermaid
erDiagram
    organizations ||--o{ centers : "has"
    centers ||--o{ center_memberships : "has"
    users ||--o{ center_memberships : "holds (over time)"
    centers ||--o{ center_courses : "offers"
    courses ||--o{ center_courses : "offered at"
    courses ||--o{ course_skills : "teaches"
    skills ||--o{ course_skills : "taught by"
    courses ||--o{ course_prerequisites : "requires (courseId)"
    courses ||--o{ course_prerequisites : "unlocks (prerequisiteCourseId)"
    users ||--o{ learner_goals : "sets"
    skills ||--o{ learner_goals : "target of"
    users ||--o{ enrollments : "learner"
    courses ||--o{ enrollments : "enrolled in"
    centers ||--o{ enrollments : "created at (snapshot)"
    center_courses ||--o{ enrollments : "composite FK"
    users ||--o{ learning_activities : "learner"
    centers ||--o{ learning_activities : "occurred at (snapshot)"
    courses |o--o{ learning_activities : "about (optional)"
    users ||--o{ coach_notes : "coach (author)"
    users ||--o{ coach_notes : "learner (subject)"
    centers ||--o{ coach_notes : "scoped to"

    organizations {
        text id PK
        text name
        text slug UK
        timestamp createdAt
        timestamp updatedAt
    }
    centers {
        text id PK
        text organizationId FK
        text name
        text slug "UK(organizationId, slug)"
        timestamp createdAt
        timestamp updatedAt
    }
    users {
        text id PK
        text name
        text email UK
        timestamp createdAt
        timestamp updatedAt
    }
    center_memberships {
        text id PK
        text userId FK
        text centerId FK
        enum role "LEARNER | COACH | ADMIN"
        enum status "ACTIVE | INACTIVE"
        timestamp joinedAt
        timestamp endedAt "NULL while ACTIVE"
    }
    skills {
        text id PK
        text key UK
        text name
        text description "nullable"
    }
    courses {
        text id PK
        text code UK "source id e.g. c1"
        text title
        text description "nullable"
        int totalLessons "CHECK > 0"
        timestamp createdAt
        timestamp updatedAt
    }
    course_skills {
        text courseId PK, FK
        text skillId PK, FK
    }
    course_prerequisites {
        text courseId PK, FK
        text prerequisiteCourseId PK, FK "CHECK <> courseId"
    }
    center_courses {
        text centerId PK, FK
        text courseId PK, FK
        boolean isActive
        timestamp createdAt
    }
    learner_goals {
        text id PK
        text learnerId FK "UK(learnerId, skillId)"
        text skillId FK
        timestamp createdAt
    }
    enrollments {
        text id PK
        text learnerId FK "UK(learnerId, courseId)"
        text courseId FK
        text centerId FK "snapshot"
        timestamp enrolledAt
        int completedLessons "CHECK 0..totalLessons"
        int totalLessons "CHECK > 0"
        timestamp createdAt
        timestamp updatedAt
    }
    learning_activities {
        text id PK
        text learnerId FK
        text centerId FK "snapshot"
        text courseId FK "nullable"
        enum activityType "SESSION_RECORDED | LESSON_COMPLETED"
        enum source "LEARNER | SEED_IMPORT"
        int durationMinutes "nullable, CHECK 1..600"
        timestamp occurredAt
        timestamp createdAt
    }
    coach_notes {
        text id PK
        text coachId FK
        text learnerId FK
        text centerId FK
        text content "CHECK 3..2000 chars"
        timestamp createdAt
        timestamp updatedAt
    }
```

## 2. Shared vs center-specific data

| Scope | Entities | Why |
| --- | --- | --- |
| **Global / shared** | `organizations`, `users`, `skills`, `courses`, `course_skills`, `course_prerequisites`, `learner_goals` | One catalog and one identity per person across all centers. A learner's goals are personal and follow them between centers. |
| **Center-scoped** | `centers`, `center_memberships`, `center_courses`, `coach_notes` | Who belongs where (over time), what each center offers, and interventions recorded by that center's coaches. |
| **Center snapshot** (historical) | `enrollments.centerId`, `learning_activities.centerId` | Records *where* the event happened. Never rewritten on transfer, so reporting per center stays correct over time. |

## 3. Database-enforced invariants

Integrity never relies solely on application code. Rules Prisma cannot express are added as hand-written SQL in the initial migration.

| Rule | Mechanism |
| --- | --- |
| No duplicate enrollment | `UNIQUE (learnerId, courseId)` on `enrollments` |
| Enrollment course must be offered by the enrolling center | Composite FK `enrollments(centerId, courseId) → center_courses(centerId, courseId)` |
| Lesson counts are valid; progress cannot exceed total | `CHECK totalLessons > 0`, `CHECK completedLessons BETWEEN 0 AND totalLessons` |
| A course is never its own prerequisite | `CHECK courseId <> prerequisiteCourseId` (cycles rejected by the import validator) |
| A learner has at most one active center | Partial unique index `ON center_memberships(userId) WHERE role='LEARNER' AND status='ACTIVE'` |
| No duplicate active role in a center | Partial unique index `ON (userId, centerId, role) WHERE status='ACTIVE'` |
| Membership lifecycle is consistent | `CHECK (ACTIVE ⇔ endedAt IS NULL)`, `CHECK endedAt >= joinedAt` |
| Plausible session durations | `CHECK durationMinutes IS NULL OR durationMinutes BETWEEN 1 AND 600` |
| Notes have meaningful, bounded content | `CHECK char_length(btrim(content)) BETWEEN 3 AND 2000` |
| One goal per skill per learner; one skill per course link | `UNIQUE (learnerId, skillId)`, composite PKs on join tables |

> **Note for future migrations:** Prisma does not model partial indexes or CHECK constraints. `prisma migrate diff` against this schema currently produces an empty migration (verified), but review generated SQL to make sure it never drops these objects.

## 4. Deletion behaviour

| Relationship | On delete | Reason |
| --- | --- | --- |
| Course → `course_skills`, `course_prerequisites(courseId)` | Cascade | Pure link rows owned by the course |
| Course ← enrollments / activities / center_courses / used as a prerequisite | **Restrict** | Never silently lose learning history or break other courses |
| Skill ← course_skills / learner_goals | Restrict | Skills are referenced catalog data |
| Center → center_courses | Cascade | Availability rows only |
| Center ← memberships / enrollments / activities / notes | Restrict | Historical records must survive |
| User → memberships, goals | Cascade | Belong only to that identity |
| User ← enrollments / activities / notes | Restrict | Prevent accidental erasure of history (GDPR erasure would be an explicit, audited process) |
| Organization ← centers | Restrict | |

## 5. Indexes (beyond PKs / uniques)

| Index | Serves |
| --- | --- |
| `center_memberships(centerId, role, status)` | Coach roster: active learners of a center |
| `center_memberships(userId, status)` | Identity resolution, transfer |
| `learning_activities(learnerId, occurredAt)` | Latest activity, streaks, feeds |
| `learning_activities(learnerId, courseId, occurredAt)` | Per-course latest activity (course risk) |
| `learning_activities(centerId, occurredAt)` | Center-level reporting |
| `enrollments(courseId)`, `enrollments(centerId, courseId)` | Course/center lookups, composite FK |
| `coach_notes(learnerId, centerId, createdAt)` | Notes timeline + "activity since last note" |
| FK-side indexes on all join tables | Reverse lookups (e.g. which courses teach a skill) |

## 6. Mapping the supplied seed files

| File | Becomes |
| --- | --- |
| `students.json` | `users` (ids `s1..s3` preserved), `center_memberships` (LEARNER, initial center), `learner_goals` |
| `courses.json` | `courses` (`id` and `code` = source id), `skills` (from `skillsTaught` + goals), `course_skills`, `course_prerequisites`, `center_courses` |
| `enrollments.json` | `enrollments.enrolledAt` (exact), `centerId` = initial center |
| `progress.json` | `enrollments.completedLessons/totalLessons` (exact); **one** `learning_activities` row per record at the exact `lastActiveAt` (`source = SEED_IMPORT`) |
| *(not from files)* | 1 organization, 1 initial center, a demo coach (`coach-1`, COACH) and a demo admin (`admin-1`, ADMIN), both with ACTIVE memberships in the initial center |

`courses.totalLessons` (catalog lesson count, used for *new* enrollments) is derived from `progress.json`. The importer verifies each course has exactly one consistent value and refuses to run otherwise. Skill display names are derived from keys (`user-research` → "User Research"); demo e-mail addresses use the reserved `.example` domain.

The seed is **idempotent** (`upsert … update: {}` / `createMany … skipDuplicates`): it creates missing rows but never overwrites progress, activities, notes, enrollments, goals edited in the app, or memberships changed by a transfer. Goals are only imported when the learner is first created, so a learner's later edits are respected.
