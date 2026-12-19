# 03 — Business logic specification

## Invariants
1. Recognized or manual photo → memory and collectible only. Verified visit → eligibility only. A stamp is NOT evidence of visiting. Check-in does not silently create a stamp.
2. Guest may browse and receive basic contextual discovery; authenticated tourist owns persistent preferences/memories/visits/vouchers. Merchant role provisioned, never chosen at signup. Role switch in UI only selects login view.
3. Every reward is a simulated campaign; no real financial value, cash-out, or partnership. Demo records are synthetic and cannot be routed to as real places. Public-source research listings are separate from fictional merchants and are not partner endorsements; their coordinates and prices remain provisional.
4. Backend is authoritative. Client never trusts AI facts, self-reported status or QR content without server checks.
5. API sends dates ISO UTC, currency IDR; UI formats Asia/Makassar, integers, real/unknown labels.

## Recommendation
Input: preferences (category codes, durationMinutes, budgetMaxIdr, area/travelerType/partyType/travelStyle), optional transient coarse location, optional prompt, prior experiences. Anonymous request may supply intent; authenticated preference is saved only with PUT /preferences. User overrides apply to current request. When real listings exist, discovery ranks those listings separately from the synthetic reward sandbox. Fetch active experiences; filter explicitly selected category only for catalog search, not AI recommendations. Filter known durations > available minutes and known max prices > budget; unknown fields may remain, labeled unknown, never promised affordable. If all filtered, return [] plus reason FILTERS_TOO_STRICT (do not silently relax).
Gemini converts bounded natural language into structured categories + inferred context; validate codes, numeric range, user explicit constraints take precedence. Gemini may optionally return candidate IDs/reasons verified against catalog. Never allow arbitrary IDs or external URLs. Use deterministic server rank:
- interest 0.35: 1 if matching category, 0 otherwise; omit if no interests.
- proximity 0.25: max(0, 1 - distanceKm/10), Haversine straight-line not travel time; omit without location/coordinates; do NOT use fabricated pin distances as truth.
- time 0.20: min(duration/available,1) for known feasible duration and available time; omit when missing.
- novelty 0.15: 1 if no stamp or verified visit, 0 if explored; next discovery demotes previously explored.
- reward relevance 0.05: 1 when destination is requirement for an active non-exhausted demo campaign; else 0.
Normalize over available weights per item. Stable sort score descending then id ascending. If no applicable factors use stable catalog order. Top 5, backend-generated reason derived from actual factors; no AI-invented facts. Distinguish AI vs RULE source. Gemini timeout 12s, max one retry only within overall 15s budget; deterministic fallback. Do not call AI repeatedly on screen rebuild. No precise location persisted; distance estimate labeled. Cache preference-based results locally briefly if clearly stale.
Next Discovery repeats ranking after recognition or visit, with novelty included; do not force an itinerary or block skip. Example: culinary user captures Coto sample, then other food experiences become more likely while previously explored demoted; actual ranking may vary.

## Recognition and media
POST multipart /recognitions requires auth and consent (image <= 5 MB, JPEG/PNG/WebP, magic byte validation; strip EXIF/location; resize as needed). Backend processes privately, validates Gemini structured output candidate IDs against active catalog. Return READY with candidates; invalid/unrecognized returns READY with [] or FAILED and manual fallback. If AI failure, allow manual selection on confirmation if image staged. Staging private short-lived (15 min), no public URLs, clean expired bytes. On confirm user selects active experience ID, records candidate membership as AI/MANUAL origin (manual if outside candidates). Persist private media only on confirmation, return memory + stamp + isNewStamp. Consent before external processing, no other users' photos. Use authenticated proxy or short-lived signed media URLs; do not expose private Cloudinary identifiers. Confirmation retry identical ID returns persisted result; different ID after confirm conflicts. No recognition confidence probability.
Capture denied -> gallery; image invalid -> retry; no match -> choose manual; upload/DB fail -> error and retry, no phantom stamp.

## Check-in
Check-in screen must accept QR or manual code and display SIMULASI. User must be authenticated and choose an experience. Code resolves server-side to scoped challenge, valid [opensAt,expiresAt), active, same demo realm as experience. Hash compare, reject random/expired/mismatched code. Unique user+experience; valid repeat is idempotent. Physical visit not proven by static demo code; production verification is future work. Imported research listings cannot use check-in challenges. GPS denied does not bypass check. No raw code logged.

## Rewards state machine
```mermaid
stateDiagram-v2
 [*] --> LOCKED
 LOCKED --> ELIGIBLE: all specified verified visits + active merchant and campaign + quota
 ELIGIBLE --> LOCKED: quota exhausted / inactive
 ELIGIBLE --> CLAIMED: atomic claim
 LOCKED --> EXPIRED: campaign ended
 ELIGIBLE --> EXPIRED: campaign ended
 CLAIMED --> EXPIRED: now >= expiry
 CLAIMED --> REDEEMED: matching merchant, valid token, atomic confirm
 REDEEMED --> [*]
 EXPIRED --> [*]
```
- Campaign conditions: ALL experience IDs listed; no empty requirements for seeded demo. Locked reasons NOT_LOGGED_IN, VISIT_REQUIRED, NOT_STARTED, QUOTA_EXHAUSTED, INACTIVE. Ended returns EXPIRED; claimed/redeemed override eligibility/quota (redeemed remains terminal even after expiry).
- Claim 1 per account per campaign, quota decremented only on committed issue; existing claim returns same voucher for safe retry. Expired and redeemed cannot be claimed again. No financial validation/actual purchase; terms displayed illustrative only. Merchant validate is read-only, does not consume token. Backend rechecks at confirm even if validate was successful.
- Redeem token opaque generated securely. Merchant login determines merchant scope; validate/redeem reject mismatch without leaking customer info. Wrong role 403. Expired 410; new retry after redeemed 409. Exact same idempotency replay returns previous confirmed redemption; same key different token 409.
- Tourist voucher state refresh on resume, claim, pull to refresh; show redeemed after merchant transaction. No offline optimistic success.

## Examples / acceptance tests
| ID | Given / When | Then |
|---|---|---|
| B01 | Guest opens catalog / claims | catalog 200, claim 401 |
| B02 | tourist with culinary vs culture interests | ranking reflects relevant available factors |
| B03 | Gemini returns unknown ID/timeouts | valid IDs only; fallback RULE |
| B04 | denied GPS | no fabricated distance; still discovery |
| B05 | photo Coto confirmed | memory + stamp; no verified visit |
| B06 | second photo same experience | second memory, stamp count unchanged |
| B07 | other user's recognition ID | 404; no leak |
| B08 | unmatched / failed AI | manual selection; source MANUAL |
| B09 | check-in wrong experience / expired | 422 or 410; no visit |
| B10 | two valid same-user check-ins | one visit persisted |
| B11 | photo only, tries reward | 409 VISIT_REQUIRED |
| B12 | matching verified visit | eligible, atomic claim |
| B13 | 1 quota, two concurrent tourists | one success, one 409, quota 0 |
| B14 | same user retries claim | same voucher, quota unchanged |
| B15 | merchant A token for merchant B | 403; no redemption |
| B16 | concurrent duplicate redemption | exactly one commit; other 409 unless same idempotency replay |
| B17 | expired token | 410; no redeem |
| B18 | API offline | visible failure/no fake success |
| B19 | valid manual code after QR failure | one visit; same backend path |
| B20 | tourist chooses merchant role in UI | role stays TOURIST; merchant endpoint rejects |
