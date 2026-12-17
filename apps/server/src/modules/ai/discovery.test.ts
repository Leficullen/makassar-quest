import assert from "node:assert/strict";
import test from "node:test";
import { rankExperiences } from "./discovery";
import { createGeminiClient } from "./gemini";
import { interpretIntent, recognizePhoto } from "./interpretation";

const preferences = { interests: ["CULINARY"], durationMinutes: 30, budgetMaxIdr: 25_000, area: null };
const demo = {
  id: "a", category: "CULINARY", durationMinutes: 30, priceMaxIdr: 15_000,
  location: { latitude: -5, longitude: 119 }, area: null, isDemo: true,
};

test("strict known constraints, novelty, deterministic ordering and simulated distance", () => {
  const ranked = rankExperiences([
    demo, { ...demo, id: "b" }, { ...demo, id: "c", priceMaxIdr: 30_000 },
    { ...demo, id: "d", durationMinutes: 40 },
  ], preferences, demo.location, new Set(["a"]), new Set());
  assert.deepEqual(ranked.map(({ experience, distanceKm }) => [experience.id, distanceKm]), [
    ["b", null], ["a", null],
  ]);
  assert.ok(ranked[0]!.score > ranked[1]!.score);
});

test("recognition drops unknown IDs and intent rejects unsupported categories", async () => {
  const id = "00000000-0000-4000-8000-000000000001";
  const unknown = "00000000-0000-4000-8000-000000000002";
  const candidates = [{ id, name: "Coto", recognitionHint: null }];
  assert.deepEqual(await recognizePhoto(async () => ({ candidateIds: [unknown, id, id] }), new Uint8Array(), candidates), [id]);
  await assert.rejects(interpretIntent(async () => ({
    interests: ["UNKNOWN"], area: null, durationMinutes: null, budgetMaxIdr: null,
  }), "Kuliner", ["CULINARY"], []), /GEMINI_INVALID_OUTPUT/);
});

test("Gemini uses at most one timeout retry", async () => {
  let calls = 0;
  const request = (() => {
    calls++;
    return Promise.reject(new DOMException("Timed out", "TimeoutError"));
  }) as typeof fetch;
  const gemini = createGeminiClient({ apiKey: "fixture", model: "fixture", request });
  await assert.rejects(gemini("test", [], {}), /GEMINI_UNAVAILABLE/);
  assert.equal(calls, 2);
});
