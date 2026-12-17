import assert from "node:assert/strict";
import test from "node:test";
import { randomUUID } from "node:crypto";
import sharp from "sharp";

const base = new URL(process.env.MQ_SMOKE_API_URL);
assert.equal(base.hostname, "127.0.0.1");
const { MQ_COTO_CODE: cotoCode, MQ_EXPIRED_CODE: expiredCode } = process.env;
assert.ok(cotoCode && expiredCode, "Use freshly seeded test challenge codes.");

const png = await sharp({
  create: { width: 16, height: 16, channels: 3, background: "#8b1e1e" },
}).png().toBuffer();

function request(path, { method = "GET", token, body, key } = {}) {
  return fetch(new URL(`/api/v1/${path}`, base), {
    method,
    headers: {
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(body && !(body instanceof FormData) ? { "content-type": "application/json" } : {}),
      ...(key ? { "idempotency-key": key } : {}),
    },
    body: body instanceof FormData ? body : body ? JSON.stringify(body) : undefined,
  });
}

async function read(response, status) {
  assert.equal(response.status, status, await response.clone().text());
  return response.json();
}

async function failure(request, status, code) {
  const response = await request;
  const body = await read(response, status);
  assert.equal(body.error.code, code);
  assert.equal(body.error.requestId, response.headers.get("x-request-id"));
}

async function login(name, password) {
  const session = await read(await request("auth/login", {
    method: "POST", body: { email: `${name}@example.invalid`, password },
  }), 200);
  return session.accessToken;
}

function upload(token, { consent = true, bytes = png } = {}) {
  const body = new FormData();
  body.set("consent", String(consent));
  body.set("image", new File([bytes], "synthetic.png", { type: "image/png" }));
  return request("recognitions", { method: "POST", token, body });
}

