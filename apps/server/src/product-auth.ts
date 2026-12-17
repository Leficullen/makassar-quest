import { auth, loadSession, type ActiveUser } from "@makassar-quest/auth";
import { env } from "@makassar-quest/env/server";
import { Router, type Request, type Response } from "express";
import { z } from "zod";
import { sendError, validateBody } from "./http";

const login = z.strictObject({
  email: z.string().trim().toLowerCase().pipe(z.email()),
  password: z.string().min(1).max(128),
});
const register = login.extend({
  password: z.string().min(8).max(128),
  displayName: z.string().trim().min(1).max(100),
});
const google = z.strictObject({ idToken: z.string().min(1).max(16000) });

function productUser(user: ActiveUser) {
  return {
    id: user.id,
    displayName: user.name,
    email: user.email,
    role: user.role,
    merchantId: user.merchantId,
    isDemo: user.isDemo,
  };
}

function bearerHeaders(req: Request) {
  const value = req.get("authorization");
  if (!value || !/^Bearer [^\s,]+$/i.test(value)) return null;
  return new Headers({ authorization: value });
}

function authRequest(req: Request, path: string, body?: object, bearer?: Headers) {
  const headers = new Headers(bearer);
  if (req.ip) headers.set("x-mq-client-ip", req.ip);
  if (body) headers.set("content-type", "application/json");
  return auth.handler(new Request(new URL(`/api/auth${path}`, env.BETTER_AUTH_URL), {
    method: "POST",
    headers,
    body: body ? JSON.stringify(body) : undefined,
  }));
}

function sendMissingSession(req: Request, res: Response) {
  if (req.get("authorization")) {
    sendError(res, 401, "SESSION_EXPIRED", "Sesi berakhir. Silakan masuk lagi.");
  } else {
    sendError(res, 401, "AUTH_REQUIRED", "Silakan masuk terlebih dahulu.");
  }
}

async function sendAuthFailure(
  res: Response, reply: globalThis.Response, flow: "register" | "login" | "google" | "logout",
) {
  if (reply.status === 429) {
    const retry = reply.headers.get("retry-after");
    if (retry) res.set("Retry-After", retry);
    sendError(res, 429, "RATE_LIMITED", "Terlalu banyak percobaan. Coba lagi nanti.");
    return;
  }
  if (reply.status >= 500) {
    sendError(res, 503, "SERVICE_UNAVAILABLE", "Layanan autentikasi sedang tidak tersedia.");
    return;
  }
  const failure = z.object({ code: z.string().optional(), message: z.string().optional() })
    .safeParse(await reply.json().catch(() => null)).data;
  if (flow === "register" && failure?.code === "USER_ALREADY_EXISTS_USE_ANOTHER_EMAIL") {
    sendError(res, 409, "EMAIL_ALREADY_REGISTERED", "Email sudah terdaftar.");
    return;
  }
  if (flow === "google" && failure?.code === "OAUTH_LINK_ERROR" &&
      failure.message === "account not linked") {
    sendError(res, 409, "ACCOUNT_LINK_REQUIRED", "Akun Google belum terhubung. Masuk dengan metode semula.");
    return;
  }
  if (flow === "register") {
    sendError(res, 400, "INVALID_INPUT", "Pendaftaran tidak dapat diproses dengan data ini.");
    return;
  }
  if (flow === "logout") {
    sendError(res, 401, "SESSION_EXPIRED", "Sesi berakhir. Silakan masuk lagi.");
    return;
  }
  sendError(res, 401, "INVALID_CREDENTIALS", "Tidak dapat masuk dengan kredensial tersebut.");
}

async function completeSignIn(
  req: Request, res: Response, flow: "register" | "login" | "google", path: string, body: object,
) {
  const reply = await authRequest(req, path, body);
  if (!reply.ok) {
    await sendAuthFailure(res, reply, flow);
    return;
  }
  const token = reply.headers.get("set-auth-token");
  if (!token) {
    sendError(res, 500, "INTERNAL_ERROR", "Sesi tidak dapat dibuat.");
    return;
  }
  const headers = new Headers({ authorization: `Bearer ${token}` });
  const session = await loadSession(headers);
  if (!session?.user.active) {
    await auth.api.signOut({ headers });
    sendError(res, 401, "INVALID_CREDENTIALS", "Tidak dapat masuk dengan kredensial tersebut.");
    return;
  }
  res.status(flow === "register" ? 201 : 200).json({
    user: productUser(session.user),
    accessToken: token,
    expiresAt: session.session.session.expiresAt.toISOString(),
  });
}

export const productAuth: Router = Router();
productAuth.use((_req, res, next) => {
  res.set("Cache-Control", "no-store");
  next();
});

productAuth.post("/register", validateBody(register), (req, res) => {
  const { displayName, ...credentials } = req.body;
  return completeSignIn(req, res, "register", "/sign-up/email", { ...credentials, name: displayName });
});
productAuth.post("/login", validateBody(login), (req, res) =>
  completeSignIn(req, res, "login", "/sign-in/email", req.body));
productAuth.post("/google", validateBody(google), (req, res) => {
  if (!env.GOOGLE_CLIENT_ID) {
    sendError(res, 503, "SERVICE_UNAVAILABLE", "Login Google belum tersedia.");
    return;
  }
  return completeSignIn(req, res, "google", "/sign-in/social", {
    provider: "google",
    idToken: { token: req.body.idToken },
  });
});

productAuth.get("/me", async (req, res) => {
  const headers = bearerHeaders(req);
  const session = headers ? await loadSession(headers) : null;
  if (!session) {
    sendMissingSession(req, res);
    return;
  }
  if (!session.user.active) {
    sendError(res, 403, "FORBIDDEN", "Akun ini tidak aktif.");
    return;
  }
  res.json(productUser(session.user));
});

productAuth.post("/logout", async (req, res) => {
  const headers = bearerHeaders(req);
  if (!headers || !await auth.api.getSession({ headers })) {
    sendMissingSession(req, res);
    return;
  }
  const reply = await authRequest(req, "/sign-out", undefined, headers);
  if (!reply.ok) {
    await sendAuthFailure(res, reply, "logout");
    return;
  }
  // Better Auth can acknowledge sign-out after a failed database deletion.
  if (await auth.api.getSession({ headers })) {
    sendError(res, 503, "SERVICE_UNAVAILABLE", "Sesi belum dapat dicabut. Coba lagi.");
    return;
  }
  res.status(204).end();
});
