# 02 — REST API Contract
The machine-readable source is [openapi.json](openapi.json) (OpenAPI 3.1, contract version 2.1.0). It defines 29 product operations under /api/v1. Discovery uses POST so transient location and prompts stay out of query strings. Implement the exact operationIds and payloads. The generated scaffold API is tracked separately in packages/api/src/openapi.json.

## HTTP conventions
- JSON UTF-8; upload multipart only. Success returns declared object directly (lists {items:[...]}); no extra envelope. 204 logout no body.
- Error: {"error":{"code":"VISIT_REQUIRED","message":"Kunjungan harus diverifikasi terlebih dahulu.","requestId":"req-...","details":{"missingExperienceIds":[]}}}. Details optional and safe.
- Send the opaque Better Auth session token as Authorization: Bearer. Flutter stores it in secure storage. Session expiry or revocation requires sign-in again. Retry mutations only according to the endpoint idempotency contract. Use generic credential failures and server-enforced roles.
- Guest on optional routes without token; invalid token gets 401, not treated as guest. Merchant not allowed tourist-only routes. Merchant validation and redeem require merchant ownership.
- ID UUID; seed aliases mapped at import. Dates ISO8601 UTC, display WITA. Money integer IDR, location latitude/longitude. Client never passes userId or merchantId to change ownership.
- 400 INVALID_INPUT; 401 AUTH_REQUIRED/INVALID_CREDENTIALS/SESSION_EXPIRED; 403 FORBIDDEN/MERCHANT_MISMATCH; 404 NOT_FOUND (including wrong owner); 409 VISIT_REQUIRED/QUOTA_EXHAUSTED/NOT_STARTED/INACTIVE/ALREADY_REDEEMED/IDEMPOTENCY_CONFLICT/ALREADY_CONFIRMED/ACCOUNT_LINK_REQUIRED; 410 EXPIRED; 413 IMAGE_TOO_LARGE; 422 INVALID_CODE/EXPERIENCE_MISMATCH/INVALID_IMAGE; 429 RATE_LIMITED; 503 SERVICE_UNAVAILABLE.
- Claim/redeem require Idempotency-Key stable per action attempt; do not reuse with different payload. 201 creation, 200 successful replay; new attempt against already redeemed returns 409. Same claim existing resource returns 200 even with new key; not a second quota reservation. SQL transactions needed.
- Rate limit auth, verification codes, uploads, AI calls; tune in local demo. Validate inputs server-side. No secrets or precise location in logging.
- API URL configurable per build. Emulator host alias/LAN only in debug; real device external HTTPS or safe test network. No global insecure TLS override.

## Session lifecycle

- `register`, `login`, and `googleLogin` return `{user,accessToken,expiresAt}`. The expiry is an ISO 8601 UTC timestamp. Better Auth verifies the Google-issued `idToken` server-side before creating an app session.
- `me` restores the current user from its Bearer session. `logout` accepts Bearer without a request body, revokes the current DB session and returns 204. Missing, invalid, expired or revoked sessions get the documented 401. Network errors remain retryable in the client.
- Signup provisions TOURIST only. Seed tooling provisions DEMO_MERCHANT and its scope. Role, active status, and merchant scope come from the server-side account record. Preserve the documented ACCOUNT_LINK_REQUIRED conflict for Google login when explicit linking is required.
- Contract v2 replaces the v1 JWT and refresh-token pair with one Better Auth session. Product routes normalize auth failures to the shared error format.

## Health

`GET /api/v1/health` returns 200 with the Health schema when PostgreSQL is reachable and 503 with the Error schema when unavailable. The existing scaffold `GET /health` is a process liveness probe.

## Golden path calls (example flow)
1. POST /auth/login; PUT /preferences.
2. POST /discovery with preferences/location/prompt if present; GET /experiences/{id}.
3. POST /recognitions multipart image+consent; POST /recognitions/{id}/confirm {experienceId}.
4. GET /passport; POST /discovery/next {}; GET /passport/stamps/{id} optional.
5. POST /check-ins/verify {experienceId,code}; GET /rewards/{id}.
6. POST /rewards/{id}/claim with unique header; GET /vouchers/{id} for QR.
7. Merchant POST /auth/login, GET /merchant/summary; POST /merchant/vouchers/validate {token}; POST /merchant/vouchers/redeem {token}, with idempotency header.
8. Tourist GET /vouchers/{id}; second redeem with new key -> 409; original key -> 200 replay.

## Example request / response fields
Discovery: {"preferences":{"interests":["CULINARY"],"durationMinutes":60,"budgetMaxIdr":50000,"area":null,"travelerType":"FIRST_TIME","partyType":"SOLO","travelStyle":"FLEXIBLE"},"location":null,"prompt":"Mau kuliner sebelum sore"}
Response contains items[] each experience + reason + score + distanceKm(null if no location), source AI/RULE, fallbackReason, emptyReason.
Recognition: multipart consent=true and image; return id, status READY/FAILED, candidateIds, source, message, expiresAt. Confirmation returns memory, stamp, isNewStamp. Source MANUAL if outside candidates or failed AI.
Rewards response includes computed state, missingExperienceIds, lockedReasons[], voucherId, quota. Claim no body; voucher token displayed only for owner CLAIMED and unexpired.
Merchant validation response intentionally contains no customer email/photo. Redemption returns id, voucherId, title, redeemedAt, status, isDemo.
Read `Memory.mediaUrl` with the tourist's Bearer session. The API returns an owned JPEG with `Cache-Control: no-store` and keeps the storage reference server-side.

See openapi.json for complete schema for each operation.

## Contract decisions
- Category values fixed in taxonomy seed (eight aligned broadly with onboarding; labels reconfirm against design).
- Basic search/filter implemented via catalog queries and client-side distance/time/price filters where data exists; no server routes to fictitious points.
- Ask Qoqo single-turn prompt uses POST discovery; multi-turn is P1. Saved places, analytics graphs, settings not required by API; hide or disable with honest label only if approved UX.
- No real payment, merchant registration or admin CRUD. No public endpoint to generate check-in tokens; importer provisions random demo codes under authorized local demo mode.
