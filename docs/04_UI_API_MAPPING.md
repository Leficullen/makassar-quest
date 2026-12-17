# 04 — UI-to-API mapping
Source: read-only inventory Figma Hi-Fi page 83:2 (44 actual frames). IDs link to live nodes via https://www.figma.com/design/94AQiEukJqcfERVpgIaNyY/Makassar-Quest?node-id=ID (replace colon by hyphen). Titles are exact frame names. This is structural mapping, not pixel-perfect screenshot validation; agent must inspect each linked node when implementing, including component variants. Routes proposed Flutter GoRouter. API names below match operationIds in openapi.json; /api/v1 omitted. Reuse shells and shared state instead of coding 44 separate pages.

## State boundaries
- AuthController: signedIn(user,role), guest, loading, error. Router guards TOURIST vs DEMO_MERCHANT; never promote role by switch.
- PreferenceController: guest draft locally; signed in PUT after onboarding; GET after login; allow skip.
- CatalogController: list, category/search, selected experience; MapController: user permission, marker/list fallback.
- DiscoveryController: request context, source AI/RULE, results and error; next refresh on confirmed memory/visit.
- RecognitionController: permission→capture→preview→processing→candidate/manual→confirm; retain draft on recoverable failure.
- PassportController: invalidate after confirm; count from backend only.
- VerificationController: scan/manual→validating→verified/error; invalidate reward list and visits.
- RewardController: list/detail→claim confirmation→claiming→voucher, use one stable key per claim attempt.
- MerchantController: scan/manual→validate→review→redeem→success/error; use stable key per confirmation.
- All remote screens: loading, error/retry, cache stale indication if displayed. No fake success or static hardcoded counters. Rebuild should not trigger duplicate POSTs. Do not persist raw GPS or photos outside approved workflow.

## Onboarding & discovery
| Frame / node | Route or state | API / operationId | Action & acceptance |
|---|---|---|---|
| 01 Splash · 83:8 | /splash | me (if token exists) | restore securely stored Bearer session; route by server role; on 401 clear token and offer sign-in; on network failure offer retry |
| 02 Welcome · 83:92 | /welcome | none | CTA auth or guest; no network dependency |
| 03 Authentication · 83:389 | /auth | login, register, googleLogin | add email form as dialog/subroute; role switch navigates to M1 only; guest browse |
| 04 Interest Selection · 83:547 | /onboarding/interests | getCategories | multi-select draft; skip valid; category codes |
| 05 Travel Preferences · 83:841 | /onboarding/preferences | none until finish | map optional role/duration/budget/party/style; draft |
| 06 Location Permission · 83:1097 | /onboarding/location | putPreferences (tourist), discover | request optional permission; manual area/skip, no GPS persisted |
| 07 Home - AI Discover · 87:1157 | /home | discover, getPassport, listRewards, nextDiscovery, me | hero/card from recommendation; guest no private calls; prompt chips trigger one-shot discovery; show fallback label; card/detail CTA; passport actual counts |
| 08 Explore Map · 87:1555 | /explore | listExperiences, getCategories | markers from catalog; demo points labeled; list toggle; location permission and fallback; no navigation to fictitious locations |
| 09 Search & Filter · 87:1868 | /explore/filters | listExperiences, getCategories | keyword/category/area; client applies known numeric distance/duration/price; unknown explicit; clear filter |
| 10 Experience Detail · 87:1989 | /experiences/:id | getExperience; myVisits (tourist), listRewards | verified status from visits; camera CTA, separate verify CTA; real facts only; for demo no external route |
| 10b Experience Detail - Coto · 90:5234 | same route | same | variant from experience payload; no distinct logic |
| 11 Ask Qoqo · 87:2174 | /discover/ask | discover | P0 single query, render cards with reasons; multi-turn P1; no fake chatbot history |
| 18 Next Discovery · 87:2464 | /discover/next | nextDiscovery | results after stamp or visit; skip returns Home; no penalty |

## Capture & passport
| Frame / node | Route or state | API / operationId | Action & acceptance |
|---|---|---|---|
| 12 Capture · 88:2400 | /capture | none | authenticated gate; camera/gallery permissions |
| 12b Capture Preview · 88:2454 | capture preview | none | retake/select; consent before submit |
| 13 AI Processing · 88:2497 | capture processing | startRecognition | multipart; one call on explicit submit; timeout/fallback |
| 14 Recognition Result · 88:2664 | /recognition/:id | confirmRecognition, listExperiences | candidate IDs resolve to catalog; manual correction; save only on confirm |
| 15 Stamp Unlocked · 88:2721 | recognition success | getPassport | use actual ConfirmResult; count; CTA Passport/Next; no voucher unlock claim |
| 16 Digital Passport · 88:2887 | /passport | getPassport | server counts and collectible catalog; empty variant E1 |
| 17 Stamp Detail · 88:3343 | /passport/stamps/:id | getStamp | own memory URLs private, verified visit badge separate |

