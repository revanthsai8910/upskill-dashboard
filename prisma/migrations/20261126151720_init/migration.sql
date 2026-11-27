-- CreateEnum
CREATE TYPE "MembershipRole" AS ENUM ('LEARNER', 'COACH', 'ADMIN');

-- CreateEnum
CREATE TYPE "MembershipStatus" AS ENUM ('ACTIVE', 'INACTIVE');

-- CreateEnum
CREATE TYPE "ActivityType" AS ENUM ('SESSION_RECORDED', 'LESSON_COMPLETED');

-- CreateEnum
CREATE TYPE "ActivitySource" AS ENUM ('LEARNER', 'SEED_IMPORT');

-- CreateTable
CREATE TABLE "organizations" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "organizations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "centers" (
    "id" TEXT NOT NULL,
    "organizationId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "centers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "users" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "center_memberships" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "centerId" TEXT NOT NULL,
    "role" "MembershipRole" NOT NULL,
    "status" "MembershipStatus" NOT NULL DEFAULT 'ACTIVE',
    "joinedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "endedAt" TIMESTAMP(3),

    CONSTRAINT "center_memberships_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "skills" (
    "id" TEXT NOT NULL,
    "key" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT,

    CONSTRAINT "skills_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "courses" (
    "id" TEXT NOT NULL,
    "code" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "totalLessons" INTEGER NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "courses_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "course_skills" (
    "courseId" TEXT NOT NULL,
    "skillId" TEXT NOT NULL,

    CONSTRAINT "course_skills_pkey" PRIMARY KEY ("courseId","skillId")
);

-- CreateTable
CREATE TABLE "course_prerequisites" (
    "courseId" TEXT NOT NULL,
    "prerequisiteCourseId" TEXT NOT NULL,

    CONSTRAINT "course_prerequisites_pkey" PRIMARY KEY ("courseId","prerequisiteCourseId")
);

-- CreateTable
CREATE TABLE "center_courses" (
    "centerId" TEXT NOT NULL,
    "courseId" TEXT NOT NULL,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "center_courses_pkey" PRIMARY KEY ("centerId","courseId")
);

