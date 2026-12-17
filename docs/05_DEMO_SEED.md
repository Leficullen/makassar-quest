# 05 — Synthetic demo seed
Input: demo.seed.json. No names or offers sourced from the merchant survey. Generic culinary/cultural concepts are not merchant names. All sample data is synthetic. No real contacts, personal respondents, partner endorsements, or live credentials.

| Record | Count |
|---|---:|
| Categories | 8 |
| Experiences | 12 |
| Collectibles | 12 |
| Fictional merchants | 4 |
| Demo campaigns | 4 |
| Demo accounts | 6 (2 tourist, 4 merchant) |
| Check-in challenges | 12 |
| Initial stamps, visits, vouchers, redemptions | 0 |

## Golden path
Use tourist_a, merchant_user_1. Explore culinary, use a team-owned consented photo containing Coto Makassar or manual fallback honestly (prefer actual Gemini recognition for judging). Confirm exp_coto; passport gains stamp_coto. Campaign_1 remains LOCKED until check-in challenge for exp_coto passes. Generate and display a demo code using authorized local seed tooling. After verification, claim campaign_1 (quota 5→4), present token to merchant_user_1, validate, redeem. Second redemption with fresh idempotency key fails. Tourist refresh sees REDEEMED. Demonstrate next discovery after stamp. Seed only empty state; successful results not preloaded.

## Importer contract
1. Guard DEMO_MODE=true, explicit seed command and isolated demo DB name. Do not run in production / against unknown DB.
2. Translate aliases to deterministic UUIDs via a fixed namespace, or find IDs by a persisted seed mapping; never use aliases as API UUIDs. Resolve all FK links. Upsert catalog and accounts without resetting quota or user data on ordinary rerun.
3. Resolve campaign/challenge offsets relative to a single seed time (UTC). On ordinary rerun preserve existing starts/expiry and issued quota. For a fresh run, use a new isolated demo database.
4. Password values come from process environment or are generated locally. Use Better Auth’s password hasher and its credential account format inside the seed transaction. Fail on missing or weak inputs. example.invalid emails are intentionally undeliverable. No passwords in seed file or repo.
5. Derive pseudorandom demo codes from a locally generated `DEMO_CHALLENGE_SECRET`, database name and fixture alias. Store SHA-256 hashes in PostgreSQL. Keep the secret local and stable across reruns. The importer rejects a secret that would change existing codes. To recover a code privately, use the example below.
6. Seed category/experience/collectible links, merchants, campaigns/requirements, users/preferences, challenges in dependency order. No preloaded results.
7. All fake points are explicitly synthetic near a rough Makassar map view; **do not navigate to them**. Disable directions CTA in demo mode or offer simulated map view with explanation. Use verified coordinates and source data only in future pilot.
8. imageAsset / assetKey are suggested paths, not supplied assets. Agent must map approved designer assets or show neutral icon; use own sample photo for real recognition test. Avoid claiming a real store photo depicts fictional merchant.
9. All screens displaying demo data show a visible SIMULASI label and explain offers have no monetary value. Merchant UI must not claim real verification/partnership.

## Read a code on the operator machine

With the original `DEMO_CHALLENGE_SECRET` and `DATABASE_URL` exported, run from repository root in a private terminal. The example prints the Coto demo code locally.

```sh
bun -e 'import { demoChallengeCode } from "./packages/db/src/seed-challenge"; const { DEMO_CHALLENGE_SECRET, DATABASE_URL } = process.env; if (!DEMO_CHALLENGE_SECRET || !DATABASE_URL) process.exit(1); console.log(demoChallengeCode(DEMO_CHALLENGE_SECRET, new URL(DATABASE_URL).pathname, "challenge_exp_coto"))'
```

## Negative test data
- Campaign_3 quota 1: verify exp_pinisi for tourist_a and tourist_b, race claim in DB; assert 1 issued.
- Campaign_4 ALL requires exp_tenun + exp_dance: one alone stays LOCKED.
- Merchant_user_2 attempts campaign_1 token -> FORBIDDEN.
- Use wrong experience challenge, expired test clock/challenge -> fail.
- Recognition same experience twice -> two memories, one stamp.
- Expiry test override in isolated test fixture only, never change system date or live records.

## Fixture vs real datasets
Survey evidence remains in proposal only. Do not import respondent CSVs or reproduce names, discounts or personal details. Replace all seed entities with separately curated and consented material after hackathon.