test("isolated PostgreSQL supports the Coto demo from discovery through single redemption", async (t) => {
  const [tourist, competitor, merchant, otherMerchant] = await Promise.all([
    login("tourist.a", process.env.DEMO_TOURIST_A_PASSWORD),
    login("tourist.b", process.env.DEMO_TOURIST_B_PASSWORD),
    login("merchant.1", process.env.DEMO_MERCHANT_1_PASSWORD),
    login("merchant.2", process.env.DEMO_MERCHANT_2_PASSWORD),
  ]);
  const catalog = await read(await request("experiences"), 200);
  const coto = catalog.items.find(({ name }) => name.includes("Coto Makassar"));
  const another = catalog.items.find(({ id }) => id !== coto.id);
  const rewards = await read(await request("rewards"), 200);
  const campaign = rewards.items.find((row) => row.requiredExperienceIds.length === 1 && row.requiredExperienceIds[0] === coto.id);
  assert.equal(campaign.quotaRemaining, 1);
  const reward = `rewards/${campaign.id}`;
  const claim = (token, key = randomUUID()) => request(`${reward}/claim`, { method: "POST", token, key });

  await t.test("guest catalog, preferences, strict filtering and AI fallback", async () => {
    assert.equal((await read(await request("categories"), 200)).items.length, 8);
    assert.equal((await read(await request("experiences?category=CULINARY&q=Coto&limit=1"), 200)).items[0].id, coto.id);
    assert.equal((await read(await request(`experiences/${coto.id}`), 200)).collectible.id, coto.collectible.id);
    assert.equal(coto.isDemo, true);
    assert.equal(Object.hasOwn(coto, "recognitionHint"), false);
    await failure(request("experiences?limit=51"), 400, "INVALID_INPUT");
    await failure(request("preferences"), 401, "AUTH_REQUIRED");
    await failure(request("preferences", { token: "invalid" }), 401, "SESSION_EXPIRED");
    await failure(request("preferences", { token: merchant }), 403, "FORBIDDEN");
    const preferences = { interests: ["CULINARY"], durationMinutes: 60, budgetMaxIdr: 40_000,
      area: null, travelerType: null, partyType: null, travelStyle: null };
    assert.deepEqual(await read(await request("preferences", { method: "PUT", token: tourist, body: preferences }), 200), preferences);
    assert.deepEqual(await read(await request("preferences", { token: tourist }), 200), preferences);

    const discovery = await read(await request("discovery", {
      method: "POST", token: tourist, body: { prompt: "Kuliner khas", location: coto.location },
    }), 200);
    assert.equal(discovery.source, "RULE");
    assert.equal(discovery.fallbackReason, "GEMINI_NOT_CONFIGURED");
    assert.ok(discovery.items.some(({ experience }) => experience.id === coto.id));
    assert.ok(discovery.items.every(({ distanceKm }) => distanceKm === null));
    const strict = await read(await request("discovery", {
      method: "POST", body: { preferences: { ...preferences, durationMinutes: 1, budgetMaxIdr: 0 } },
    }), 200);
    assert.equal(strict.emptyReason, "FILTERS_TOO_STRICT");
    await failure(claim(undefined), 401, "AUTH_REQUIRED");
  });

  await t.test("photo consent, scoped staging, idempotent confirmation and private passport", async () => {
    await failure(upload(tourist, { consent: false }), 400, "INVALID_INPUT");
    await failure(upload(tourist, { bytes: Buffer.from("not an image") }), 422, "INVALID_IMAGE");
    const recognition = await read(await upload(tourist), 201);
    assert.equal(recognition.status, "FAILED");
    assert.deepEqual(recognition.candidateIds, []);
    const confirm = (id, token, experienceId = coto.id) => request(`recognitions/${id}/confirm`, {
      method: "POST", token, body: { experienceId },
    });
    await failure(confirm(recognition.id, competitor), 404, "NOT_FOUND");
    const first = await read(await confirm(recognition.id, tourist), 201);
    assert.equal(first.memory.source, "MANUAL");
    assert.equal(first.isNewStamp, true);
    assert.deepEqual(await read(await confirm(recognition.id, tourist), 200), first);
    await failure(confirm(recognition.id, tourist, another.id), 409, "ALREADY_CONFIRMED");

    const secondRecognition = await read(await upload(tourist), 201);
    const second = await read(await confirm(secondRecognition.id, tourist), 201);
    assert.notEqual(first.memory.id, second.memory.id);
    assert.equal(second.stamp.id, first.stamp.id);
    assert.equal(second.isNewStamp, false);
    const passport = await read(await request("passport", { token: tourist }), 200);
    assert.equal(passport.collectedCount, 1);
    const detail = await read(await request(`passport/stamps/${first.stamp.id}`, { token: tourist }), 200);
    assert.equal(detail.memories.length, 2);
    assert.equal(detail.isVerifiedVisit, false);
    const media = `memories/${first.memory.id}/media`;
    await failure(request(media, { token: competitor }), 404, "NOT_FOUND");
    const photo = await request(media, { token: tourist });
    assert.equal(photo.status, 200);
    assert.equal(photo.headers.get("content-type"), "image/jpeg");
    assert.equal(photo.headers.get("cache-control"), "no-store");
    await failure(claim(tourist), 409, "VISIT_REQUIRED");
  });

  let voucher;
  let winner;
  await t.test("server check-in and concurrent claims preserve visit uniqueness and quota", async () => {
    const verify = (token, code, experienceId = coto.id) => request("check-ins/verify", {
      method: "POST", token, body: { code, experienceId },
    });
    await failure(verify(tourist, "WRONG"), 422, "INVALID_CODE");
    await failure(verify(tourist, cotoCode, another.id), 422, "EXPERIENCE_MISMATCH");
    const expired = catalog.items.find((row) => row.name.includes("Es Pisang Ijo"));
    await failure(verify(tourist, expiredCode, expired.id), 410, "EXPIRED");

    const checks = await Promise.all([verify(tourist, cotoCode), verify(tourist, cotoCode)]);
    assert.deepEqual(checks.map(({ status }) => status).sort(), [200, 201]);
    const visits = await Promise.all(checks.map((response) => response.json()));
    assert.equal(visits[0].visit.id, visits[1].visit.id);
    await read(await verify(competitor, cotoCode), 201);
    assert.equal((await read(await request(reward, { token: tourist }), 200)).status, "ELIGIBLE");
    const next = await read(await request("discovery/next", { method: "POST", token: tourist, body: {} }), 200);
    assert.ok(next.items.every(({ experience, reason }) => experience.id !== coto.id || !reason.includes("Belum kamu jelajahi")));

    const key = randomUUID();
    const responses = await Promise.all([claim(tourist, key), claim(competitor, key)]);
    assert.deepEqual(responses.map(({ status }) => status).sort(), [201, 409]);
    const index = responses.findIndex(({ status }) => status === 201);
    winner = [tourist, competitor][index];
    voucher = await read(responses[index], 201);
    assert.deepEqual(await read(await claim(winner, key), 200), voucher);
    assert.deepEqual(await read(await claim(winner), 200), voucher);
    assert.equal((await read(await request(reward, { token: winner }), 200)).quotaRemaining, 0);
    await failure(request(`vouchers/${voucher.id}`, { token: [tourist, competitor][1 - index] }), 404, "NOT_FOUND");
  });

  await t.test("merchant scope, read-only validation, exactly once redemption and replay", async () => {
    const validate = (token) => request("merchant/vouchers/validate", {
      method: "POST", token, body: { token: voucher.token },
    });
    const redeem = (key, value = voucher.token) => request("merchant/vouchers/redeem", {
      method: "POST", token: merchant, key, body: { token: value },
    });
    await failure(validate(tourist), 403, "FORBIDDEN");
    await failure(validate(otherMerchant), 403, "MERCHANT_MISMATCH");
    await read(await validate(merchant), 200);
    await read(await validate(merchant), 200);
    assert.equal((await read(await request(`vouchers/${voucher.id}`, { token: winner }), 200)).status, "CLAIMED");

    const keys = [randomUUID(), randomUUID()];
    const responses = await Promise.all(keys.map((key) => redeem(key)));
    assert.deepEqual(responses.map(({ status }) => status).sort(), [201, 409]);
    const index = responses.findIndex(({ status }) => status === 201);
    const redemption = await read(responses[index], 201);
    assert.deepEqual(await read(await redeem(keys[index]), 200), redemption);
    await failure(redeem(keys[index], "other-token"), 409, "IDEMPOTENCY_CONFLICT");
    await failure(redeem(randomUUID()), 409, "ALREADY_REDEEMED");
    const state = await read(await request(`vouchers/${voucher.id}`, { token: winner }), 200);
    assert.equal(state.status, "REDEEMED");
    assert.equal(state.token, null);
    assert.equal((await read(await request("merchant/summary", { token: merchant }), 200)).todayRedeemedCount, 1);
    assert.equal((await read(await request("merchant/redemptions", { token: otherMerchant }), 200)).items.length, 0);
  });
});
