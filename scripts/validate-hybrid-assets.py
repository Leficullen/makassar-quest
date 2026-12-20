#!/usr/bin/env python3
"""Validate the checked-in hybrid catalog and prevent unreviewed asset promotion."""
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
package = root / "docs/catalog/v1_3"
load = lambda name: json.loads((package / "data" / name).read_text())
exact = load("image-manifest.json")
fallback = load("fallback-image-manifest.json")
mapping = load("hybrid-image-mapping.json")
metadata = json.loads((root / "docs/catalog/v1/references/catalog-metadata.json").read_text())
aliases = {row["experienceId"] for row in metadata}
uuids = {row["experienceId"]: row["uuid"] for row in metadata}
app = root / "apps/native"
bundle = json.loads((app / "assets/catalog/manifest.json").read_text())
pubspec = (app / "pubspec.yaml").read_text()
assert set(bundle) == set(uuids.values())
exact_by_id = {row["id"]: row for row in exact}
fallback_by_id = {row["id"]: row for row in fallback}
assert len(exact_by_id) == len(exact) and len(fallback_by_id) == len(fallback)
assert len(mapping) == len(aliases) and {row["experienceId"] for row in mapping} == aliases
variants = 0
approved_paths = set()
for row in exact + fallback:
    if row in fallback:
        assert row["status"] == "READY_AS_CATEGORY_ILLUSTRATION"
    assert row.get("attribution") and row.get("licenseUrl") and row.get("sourcePage")
    for variant in row["variants"]:
        path = (package / variant["relativePath"]).resolve()
        assert path.is_relative_to((package / "assets/catalog").resolve())
        assert path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == variant["sha256"], str(path)
        app_path = app / "assets" / variant["assetKey"]
        assert app_path.read_bytes() == path.read_bytes(), str(app_path)
        assert f"    - {app_path.parent.relative_to(app)}/\n" in pubspec
        approved_paths.add(app_path)
        variants += 1
assert set((app / "assets/catalog").rglob("*.webp")) == approved_paths
original = {row["experienceId"]: row for row in load("experience-image-mapping.json")}
for row in mapping:
    for photo_id in row["exactImageIds"]:
        assert exact_by_id[photo_id]["experienceId"] == row["experienceId"]
    assert all(photo_id in fallback_by_id for photo_id in row["fallbackImageIds"])
    assert not (set(row["pendingFallbackImageIds"]) & set(fallback_by_id))
    assert row["placeId"] is None, "Place IDs require separate branch verification"
    alias = row["experienceId"]
    for group, inventory, entries in [
        ("exact", exact_by_id, row["exactImageIds"]),
        ("fallback", fallback_by_id, row["fallbackImageIds"]),
    ]:
        photos = bundle[uuids[alias]][group]
        assert len(photos) == len(entries)
        for actual, photo_id in zip(photos, entries):
            source = inventory[photo_id]
            expected = {v["variant"]: v["assetKey"] for v in source["variants"]}
            expected.update(attribution=source["attribution"], source=source["sourcePage"],
                            license=source["licenseUrl"], label=row["fallbackLabel"] if group == "fallback" else None)
            assert actual == expected, photo_id
    if row["exactImageIds"]:
        assert bundle[uuids[alias]]["exact"][0]["cover"] == original[alias]["coverAssetKey"]
assert bundle[uuids["real_coto_paraikatte"]]["fallback"]
assert not any(bundle[uuids["real_konro_karebosi"]].values())
print(f"Validated {len(mapping)} catalog mappings, {len(exact)} exact photos, {len(fallback)} illustrations and {variants} asset hashes; Places IDs unresolved.")
