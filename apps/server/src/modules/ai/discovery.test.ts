import assert from "node:assert/strict";
import test from "node:test";
import { rankExperiences } from "./discovery";
import { createGeminiClient } from "./gemini";
import { composeQoqoReply, interpretIntent, recognizePhoto } from "./interpretation";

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
    interests: ["UNKNOWN"], area: null, durationMinutes: null, budgetMaxIdr: null, keywords: [],
  }), "Kuliner", ["CULINARY"], []), /GEMINI_INVALID_OUTPUT/);
  const reply = await composeQoqoReply(
    async () => ({
      reply: "Aku pilihkan Cahaya Oleh-Oleh di Wajo karena cocok untuk berburu oleh-oleh khas Makassar dengan durasi singkat sekitar 30 menit.",
    }),
    "mau beli oleh-oleh",
    [{
      name: "Cahaya Oleh-Oleh",
      category: "SOUVENIR",
      area: "Wajo",
      description: "Toko oleh-oleh khas Makassar.",
      durationMinutes: 30,
      priceMinIdr: null,
      priceMaxIdr: null,
      distanceKm: null,
      reason: "Sesuai minat yang kamu pilih",
    }],
  );
  assert.match(reply, /Cahaya Oleh-Oleh/);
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

test("real coordinates rank without conflating missing values or rewards", () => {
  const real = { ...demo, id: "real", isDemo: false, priceMaxIdr: null };
  const unknown = { ...real, id: "unknown", location: null };
  const result = rankExperiences([unknown, real], preferences, demo.location, null, new Set());
  assert.equal(result.find((row) => row.experience.id === "real")?.distanceKm, 0);
  assert.equal(result.find((row) => row.experience.id === "unknown")?.distanceKm, null);
  assert.match(result.find((row) => row.experience.id === "real")!.reason, /Biaya belum diketahui/);
});

test("research dataset preserves unknown distance, budget and time behavior", async () => {
  const { default: data } = await import("../../../../../docs/catalog/v1/data/experiences.json");
  const all = data.map((item) => ({ ...item, isDemo: false }));
  const base = { interests: [] as string[], durationMinutes: null, budgetMaxIdr: null, area: null };
  const byName = (term: string) => all.find((item) => item.name.includes(term))!;
  const noPoint = all.find((item) => item.location === null)!;
  const zero = { latitude: -5.15683, longitude: 119.43638 };
  const ranked = rankExperiences([noPoint], base, zero, null, new Set());
  assert.equal(ranked[0]!.distanceKm, null);
  assert.equal(rankExperiences([byName("Samalona")], { ...base, durationMinutes: 30 }, zero, null, new Set()).length, 0);
  const priced = all.find((item) => item.priceMaxIdr !== null && item.priceMaxIdr > 50_000)!;
  assert.equal(rankExperiences([priced], { ...base, budgetMaxIdr: 50_000 }, zero, null, new Set()).length, 0);
  assert.equal(rankExperiences([byName("Pallubasa Serigala")], base, null, null, new Set())[0]!.distanceKm, null);
  const pisangIjo = rankExperiences(all, { ...base, interests: ["CULINARY"], keywords: ["pisang ijo"] }, null, null, new Set());
  assert.ok(pisangIjo.length >= 2);
  assert.ok(pisangIjo.every(({ experience }) => experience.name.toLowerCase().includes("pisang ijo")));
  assert.match(pisangIjo[0]!.reason, /Sesuai topik yang kamu cari/);
});
