# 01 — Database schema & ERD
PostgreSQL + Prisma · rancangan implementasi, bukan migration. ID domain dan ID user yang diekspos API memakai UUID, kecuali category code (text). ID internal Better Auth mengikuti skema adapter. Timestamp timestamptz UTC; UI Asia/Makassar. ID JSON seed adalah alias stabil, diterjemahkan menjadi UUID oleh importer. Semua record demo punya is_demo=true secara langsung atau diwariskan dari entitas induknya. Uang integer rupiah, durasi menit, koordinat float (nullable). Kolom domain memakai snake_case di DB dan camelCase di API. Pertahankan pemetaan kolom inti Better Auth yang sudah dihasilkan.

```mermaid
erDiagram
 USER ||--o{ SESSION : has
 USER ||--o{ ACCOUNT : authenticates_with
 USER ||--o| PREFERENCE : owns
 MERCHANT o|--o{ USER : assigns
 CATEGORY ||--o{ EXPERIENCE : classifies
 EXPERIENCE ||--|| COLLECTIBLE : awards
 USER ||--o{ RECOGNITION : initiates
 EXPERIENCE o|--o{ RECOGNITION : confirmed_as
 USER ||--o{ MEMORY : owns
 EXPERIENCE ||--o{ MEMORY : depicts
 RECOGNITION ||--o| MEMORY : creates
 USER ||--o{ PASSPORT_STAMP : collects
 COLLECTIBLE ||--o{ PASSPORT_STAMP : identifies
 MEMORY ||--o| PASSPORT_STAMP : first_memory
 EXPERIENCE ||--o{ CHECKIN_CHALLENGE : authorizes
 USER ||--o{ VERIFIED_VISIT : completes
 EXPERIENCE ||--o{ VERIFIED_VISIT : visited
 CHECKIN_CHALLENGE ||--o{ VERIFIED_VISIT : validates
 MERCHANT ||--o{ CAMPAIGN : owns
 CAMPAIGN ||--o{ CAMPAIGN_REQUIREMENT : requires
 EXPERIENCE ||--o{ CAMPAIGN_REQUIREMENT : qualifies
 USER ||--o{ VOUCHER : claims
 CAMPAIGN ||--o{ VOUCHER : issues
 VOUCHER ||--o| REDEMPTION : closes
 USER ||--o{ REDEMPTION : verifies
 USER ||--o{ IDEMPOTENCY : retries
 USER o|--o{ AUDIT_EVENT : performs
```

## Entities and fields
Notation: ! required; ? nullable; U unique; FK reference. Append created_at, updated_at where mutable. Prisma enum or CHECK constraints; use restricted deletes for transaction entities.

