import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import test from "node:test";

const base = new URL(process.env.MQ_SMOKE_API_URL);
assert.equal(base.hostname, "127.0.0.1");
const touristPassword = process.env.DEMO_TOURIST_A_PASSWORD;
const merchantPassword = process.env.DEMO_MERCHANT_1_PASSWORD;
assert.ok(touristPassword && merchantPassword, "Use the seeded test credentials.");

function request(path, { body, token, method = "POST", headers = {} } = {}) {
  return fetch(new URL(`/api/v1/auth/${path}`, base), {
    method,
    headers: {
      ...headers,
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(body ? { "content-type": "application/json" } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}

async function error(response, status, code) {
  assert.equal(response.status, status);
  const { error } = await response.json();
  assert.equal(error.code, code);
  assert.ok(error.requestId);
  assert.equal(error.requestId, response.headers.get("x-request-id"));
}

async function session(response, status, role) {
  assert.equal(response.status, status);
  assert.equal(response.headers.get("set-cookie"), null);
  assert.equal(response.headers.get("cache-control"), "no-store");
  const result = await response.json();
  assert.deepEqual(Object.keys(result).sort(), ["accessToken", "expiresAt", "user"]);
  assert.deepEqual(Object.keys(result.user).sort(), ["displayName", "email", "id", "isDemo", "merchantId", "role"]);
  assert.equal(result.user.role, role);
  assert.equal(typeof result.accessToken, "string");
  assert.ok(Number.isFinite(Date.parse(result.expiresAt)));
  return result;
}

test("tourist login, me and logout obey the Bearer session contract", async () => {
  await error(await request("me", { method: "GET" }), 401, "AUTH_REQUIRED");
  await error(await request("me", { method: "GET", token: "invalid" }), 401, "SESSION_EXPIRED");
  await error(await request("login", { body: { email: "tourist.a@example.invalid", password: "wrong" } }), 401, "INVALID_CREDENTIALS");
  const login = await session(await request("login", {
    body: { email: "TOURIST.A@example.invalid", password: touristPassword },
  }), 200, "TOURIST");
  assert.equal(login.user.merchantId, null);
  const me = await request("me", { method: "GET", token: login.accessToken });
  assert.equal(me.status, 200);
  assert.deepEqual(await me.json(), login.user);
  const logout = await request("logout", { token: login.accessToken });
  assert.equal(logout.status, 204);
  assert.equal(await logout.text(), "");
  await error(await request("me", { method: "GET", token: login.accessToken }), 401, "SESSION_EXPIRED");
  await error(await request("logout", { token: login.accessToken }), 401, "SESSION_EXPIRED");
});

test("registration rejects client role and issues a tourist session only", async () => {
  const body = {
    email: `auth-${randomUUID()}@example.invalid`,
    displayName: "Akun Uji Sintetis",
    password: randomUUID(),
  };
  await error(await request("register", { body: { ...body, role: "DEMO_MERCHANT" } }), 400, "INVALID_INPUT");
  const signed = await session(await request("register", { body }), 201, "TOURIST");
  await error(await request("register", { body }), 409, "EMAIL_ALREADY_REGISTERED");
  assert.equal((await request("logout", { token: signed.accessToken })).status, 204);
});

test("merchant has server-assigned role and scope", async () => {
  const merchant = await session(await request("login", {
    body: { email: "merchant.1@example.invalid", password: merchantPassword },
  }), 200, "DEMO_MERCHANT");
  assert.match(merchant.user.merchantId, /^[0-9a-f-]{36}$/);
  assert.equal(merchant.user.isDemo, true);
  assert.equal((await request("logout", { token: merchant.accessToken })).status, 204);
});

test("Google login without a configured provider returns the product error", async () => {
  await error(await request("google", { body: {} }), 400, "INVALID_INPUT");
  await error(await request("google", { body: { idToken: "synthetic" } }), 503, "SERVICE_UNAVAILABLE");
});