## Rewards & profile
| Frame / node | Route or state | API / operationId | Action & acceptance |
|---|---|---|---|
| 19 Reward Center · 89:3373 | /rewards | listRewards | locked/eligible/claimed/etc; explain missing visits; guest login gate |
| 19b My Vouchers · 89:3600 | /vouchers | myVouchers | filter CLAIMED; refresh after redeem; display only owned |
| 19c Reward History · 89:3868 | /vouchers/history | myVouchers | filter redeemed/expired from payload |
| 20 Reward Detail · 89:4025 | /rewards/:id | getReward | dynamic terms/quota; missing visit CTA to experience; no claim while locked |
| 21a Claim Confirmation · 89:4088 | claim dialog | claimReward | invoke only on confirm; disable pending; idempotency |
| 21 Voucher Claimed · 89:4123 | /vouchers/:id | getVoucher | token QR and manual copy only if valid; expire/redeem refresh |
| 22 Redemption Success · 89:4286 | voucher redeemed state | getVoucher | after real commit confirmed, not optimistic |
| 23 Profile · 89:4382 | /profile | me, getPreferences, getPassport, logout | edit preferences; privacy info; revoke session and clear secure storage on 204 or 401; saved places P1 hide until implemented |

## Support states
| Frame / node | UI context | API / trigger | Acceptance |
|---|---|---|---|
| E1 Empty Passport · 89:4472 | /passport | getPassport empty stamps | CTA Explore/Capture |
| E2 No Search Results · 89:4594 | /explore | listExperiences empty | clear filters |
| E3 No Rewards · 89:4679 | /rewards or /vouchers | listRewards / myVouchers empty | context-specific information |
| E4 Location Denied · 89:4874 | map/onboarding | OS denied | select area, list fallback; no fabricated distance |
| E5 Recognition Failed · 89:4973 | recognition | FAILED/no candidates or API error | manual confirm if staged, else retry |
| E6 Duplicate Stamp · 89:5057 | confirmation | ConfirmResult.isNewStamp=false | memory saved, no new stamp count |
| E7 Expired Voucher · 89:5088 | voucher | status EXPIRED/410 | disable code; no second claim |
| E8 Loading · 89:5187 | reusable | request pending | show relevant loading; disable double submit |
| E9 Camera Permission · 89:5381 | capture/scanner | OS permission denied | gallery on capture; manual code on scanner |

## Merchant
| Frame / node | Route or state | API / operationId | Action & acceptance |
|---|---|---|---|
| M1 Masuk Merchant · 188:5146 | /merchant/login | login | only server DEMO_MERCHANT routed to M2; tourist denied |
| M2 Beranda Merchant · 188:5233 | /merchant | merchantSummary, logout | actual count and recent history; hide illustrative chart if no analytics; SIMULASI banner |
| M3 Scan QR Voucher · 188:5286 | /merchant/scan | validateVoucher | QR or manual token submit; no implicit redemption |
| M4 Voucher Valid · 188:5449 | /merchant/review | redeemVoucher | confirm actual backend write; stable key |
| M5 Penukaran Berhasil · 188:5518 | merchant success | merchantSummary | confirmation uses Redemption response; return home/scan another |
| M6 Voucher Tidak Valid · 188:5607 | merchant error | validateVoucher/redeemVoucher error | specific invalid/expired/used/merchant mismatch, no success |
| M7 Riwayat Penukaran · 188:5714 | /merchant/history | merchantHistory | scoped recent transaction history; no cross merchant PII |

## Missing/adjusted handoff (no Figma changes made)
- **P0 check-in frame:** /experiences/:id/check-in — QR/manual, explicit SIMULASI, POST verifyCheckin, success verified visit, invalid/expired/replay state, refetch listRewards. Reuse scanner, header, guide from M3/E9; designer to approve tourist variation. Keep photo CTA separate. If no extra frame available, use a bottom sheet built from approved components.
- **P0 email registration/login form:** Authentication has entry buttons; confirm whether forms exist elsewhere. Reuse input/button tokens; validate and show generic errors.
- **P0 consent/privacy:** lightweight dialog before sending photo externally; explanation location optional; private photo deletion/support contact to be confirmed. No unimplemented links.
- **P0 data label:** persistent SIMULASI badge on seeded items, map, merchant, rewards; do not show merchant terverifikasi as real partnership. Figma real place names and example values replaced with seed names from dynamic data, preserving typography.
- **Adaptive discovery:** Next Discovery after recognition and/or check-in. Figma reward copy suggesting stamp alone unlocks voucher must be conditional and corrected (verified visit, not stamp).
- **P1:** saved places, multi-turn chat, notifications, detailed chart, level mechanics beyond simple progress. Remove/hide unsupported CTAs rather than pretending functionality. Designer review any required visibility changes.
- No new Figma frame was created; mapping includes every observed top-level Hi-Fi frame (44). Native OS permission prompt itself not recreated in Figma.