| Entity | Fields besides id | Constraint / index |
|---|---|---|
| user | Better Auth User fields plus role! TOURIST/DEMO_MERCHANT, merchant_id? FK, is_demo!, active! | normalized email unique; merchant_id required iff merchant role; map Better Auth name to API displayName |
| account | generated Better Auth Account | Better Auth stores credential hashes and provider account identity here |
| session | generated Better Auth Session | DB-backed app session; Better Auth owns lookup, expiry and revocation |
| verification | generated Better Auth Verification | lifecycle owned by Better Auth |
| preference | user_id!, interests! category code array, duration_minutes?, budget_max_idr?, area?, traveler_type?, party_type?, travel_style? | user_id U; no persistent GPS; positive mins/nonnegative budget |
| merchant | name!, area?, description!, is_demo!, active! | no survey data; index active |
| category | code PK, label!, sort_order! | controlled taxonomy |
| experience | category_code FK!, name!, description!, area?, latitude?, longitude?, duration_minutes?, price_min_idr?, price_max_idr?, image_asset?, recognition_hint?, active!, is_demo! | check coordinate pair/range, min<=max; index category/active; no fabricated hours; no merchant FK needed |
| collectible | experience_id FK!, name!, collection!, asset_key? | experience_id U |
| recognition | user_id!, candidate_ids! JSON array, status! PENDING/READY/CONFIRMED/FAILED/EXPIRED, source! AI/MANUAL, staging_ref?, confirmed_experience_id?, expires_at!, failure_code? | owner index; staging ref private; confirmed candidate must active; confirmed status requires experience |
| memory | user_id!, experience_id!, recognition_id!, private_media_ref!, captured_at!, source! AI/MANUAL | recognition_id U; ownership enforced; index user_id/date |
| passport_stamp | user_id!, collectible_id!, first_memory_id!, collected_at! | U(user_id,collectible_id); first memory owned by same user |
| checkin_challenge | experience_id!, code_hash!, opens_at!, expires_at!, active!, is_demo! | code_hash U; opens<expires; demo static code may be reused by different users until expiry |
| verified_visit | user_id!, experience_id!, challenge_id!, verified_at!, is_demo! | U(user_id,experience_id) for MVP; challenge experience must match; index user_id |
| campaign | merchant_id!, title!, discount_percent!, min_spend_idr!, quota_total!, quota_remaining!, starts_at!, ends_at!, active!, is_demo! | 1..100 percent; nonnegative; remaining<=total; dates ordered |
| campaign_requirement | campaign_id!, experience_id! | composite U; ALL listed visits required (no stamp-only requirement) |
| voucher | user_id!, campaign_id!, token_hash!, token_ciphertext!, status! CLAIMED/REDEEMED, claimed_at!, expires_at!, redeemed_at? | U(user_id,campaign_id), token_hash U; expiry derived; encrypt token using server key to allow owner's redisplay; redeem time required iff redeemed |
| redemption | voucher_id!, actor_user_id!, redeemed_at! | voucher_id U; actor merchant must match campaign; index actor,date |
| idempotency | user_id!, action!, key!, request_hash!, resource_id?, created_at! | U(user_id,action,key); business writes + record atomic; no raw token in logs |
| audit_event | user_id?, type!, entity_id?, category_code?, is_demo!, created_at!, metadata? | minimal allowlisted JSON; index type,date; never photo/token/GPS |

Merchant dashboard counts derived from redemption + campaigns; no additional table. Campaign status LOCKED/ELIGIBLE and EXPIRED are computed; only CLAIMED/REDEEMED persisted. No quota return on expiry for MVP (quota = total issued), state explicit in UI. Campaign active/time enforced at claim; issued voucher expiration = campaign ends_at; inactive campaign blocks new claims, does not invalidate issued vouchers unless explicit revocation is introduced later.

## Critical transactions
- Confirm recognition: authenticated owner, lock recognition; stage/upload media privately only after consent and confirmation (if using temporary upload, private and short-lived); transaction insert memory + upsert stamp unique, mark confirmed. On DB abort clean uploaded orphan; replay same recognition returns original memory/stamp. Separate memory for second recognition; no duplicate stamp increment.
- Verified check-in: lock/read challenge, check active window and demo mode, compare submitted code hash, upsert unique visit; same valid repeated request returns original visit, no duplicate. Invalid/expired code never grants access even if a previous visit exists.
- Claim: lock campaign row, check active window, merchant active, ALL visits and demo scope, read existing voucher for idempotency, decrement quota and create voucher atomically; unique protects against duplicates. Concurrency: 1 quota + 2 eligible users => exactly 1 voucher; retry same user returns existing voucher, no extra decrement.
- Redeem: lock voucher and check campaign merchant scope, role/active, status, expiry; state change + redemption insert atomically. Same idempotency key/body replay returns previous result, different new request after redemption returns 409.
- Idempotency key re-use with different request hash -> 409. Store hashed request metadata and resource refs, not plaintext secrets.
- Demo isolation: seed only when DEMO_MODE explicitly enabled using separate database; public production deployment must not accept demo codes. Use generated random tokens (opaque QR/manual can be same token); store hashes + encrypted owner display. Never publish raw voucher or challenge tokens in logs.

## Mapping to Prisma
Map domain snake_case via @map/@@map, choose UUID defaults, enums and relations. Configure Better Auth to create UUID user IDs. Seed demo credentials through Better Auth and provision merchant role and scope server-side. Use SQL migration CHECK constraints where ORM cannot express them. Use parameterized transaction-lock SQL or serializable writes with bounded retry for concurrency. Verify constraints using real PostgreSQL. Do not auto-run destructive reset. No public database port.
