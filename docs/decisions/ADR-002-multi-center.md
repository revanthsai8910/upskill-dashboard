# ADR-002: Multi-center model — global users, time-bound memberships, shared catalog, center snapshots

* **Status:** Accepted
* **Date:** 2026-11-26

## Context

PathSaathi starts with one learning center but must support many without schema changes. Learners can move between centers; coaches must only see their own center's learners; historical reporting must remain truthful.

## Decisions

### 1. Users and center memberships are separate

`users` is a global identity (name, email). Role and center live on `center_memberships(userId, centerId, role, status, joinedAt, endedAt)`.

* A learner moving centers keeps **one** user row — no duplicate identities, goals or history.
* Membership history is preserved by **ending** rows (`INACTIVE` + `endedAt`), never deleting or rewriting them.
* A person could be a coach in one center and a learner in another without schema changes.
* A partial unique index guarantees at most one ACTIVE learner membership per user.

### 2. Course catalog and skills are shared

`courses`, `skills`, `course_skills` and `course_prerequisites` are organization-wide. `center_courses(centerId, courseId, isActive)` controls *availability* per center.

* No duplicated course rows per center → one source of truth for titles, skills and prerequisites.
* Enabling/disabling a course at a center is a single flag.
* A composite FK from `enrollments(centerId, courseId)` to `center_courses` guarantees a learner can only be enrolled in a course their center offered at the time.

### 3. Enrollments and activities retain center context

`enrollments.centerId` and `learning_activities.centerId` are **snapshots** of where the event happened.

* Transfers never rewrite them, so "what happened at Center A" remains correct after a learner leaves.
* New activities use the learner's current active center.
* Coach notes are scoped by `centerId`; a new center's coaches see the learner's learning history (it belongs to the learner) but not the previous center's private notes.

### 4. Scoping is enforced server-side

Coach queries start from `center_memberships WHERE centerId = coach.centerId AND role = 'LEARNER' AND status = 'ACTIVE'`. Every learner-specific coach endpoint re-checks that membership before reading or writing.

## Consequences

* ✅ Adding a center is an INSERT; no code or schema changes.
* ✅ Transfer is a two-row transactional change (tested: history preserved, rosters switch, new events use the new center).
* ⚠️ Learner goals are global (personal) rather than per-center — a deliberate choice; documented.
* ⚠️ No center-management UI is provided (out of scope); the transfer API is implemented and tested.
