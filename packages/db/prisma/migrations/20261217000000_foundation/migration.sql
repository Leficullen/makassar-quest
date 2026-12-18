-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "Role" AS ENUM ('TOURIST', 'DEMO_MERCHANT');

-- CreateEnum
CREATE TYPE "RecognitionStatus" AS ENUM ('PENDING', 'READY', 'CONFIRMED', 'FAILED', 'EXPIRED');

-- CreateEnum
CREATE TYPE "RecognitionSource" AS ENUM ('AI', 'MANUAL');

-- CreateEnum
CREATE TYPE "VoucherStatus" AS ENUM ('CLAIMED', 'REDEEMED');

-- CreateTable
CREATE TABLE "user" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "emailVerified" BOOLEAN NOT NULL DEFAULT false,
    "image" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "role" "Role" NOT NULL DEFAULT 'TOURIST',
    "merchant_id" UUID,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "active" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "user_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "session" (
    "id" TEXT NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "token" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    "ipAddress" TEXT,
    "userAgent" TEXT,
    "userId" UUID NOT NULL,

    CONSTRAINT "session_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "account" (
    "id" TEXT NOT NULL,
    "accountId" TEXT NOT NULL,
    "providerId" TEXT NOT NULL,
    "userId" UUID NOT NULL,
    "accessToken" TEXT,
    "refreshToken" TEXT,
    "idToken" TEXT,
    "accessTokenExpiresAt" TIMESTAMP(3),
    "refreshTokenExpiresAt" TIMESTAMP(3),
    "scope" TEXT,
    "password" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "account_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "verification" (
    "id" TEXT NOT NULL,
    "identifier" TEXT NOT NULL,
    "value" TEXT NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "verification_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "preference" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "interests" TEXT[],
    "duration_minutes" INTEGER,
    "budget_max_idr" INTEGER,
    "area" TEXT,
    "traveler_type" TEXT,
    "party_type" TEXT,
    "travel_style" TEXT,

    CONSTRAINT "preference_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "merchant" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "area" TEXT,
    "description" TEXT NOT NULL,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "active" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "merchant_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "category" (
    "code" TEXT NOT NULL,
    "label" TEXT NOT NULL,
    "sort_order" INTEGER NOT NULL,

    CONSTRAINT "category_pkey" PRIMARY KEY ("code")
);

