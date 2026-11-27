# Upskill Dashboard: Assignment Report

| | |
| --- | --- |
| Repository | https://github.com/revanthsai8910/upskill-dashboard |
| Live app | https://pathsaathi-upskill.onrender.com/ |
| Stack | React, TypeScript, Express, Prisma, PostgreSQL (Neon), hosted on Render |

## 1. The brief

Build an internal learning dashboard. Learners set goals and take courses that have prerequisites. Coaches need a fast view of who is on track and who is at risk. Use a normalized database, add 2–3 useful features, and design for multiple centers.

## 2. Required features

| Requirement | What was built | Status |
| --- | --- | --- |
| Student picker: goals, earned skills, active days in the last 7 days | Identity switcher in the header; the Overview page shows all three | Done |
| My courses: % complete, on track / at risk (inactive > 3 days) | A card per course with a progress bar, status and risk badge | Done |
| Recommend next: one course and a short reason | One recommendation with a plain-language reason, based on goals and prerequisites | Done |
| Enroll and update the UI | Enroll button; the page refreshes straight away | Done |
| 3+ students; empty, loading and error states; works on a phone | 3 learners, plus a demo coach and admin; all three states handled; tested at phone width | Done |

## 3. Rules

| Rule | How it works | Example from the seed data |
| --- | --- | --- |
| A skill is earned at 80% | A course teaching the skill has ≥ 80% of its lessons done | JavaScript Essentials at 83% → JavaScript earned |
| A course is eligible only when its prerequisites are complete | Every prerequisite must be 100% done | React Basics stays locked while JavaScript Essentials is at 83% |
| At risk | No activity for more than 72 hours | All three learners (last active 53–60 days ago) |

```mermaid
flowchart TD
    P["Lessons done ÷ total lessons"] --> E{"80% or more?"}
    E -- yes --> S["Skills earned"]
    P --> C{"100%?"}
    C -- yes --> U["Next courses unlock"]
    C -- no --> L["Next courses stay locked"]
```

Recommendations on the seed data:

| Learner | Recommendation |
| --- | --- |
| Aisha | Continue JavaScript Essentials: 2 more lessons unlock React Basics |
| Rohan | Continue Building Dashboards: 7 more lessons earn the Dashboards skill |
| Priya | Continue User Research 101: 3 more lessons earn both goal skills |

## 4. Database and multi-center design

PostgreSQL with 13 normalized tables. The seed JSON files are imported once and are not the source of truth. Progress is stored as lesson counts and percentages are calculated.

```mermaid
erDiagram
    centers ||--o{ center_memberships : has
    users ||--o{ center_memberships : "belongs via"
    centers ||--o{ center_courses : offers
    courses ||--o{ center_courses : "offered at"
    courses ||--o{ course_prerequisites : requires
    courses ||--o{ course_skills : teaches
    users ||--o{ learner_goals : sets
    users ||--o{ enrollments : takes
    users ||--o{ learning_activities : logs
    users ||--o{ coach_notes : receives
```

| Shared across centers | Separate per center |
| --- | --- |
| People, courses, skills, prerequisites, learner goals | Memberships, the courses a center offers, coach notes |

- **A coach sees only their own center.** The server checks this on every request.
- **A learner can move centers.** The old membership is closed and a new one opened, and past activity keeps its original center.

Details: [database.md](database.md).

## 5. Add-ons

| Add-on | Who it helps | Why |
| --- | --- | --- |
| Goal roadmap | Learners | Shows the prerequisite path to each goal and what is blocking it |
| Activity and streaks | Learners and coaches | Log a study session; see active days, streaks and a 4-week calendar |
| Coach center | Coaches | Learners sorted by risk with the reason, search, filters, and follow-up notes |

## 6. Extras beyond the brief

- An admin page to add centers and people and to move learners, so the multi-center design can be tried in the app.
- Coaches can add learners, and learners can edit their goals.
- 113 automated tests (unit, integration, UI and end-to-end) running in GitHub Actions.
- Security basics: input validation, rate limiting and secure HTTP headers.
- The seed data is kept honest: no activity history is invented.

## 7. Not built, on purpose

| Not built | Reason |
| --- | --- |
| Course catalog or lesson content | Out of scope in the brief |
| Real login | Needs an identity provider; a demo switcher shows the roles instead |
| Notifications, badges, leaderboards, charts | They don't help the core job of spotting who is at risk |
| Editing or deleting records | Adds risk without much value at this stage |

## 8. Testing

**Automated:** 113 tests in total.

- 102 unit, integration and UI tests cover the rules at their exact limits (79%, 80%, 100%, 72 hours).
- 11 end-to-end tests run on desktop and phone sizes.

**Manual QA:** tested on the staging copy of the app with Claude. Staging runs the same build as production.

- Every percentage, skill and recommendation matched hand calculations from the seed data.
- Enroll, form validation, access rules, empty/loading/error states, and screen sizes from 375 px to 1920 px all work.

Issues found:

| Issue | Severity |
| --- | --- |
| A new enrollment shows *at risk* before the first session | Medium |
| API responses take 2–5 seconds on free hosting | Medium |
| A locked course still shows *Continue* | Low |
| The recommendation badge says *Prerequisites satisfied* next to "waiting on…" | Low |
| The identity dropdown is cut off at 375 px | Low |

QA result: **pass with minor issues**. No critical or high-severity defects.

## 9. Use of AI

- **GitHub Copilot:** used to develop the code.
- **Claude:** used for testing the live application.

## 10. Next steps

1. Fix the *at risk* status for new enrollments.
2. Move to faster hosting near the database.
3. Fix the three small UI issues.
4. Add real sign-in.
5. Add coach follow-up tasks with due dates.
