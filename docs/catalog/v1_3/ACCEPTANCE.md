# Hybrid image acceptance

Run the checks below from the repository root.

```sh
python3 scripts/validate-hybrid-assets.py
bun run --filter server check-types
bun test scripts/places-photos.test.ts
bash scripts/verify-catalog.sh
(cd apps/native && flutter analyze && flutter test && flutter build web)
```

| Case | Local evidence and remaining live checks |
| --- | --- |
| HYB-01 | Validator compares original cover keys and ordered photo mapping with bundled files. Flutter test opens an exact gallery. Live R2 delivery is unverified. |
| HYB-02 | Flutter test displays the licensed illustration label and Wikimedia attribution. The API returns an empty list for unresolved Places. |
| HYB-03 | Flutter test renders the supplied category fallback. Validator checks that pending images are absent from the active manifest and bundle. |
| HYB-04 | Mock returns a different branch ID. The resolver rejects it before requesting media. The 15 real merchant queries still need review. |
| HYB-05 | Mock verifies the five-photo cap and author attribution. Flutter widget test renders decoded photo data and links. No live Google delivery or browser cache inspection was performed. |
| HYB-06 | Mock covers zero photos, timeout, 403 and 429. Flutter test keeps the illustration after a 429 without retrying automatically. |
| HYB-07 | Bundle validator compares every included WebP to licensed source hashes. The API uses no-store. Flutter decodes live photos in memory and uses no-store fetch on web. A production storage inspection still requires an enabled Places environment. |
| HYB-08 | Validator checks shared asset references and the exact set of bundled keys. Live bucket inventory is unverified. |
| HYB-09 | Local tests and validator cover Coto illustration, Konro icon and the landmark gallery without a Places dependency. No device airplane-mode session was run. |
| HYB-10 | Isolated PostgreSQL verification covers repeated priority and full imports, stable counts and preservation of existing account and campaign counts/quotas. |
| HYB-11 | Validator checks the credit, source and license mapping for every ready asset. Flutter checks credit rendering for a representative illustration and exact photo. Manual visual review of all nine cards is pending. |
| HYB-12 | Catalog integration verifies discovery selects real experiences. Recommendation cards use the same image widget as Explore. Manual visual check on a deployed AI recommendation screen is pending. |

Set `CATALOG_R2_BASE_URL` to the HTTPS origin that serves the reviewed `catalog/...` keys. The staging web build reads it from the repository variable of the same name. Publish only the listed asset variants to a dedicated public catalog origin and configure web CORS for the app origin. Check the deployed files against their manifest hashes. Packaged copies are used while R2 loads or fails.

The Places button is available in detail for reviewed listings. Compact cards use licensed catalog artwork or an icon. Before enabling Places, match each merchant with its full query in `data/merchant-photo-plan.json`, confirm the branch against independent address evidence, review the imagery, and record the verified UUID-to-Place-ID mapping in the backend registry. Complete Google attribution, privacy policy and terms review, configure billing and quotas, set the server key and enable the two server flags. Verify media delivery and attribution on the target browsers and devices against a reviewed merchant.
