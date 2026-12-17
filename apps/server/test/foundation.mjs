import assert from "node:assert/strict";
import test from "node:test";

function localUrl(value) {
  const url = new URL(value);
  assert.equal(url.hostname, "127.0.0.1", "Use the isolated loopback server.");
  return url;
}

const base = localUrl(process.env.MQ_SMOKE_API_URL);
const password = process.env.DEMO_TOURIST_A_PASSWORD;
assert.ok(password, "Set the seeded tourist test password.");

test("liveness and readiness report the isolated database", async () => {
  const liveness = await fetch(new URL("/health", base));
  assert.equal(liveness.status, 200);
  assert.deepEqual(await liveness.json(), { status: "ok" });

  const readiness = await fetch(new URL("/api/v1/health", base));
  assert.equal(readiness.status, 200);
  assert.deepEqual(await readiness.json(), { status: "ok", db: "up", demoMode: true });

  const missing = await fetch(new URL("/api/v1/unknown", base));
  assert.equal(missing.status, 404);
  const { error } = await missing.json();
  assert.equal(error.code, "NOT_FOUND");
  assert.equal(error.requestId, missing.headers.get("x-request-id"));
});

test("seeded Better Auth account signs in and its signed Bearer can be revoked", async () => {
  const privateUrl = new URL("/private", base);
  assert.equal((await fetch(privateUrl)).status, 401);
  assert.equal((await fetch(privateUrl, { headers: { authorization: "Bearer invalid" } })).status, 401);

  const login = await fetch(new URL("/api/auth/sign-in/email", base), {
    method: "POST",
    headers: { "content-type": "application/json", origin: base.origin },
    body: JSON.stringify({ email: "tourist.a@example.invalid", password }),
  });
  assert.equal(login.status, 200);
  const token = login.headers.get("set-auth-token");
  assert.ok(token, "Better Auth issues the signed session token.");
  const headers = { authorization: `Bearer ${token}`, origin: base.origin };
  const authenticated = await fetch(privateUrl, { headers });
  assert.equal(authenticated.status, 200);
  const { user } = await authenticated.json();
  assert.match(user.id, /^[a-f0-9-]{36}$/);
  assert.equal(user.email, "tourist.a@example.invalid");

  const logout = await fetch(new URL("/api/auth/sign-out", base), { method: "POST", headers });
  assert.equal(logout.status, 200);
  assert.equal((await fetch(privateUrl, { headers })).status, 401);
});

test("readiness returns a sanitized 503 when the database is unavailable", {
  skip: !process.env.MQ_SMOKE_DOWN_API_URL,
}, async () => {
  const unavailable = localUrl(process.env.MQ_SMOKE_DOWN_API_URL);
  const response = await fetch(new URL("/api/v1/health", unavailable));
  assert.equal(response.status, 503);
  const { error } = await response.json();
  assert.equal(error.code, "SERVICE_UNAVAILABLE");
  assert.equal(error.requestId, response.headers.get("x-request-id"));
  assert.equal((await fetch(new URL("/health", unavailable))).status, 200);
});