-- CreateTable
CREATE TABLE "experience" (
    "id" UUID NOT NULL,
    "category_code" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "area" TEXT,
    "latitude" DOUBLE PRECISION,
    "longitude" DOUBLE PRECISION,
    "duration_minutes" INTEGER,
    "price_min_idr" INTEGER,
    "price_max_idr" INTEGER,
    "image_asset" TEXT,
    "recognition_hint" TEXT,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "experience_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "collectible" (
    "id" UUID NOT NULL,
    "experience_id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "collection" TEXT NOT NULL,
    "asset_key" TEXT,

    CONSTRAINT "collectible_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "recognition" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "candidate_ids" JSONB NOT NULL,
    "status" "RecognitionStatus" NOT NULL DEFAULT 'PENDING',
    "source" "RecognitionSource" NOT NULL,
    "staging_ref" TEXT,
    "confirmed_experience_id" UUID,
    "expires_at" TIMESTAMPTZ NOT NULL,
    "failure_code" TEXT,

    CONSTRAINT "recognition_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "memory" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "experience_id" UUID NOT NULL,
    "recognition_id" UUID NOT NULL,
    "private_media_ref" TEXT NOT NULL,
    "captured_at" TIMESTAMPTZ NOT NULL,
    "source" "RecognitionSource" NOT NULL,

    CONSTRAINT "memory_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "passport_stamp" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "collectible_id" UUID NOT NULL,
    "first_memory_id" UUID NOT NULL,
    "collected_at" TIMESTAMPTZ NOT NULL,

    CONSTRAINT "passport_stamp_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "checkin_challenge" (
    "id" UUID NOT NULL,
    "experience_id" UUID NOT NULL,
    "code_hash" TEXT NOT NULL,
    "opens_at" TIMESTAMPTZ NOT NULL,
    "expires_at" TIMESTAMPTZ NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "checkin_challenge_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "verified_visit" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "experience_id" UUID NOT NULL,
    "challenge_id" UUID NOT NULL,
    "verified_at" TIMESTAMPTZ NOT NULL,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "verified_visit_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "campaign" (
    "id" UUID NOT NULL,
    "merchant_id" UUID NOT NULL,
    "title" TEXT NOT NULL,
    "discount_percent" INTEGER NOT NULL,
    "min_spend_idr" INTEGER NOT NULL,
    "quota_total" INTEGER NOT NULL,
    "quota_remaining" INTEGER NOT NULL,
    "starts_at" TIMESTAMPTZ NOT NULL,
    "ends_at" TIMESTAMPTZ NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "campaign_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "campaign_requirement" (
    "id" UUID NOT NULL,
    "campaign_id" UUID NOT NULL,
    "experience_id" UUID NOT NULL,

    CONSTRAINT "campaign_requirement_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "voucher" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "campaign_id" UUID NOT NULL,
    "token_hash" TEXT NOT NULL,
    "token_ciphertext" TEXT NOT NULL,
    "status" "VoucherStatus" NOT NULL DEFAULT 'CLAIMED',
    "claimed_at" TIMESTAMPTZ NOT NULL,
    "expires_at" TIMESTAMPTZ NOT NULL,
    "redeemed_at" TIMESTAMPTZ,

    CONSTRAINT "voucher_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "redemption" (
    "id" UUID NOT NULL,
    "voucher_id" UUID NOT NULL,
    "actor_user_id" UUID NOT NULL,
    "redeemed_at" TIMESTAMPTZ NOT NULL,

    CONSTRAINT "redemption_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "idempotency" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "action" TEXT NOT NULL,
    "key" TEXT NOT NULL,
    "request_hash" TEXT NOT NULL,
    "resource_id" UUID,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "idempotency_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_event" (
    "id" UUID NOT NULL,
    "user_id" UUID,
    "type" TEXT NOT NULL,
    "entity_id" UUID,
    "category_code" TEXT,
    "is_demo" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "metadata" JSONB,

    CONSTRAINT "audit_event_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "user_email_key" ON "user"("email");

-- CreateIndex
CREATE INDEX "session_userId_idx" ON "session"("userId");

-- CreateIndex
CREATE UNIQUE INDEX "session_token_key" ON "session"("token");

-- CreateIndex
CREATE INDEX "account_userId_idx" ON "account"("userId");

-- CreateIndex
CREATE UNIQUE INDEX "account_providerId_accountId_key" ON "account"("providerId", "accountId");

-- CreateIndex
CREATE INDEX "verification_identifier_idx" ON "verification"("identifier");

-- CreateIndex
CREATE UNIQUE INDEX "preference_user_id_key" ON "preference"("user_id");

-- CreateIndex
CREATE INDEX "merchant_active_idx" ON "merchant"("active");

-- CreateIndex
CREATE INDEX "experience_category_code_active_idx" ON "experience"("category_code", "active");

-- CreateIndex
CREATE UNIQUE INDEX "collectible_experience_id_key" ON "collectible"("experience_id");

-- CreateIndex
CREATE INDEX "recognition_user_id_idx" ON "recognition"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "memory_recognition_id_key" ON "memory"("recognition_id");

-- CreateIndex
CREATE INDEX "memory_user_id_captured_at_idx" ON "memory"("user_id", "captured_at");

-- CreateIndex
CREATE UNIQUE INDEX "memory_id_user_id_key" ON "memory"("id", "user_id");

-- CreateIndex
CREATE UNIQUE INDEX "passport_stamp_first_memory_id_key" ON "passport_stamp"("first_memory_id");

-- CreateIndex
CREATE UNIQUE INDEX "passport_stamp_first_memory_id_user_id_key" ON "passport_stamp"("first_memory_id", "user_id");

-- CreateIndex
CREATE UNIQUE INDEX "passport_stamp_user_id_collectible_id_key" ON "passport_stamp"("user_id", "collectible_id");

-- CreateIndex
CREATE UNIQUE INDEX "checkin_challenge_code_hash_key" ON "checkin_challenge"("code_hash");

-- CreateIndex
CREATE UNIQUE INDEX "checkin_challenge_id_experience_id_key" ON "checkin_challenge"("id", "experience_id");

-- CreateIndex
CREATE UNIQUE INDEX "verified_visit_user_id_experience_id_key" ON "verified_visit"("user_id", "experience_id");

-- CreateIndex
CREATE UNIQUE INDEX "campaign_requirement_campaign_id_experience_id_key" ON "campaign_requirement"("campaign_id", "experience_id");

-- CreateIndex
CREATE UNIQUE INDEX "voucher_token_hash_key" ON "voucher"("token_hash");

-- CreateIndex
CREATE UNIQUE INDEX "voucher_user_id_campaign_id_key" ON "voucher"("user_id", "campaign_id");

-- CreateIndex
CREATE UNIQUE INDEX "redemption_voucher_id_key" ON "redemption"("voucher_id");

-- CreateIndex
CREATE INDEX "redemption_actor_user_id_redeemed_at_idx" ON "redemption"("actor_user_id", "redeemed_at");

-- CreateIndex
CREATE UNIQUE INDEX "idempotency_user_id_action_key_key" ON "idempotency"("user_id", "action", "key");

-- CreateIndex
CREATE INDEX "audit_event_type_created_at_idx" ON "audit_event"("type", "created_at");

-- AddForeignKey
ALTER TABLE "user" ADD CONSTRAINT "user_merchant_id_fkey" FOREIGN KEY ("merchant_id") REFERENCES "merchant"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session" ADD CONSTRAINT "session_userId_fkey" FOREIGN KEY ("userId") REFERENCES "user"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "account" ADD CONSTRAINT "account_userId_fkey" FOREIGN KEY ("userId") REFERENCES "user"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "preference" ADD CONSTRAINT "preference_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "experience" ADD CONSTRAINT "experience_category_code_fkey" FOREIGN KEY ("category_code") REFERENCES "category"("code") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "collectible" ADD CONSTRAINT "collectible_experience_id_fkey" FOREIGN KEY ("experience_id") REFERENCES "experience"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "recognition" ADD CONSTRAINT "recognition_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "recognition" ADD CONSTRAINT "recognition_confirmed_experience_id_fkey" FOREIGN KEY ("confirmed_experience_id") REFERENCES "experience"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "memory" ADD CONSTRAINT "memory_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "memory" ADD CONSTRAINT "memory_experience_id_fkey" FOREIGN KEY ("experience_id") REFERENCES "experience"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "memory" ADD CONSTRAINT "memory_recognition_id_fkey" FOREIGN KEY ("recognition_id") REFERENCES "recognition"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "passport_stamp" ADD CONSTRAINT "passport_stamp_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "passport_stamp" ADD CONSTRAINT "passport_stamp_collectible_id_fkey" FOREIGN KEY ("collectible_id") REFERENCES "collectible"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "passport_stamp" ADD CONSTRAINT "passport_stamp_first_memory_id_user_id_fkey" FOREIGN KEY ("first_memory_id", "user_id") REFERENCES "memory"("id", "user_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "checkin_challenge" ADD CONSTRAINT "checkin_challenge_experience_id_fkey" FOREIGN KEY ("experience_id") REFERENCES "experience"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "verified_visit" ADD CONSTRAINT "verified_visit_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "verified_visit" ADD CONSTRAINT "verified_visit_experience_id_fkey" FOREIGN KEY ("experience_id") REFERENCES "experience"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "verified_visit" ADD CONSTRAINT "verified_visit_challenge_id_experience_id_fkey" FOREIGN KEY ("challenge_id", "experience_id") REFERENCES "checkin_challenge"("id", "experience_id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "campaign" ADD CONSTRAINT "campaign_merchant_id_fkey" FOREIGN KEY ("merchant_id") REFERENCES "merchant"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "campaign_requirement" ADD CONSTRAINT "campaign_requirement_campaign_id_fkey" FOREIGN KEY ("campaign_id") REFERENCES "campaign"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "campaign_requirement" ADD CONSTRAINT "campaign_requirement_experience_id_fkey" FOREIGN KEY ("experience_id") REFERENCES "experience"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "voucher" ADD CONSTRAINT "voucher_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "voucher" ADD CONSTRAINT "voucher_campaign_id_fkey" FOREIGN KEY ("campaign_id") REFERENCES "campaign"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "redemption" ADD CONSTRAINT "redemption_voucher_id_fkey" FOREIGN KEY ("voucher_id") REFERENCES "voucher"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "redemption" ADD CONSTRAINT "redemption_actor_user_id_fkey" FOREIGN KEY ("actor_user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "idempotency" ADD CONSTRAINT "idempotency_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "audit_event" ADD CONSTRAINT "audit_event_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "user"("id") ON DELETE SET NULL ON UPDATE CASCADE;


-- Domain constraints maintained in SQL because Prisma does not model CHECK.
ALTER TABLE "user" ADD CONSTRAINT "user_merchant_role_check"
  CHECK (("role" = 'DEMO_MERCHANT') = ("merchant_id" IS NOT NULL));

ALTER TABLE "preference" ADD CONSTRAINT "preference_limits_check"
  CHECK ("duration_minutes" > 0 AND "budget_max_idr" >= 0);

ALTER TABLE "experience" ADD CONSTRAINT "experience_coordinates_check"
  CHECK (("latitude" IS NULL AND "longitude" IS NULL) OR
    ("latitude" IS NOT NULL AND "longitude" IS NOT NULL AND
     "latitude" BETWEEN -90 AND 90 AND "longitude" BETWEEN -180 AND 180));

ALTER TABLE "experience" ADD CONSTRAINT "experience_limits_check"
  CHECK ("duration_minutes" > 0 AND "price_min_idr" >= 0 AND "price_max_idr" >= 0 AND
    "price_min_idr" <= "price_max_idr");

ALTER TABLE "recognition" ADD CONSTRAINT "recognition_confirmation_check"
  CHECK ("status" <> 'CONFIRMED' OR "confirmed_experience_id" IS NOT NULL);

ALTER TABLE "checkin_challenge" ADD CONSTRAINT "checkin_window_check"
  CHECK ("opens_at" < "expires_at");

ALTER TABLE "campaign" ADD CONSTRAINT "campaign_terms_check"
  CHECK ("discount_percent" BETWEEN 1 AND 100 AND "min_spend_idr" >= 0 AND
    "quota_remaining" BETWEEN 0 AND "quota_total" AND "starts_at" < "ends_at");

ALTER TABLE "voucher" ADD CONSTRAINT "voucher_redemption_check"
  CHECK (("status" = 'REDEEMED') = ("redeemed_at" IS NOT NULL));
