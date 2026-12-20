# Hybrid image integration — Makassar Quest v1.3
20 December 2026 · agent-neutral handover

## Scope
A non-destructive supplement to the real-world catalog. Existing experience IDs/UUID mappings, merchant status, geography, collectibles, quests, vouchers and user records are untouched. This is a dataset package, not an implemented or deployed feature.

### Evidence classes (never merge these)
- EXACT_LOCAL: verified location-matched source photo from the existing v1.2 catalog. Maintain primary and gallery ordering.
- GOOGLE_PLACES_VERIFIED_LIVE: dynamic third-party imagery, matched to the intended branch, fetched only on demand under applicable Google terms. Not locally licensed and not a permanent static asset.
- CATEGORY_ILLUSTRATION: independently licensed representative photo, visibly labeled as illustration and not a photo of the merchant or proof of inventory.
- CATEGORY_ICON: design-system empty state. No misleading image.
- PENDING_DOWNLOAD_AND_VISUAL_REVIEW: references only; do not render or upload.

## Integration sequence
1. Read current repository's asset resolver, DB schema and existing auth/privacy rules. No schema migration unless necessary.
2. Verify package via scripts/validate_package.py (Python 3, Pillow). Upload/import existing exact images first as already documented; upload only the READY_AS_CATEGORY_ILLUSTRATION variants from data/fallback-image-manifest.json using exact catalog/fallback/... keys to catalog-only namespace. Verify HTTPS delivery and SHA-256; never overwrite different content silently.
3. Keep Experience.imageAsset/cover and exact gallery unchanged; use data/hybrid-image-mapping.json as additive resolver config keyed by stable alias. Fallback pool is shared and must not be duplicated into each merchant's gallery or assigned to Experience.imageAsset as exact. Resolve exactImageIds from data/image-manifest.json and fallbackImageIds from data/fallback-image-manifest.json.
4. Implement provider precedence: exact local → matched Places live → category illustration → category icon. For merchants, exact local is currently absent; don't reuse a landmark photograph as merchant photography.
5. UI: card renders primary exact image, or first eligible dynamic/photo fallback. Detail renders available exact/verified live photos in swipeable gallery; if only fallback, use illustration pool visibly separated from merchant-photo section. Label fallback inline even on card (e.g., “Ilustrasi hidangan” or “Ilustrasi kerajinan”, not “Foto toko”). No gallery indicator if only 1 image. Credits available per image. Only show number of actual images received; don't duplicate. Error on one item must fall back without breaking other photos. Maintain offline fallback without dependency on Google. For 3 merchants currently no local illustration, use existing category icon rather than unrelated dishes. Keep all quota controls and authenticated private media isolated.
6. Keep directory facts, coordinates and ranking algorithms untouched. Photos are presentation only, not GPS proof, proof of partnership or reward verification.

## Google Places New workflow
Requires a project with authorized API key, enabled API, configured billing/quota, and review of current Google terms. No API key supplied. No real Place IDs or Google photos fetched in this package. Don't scrape Google Maps pages or use image URLs copied from search; don't imply that Google's photo license permits independent storage.

For each item in data/merchant-photo-plan.json, use its full query (name + address + Makassar). Branch review must precede enabling photo requests:
- POST https://places.googleapis.com/v1/places:searchText using JSON {"textQuery":"<query>","languageCode":"id","regionCode":"ID"} and headers X-Goog-Api-Key plus X-Goog-FieldMask: places.id,places.displayName,places.formattedAddress,places.location.
- Review identity, address, city, approximate coordinate (when independently sourced and present). Proximity is a secondary signal, never sufficient. For missing/ambiguous address obtain independent branch verification first. Never auto-accept top result or an unrelated chain branch.
- Save only verified place ID and locally authored match state; restrict this mapping to intended catalog entity, do not persist transient Google result fields. No fabricated or inferred IDs.
- For one currently visible destination request GET https://places.googleapis.com/v1/places/{placeId} with field mask photos (and id if necessary). Use fresh photo names to make Place Photos (New) requests. Display only suitable returned photos. Target 3, cap 5; it is valid to show fewer. Match location and screen content before display; user contributed/random images may be unsuitable. If branch/photo unclear, fall back.
- Use GET https://places.googleapis.com/v1/{photo.name}/media?maxWidthPx=1080 (photo.name from current response, includes places/.../photos/...). Set server API key using supported auth header. Use Google's supported response/delivery mechanism; no credential exposure, no open proxy for arbitrary URLs, no background bulk fetching. Prefer smaller width for card.
- Do not store Google photo bytes or names, returned/expiring URLs, or Google attribution metadata in persistent DB, R2, device disk cache, build assets, or export files. Keep session data only as permitted by the terms. Apply Google Maps and any authorAttributions at display; disable persistent HTTP/image caching for these responses. Review policy for any server intermediary or CDN behavior. Use allowed Google map display/branding. Public privacy policy and terms are required for Places usage. Never enable this feature if policy or billing setup is unresolved.
- Keep server credentials out of Flutter, logs and sample files. Require explicit feature flag; use conservative rate limiting and user-triggered loads, handle 403/429/timeout and missing photos. No paid calls performed during preparation.

Official references (reviewed 20 December 2026):
- https://developers.google.com/maps/documentation/places/web-service/text-search
- https://developers.google.com/maps/documentation/places/web-service/place-details
- https://developers.google.com/maps/documentation/places/web-service/place-photos
- https://developers.google.com/maps/documentation/places/web-service/policies

## Remaining candidate assets
data/fallback-image-candidates.json includes metadata only. Wikimedia returned HTTP 429 with Retry-After 600 seconds. Do not hammer the service. scripts/fetch_fallback_candidates.py can fetch a manually selected candidate in a separate review folder after cooldown. It does not promote or change mapping. Confirm current file license, actual image, branch/category match, source attribution and other rights; convert to WebP, create manifest variants, validate, then promote via explicit review. Do not assume photo rights cover signage, art, logos or people; do not imply endorsements. The Konro photo near the venue is still classified CATEGORY_ILLUSTRATION; geotag proximity alone is not proof.

## Acceptance
Use tests/hybrid-image-acceptance-cases.json. All cases are NOT_RUN in the actual application. Report results separately from file validation. Preserve old exact keys and allow rollback by removing new resolver config; no destructive re-seed. Maintain the truthful project development history and comply with competition rules.