-- CreateTable
CREATE TABLE "learner_goals" (
    "id" TEXT NOT NULL,
    "learnerId" TEXT NOT NULL,
    "skillId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "learner_goals_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "enrollments" (
    "id" TEXT NOT NULL,
    "learnerId" TEXT NOT NULL,
    "courseId" TEXT NOT NULL,
    "centerId" TEXT NOT NULL,
    "enrolledAt" TIMESTAMP(3) NOT NULL,
    "completedLessons" INTEGER NOT NULL DEFAULT 0,
    "totalLessons" INTEGER NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "enrollments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "learning_activities" (
    "id" TEXT NOT NULL,
    "learnerId" TEXT NOT NULL,
    "centerId" TEXT NOT NULL,
    "courseId" TEXT,
    "activityType" "ActivityType" NOT NULL,
    "source" "ActivitySource" NOT NULL DEFAULT 'LEARNER',
    "durationMinutes" INTEGER,
    "occurredAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "learning_activities_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "coach_notes" (
    "id" TEXT NOT NULL,
    "coachId" TEXT NOT NULL,
    "learnerId" TEXT NOT NULL,
    "centerId" TEXT NOT NULL,
    "content" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "coach_notes_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "organizations_slug_key" ON "organizations"("slug");

-- CreateIndex
CREATE INDEX "centers_organizationId_idx" ON "centers"("organizationId");

-- CreateIndex
CREATE UNIQUE INDEX "centers_organizationId_slug_key" ON "centers"("organizationId", "slug");

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE INDEX "center_memberships_centerId_role_status_idx" ON "center_memberships"("centerId", "role", "status");

-- CreateIndex
CREATE INDEX "center_memberships_userId_status_idx" ON "center_memberships"("userId", "status");

-- CreateIndex
CREATE UNIQUE INDEX "skills_key_key" ON "skills"("key");

-- CreateIndex
CREATE UNIQUE INDEX "courses_code_key" ON "courses"("code");

-- CreateIndex
CREATE INDEX "course_skills_skillId_idx" ON "course_skills"("skillId");

-- CreateIndex
CREATE INDEX "course_prerequisites_prerequisiteCourseId_idx" ON "course_prerequisites"("prerequisiteCourseId");

-- CreateIndex
CREATE INDEX "center_courses_courseId_idx" ON "center_courses"("courseId");

-- CreateIndex
CREATE INDEX "learner_goals_skillId_idx" ON "learner_goals"("skillId");

-- CreateIndex
CREATE UNIQUE INDEX "learner_goals_learnerId_skillId_key" ON "learner_goals"("learnerId", "skillId");

-- CreateIndex
CREATE INDEX "enrollments_courseId_idx" ON "enrollments"("courseId");

-- CreateIndex
CREATE INDEX "enrollments_centerId_courseId_idx" ON "enrollments"("centerId", "courseId");

-- CreateIndex
CREATE UNIQUE INDEX "enrollments_learnerId_courseId_key" ON "enrollments"("learnerId", "courseId");

-- CreateIndex
CREATE INDEX "learning_activities_learnerId_occurredAt_idx" ON "learning_activities"("learnerId", "occurredAt");

-- CreateIndex
CREATE INDEX "learning_activities_learnerId_courseId_occurredAt_idx" ON "learning_activities"("learnerId", "courseId", "occurredAt");

-- CreateIndex
CREATE INDEX "learning_activities_centerId_occurredAt_idx" ON "learning_activities"("centerId", "occurredAt");

-- CreateIndex
CREATE INDEX "coach_notes_learnerId_centerId_createdAt_idx" ON "coach_notes"("learnerId", "centerId", "createdAt");

-- CreateIndex
CREATE INDEX "coach_notes_coachId_idx" ON "coach_notes"("coachId");

-- CreateIndex
CREATE INDEX "coach_notes_centerId_idx" ON "coach_notes"("centerId");

-- AddForeignKey
ALTER TABLE "centers" ADD CONSTRAINT "centers_organizationId_fkey" FOREIGN KEY ("organizationId") REFERENCES "organizations"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "center_memberships" ADD CONSTRAINT "center_memberships_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "center_memberships" ADD CONSTRAINT "center_memberships_centerId_fkey" FOREIGN KEY ("centerId") REFERENCES "centers"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "course_skills" ADD CONSTRAINT "course_skills_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "courses"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "course_skills" ADD CONSTRAINT "course_skills_skillId_fkey" FOREIGN KEY ("skillId") REFERENCES "skills"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "course_prerequisites" ADD CONSTRAINT "course_prerequisites_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "courses"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "course_prerequisites" ADD CONSTRAINT "course_prerequisites_prerequisiteCourseId_fkey" FOREIGN KEY ("prerequisiteCourseId") REFERENCES "courses"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "center_courses" ADD CONSTRAINT "center_courses_centerId_fkey" FOREIGN KEY ("centerId") REFERENCES "centers"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "center_courses" ADD CONSTRAINT "center_courses_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "courses"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "learner_goals" ADD CONSTRAINT "learner_goals_learnerId_fkey" FOREIGN KEY ("learnerId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "learner_goals" ADD CONSTRAINT "learner_goals_skillId_fkey" FOREIGN KEY ("skillId") REFERENCES "skills"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_learnerId_fkey" FOREIGN KEY ("learnerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "courses"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_centerId_fkey" FOREIGN KEY ("centerId") REFERENCES "centers"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "enrollments" ADD CONSTRAINT "enrollments_centerId_courseId_fkey" FOREIGN KEY ("centerId", "courseId") REFERENCES "center_courses"("centerId", "courseId") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "learning_activities" ADD CONSTRAINT "learning_activities_learnerId_fkey" FOREIGN KEY ("learnerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "learning_activities" ADD CONSTRAINT "learning_activities_centerId_fkey" FOREIGN KEY ("centerId") REFERENCES "centers"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "learning_activities" ADD CONSTRAINT "learning_activities_courseId_fkey" FOREIGN KEY ("courseId") REFERENCES "courses"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "coach_notes" ADD CONSTRAINT "coach_notes_coachId_fkey" FOREIGN KEY ("coachId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "coach_notes" ADD CONSTRAINT "coach_notes_learnerId_fkey" FOREIGN KEY ("learnerId") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "coach_notes" ADD CONSTRAINT "coach_notes_centerId_fkey" FOREIGN KEY ("centerId") REFERENCES "centers"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


-- ---------------------------------------------------------------------------
-- Integrity rules not expressible in the Prisma schema language.
-- Hand-written; see docs/database.md#database-enforced-invariants.
-- ---------------------------------------------------------------------------

-- A course can never be its own prerequisite (cycles are rejected by the import validator).
ALTER TABLE "course_prerequisites"
  ADD CONSTRAINT "course_prerequisites_not_self" CHECK ("courseId" <> "prerequisiteCourseId");

-- Lesson counts: total must be positive; completed within [0, total]. Percentages are derived.
ALTER TABLE "courses"
  ADD CONSTRAINT "courses_total_lessons_positive" CHECK ("totalLessons" > 0);
ALTER TABLE "enrollments"
  ADD CONSTRAINT "enrollments_total_lessons_positive" CHECK ("totalLessons" > 0),
  ADD CONSTRAINT "enrollments_completed_lessons_range" CHECK ("completedLessons" >= 0 AND "completedLessons" <= "totalLessons");

-- Session durations must be plausible when recorded (imported events have none).
ALTER TABLE "learning_activities"
  ADD CONSTRAINT "learning_activities_duration_range" CHECK ("durationMinutes" IS NULL OR ("durationMinutes" BETWEEN 1 AND 600));

-- Membership lifecycle: ACTIVE rows have no end date; INACTIVE rows must record when they ended.
ALTER TABLE "center_memberships"
  ADD CONSTRAINT "center_memberships_status_end_consistent" CHECK (
    ("status" = 'ACTIVE' AND "endedAt" IS NULL) OR ("status" = 'INACTIVE' AND "endedAt" IS NOT NULL)
  ),
  ADD CONSTRAINT "center_memberships_end_after_join" CHECK ("endedAt" IS NULL OR "endedAt" >= "joinedAt");

-- A learner belongs to at most ONE center at a time (history rows are INACTIVE and unaffected).
CREATE UNIQUE INDEX "center_memberships_one_active_learner_center"
  ON "center_memberships" ("userId") WHERE "role" = 'LEARNER' AND "status" = 'ACTIVE';

-- No duplicate active role assignments for the same user in the same center.
CREATE UNIQUE INDEX "center_memberships_one_active_role_per_center"
  ON "center_memberships" ("userId", "centerId", "role") WHERE "status" = 'ACTIVE';

-- Coach notes must contain text and stay within the API limit.
ALTER TABLE "coach_notes"
  ADD CONSTRAINT "coach_notes_content_length" CHECK (char_length(btrim("content")) BETWEEN 3 AND 2000);
