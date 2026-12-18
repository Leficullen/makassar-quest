import { createOpenApiDocument } from "@makassar-quest/api";
import { auth, getActiveSession } from "@makassar-quest/auth";
import prisma from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import { apiReference } from "@scalar/express-api-reference";
import { fromNodeHeaders, toNodeHandler } from "better-auth/node";
import cors from "cors";
import express from "express";
import { productAuth } from "./product-auth";
import { checkinRouter } from "./modules/checkins/router";
import { passportRouter } from "./modules/passport/router";
import { schedulePhotoCleanup } from "./modules/passport/media";

import { discoveryRouter } from "./modules/discovery/router";

import { rewardsRouter } from "./modules/rewards/router";

import { preferencesRouter } from "./modules/preferences/router";
import { catalogRouter } from "./modules/catalog/router";

import { errorHandler, requestId, sendError } from "./http";

const app = express();
app.disable("x-powered-by");
app.use(requestId);

app.use(
  cors({
    origin: env.CORS_ORIGIN,
    methods: ["GET", "POST", "PUT", "OPTIONS"],
    credentials: true,
    allowedHeaders: ["Content-Type", "Authorization", "Idempotency-Key"],
    exposedHeaders: ["X-Request-Id", "set-auth-token"],
  }),
);

const scaffoldAuthHandler = toNodeHandler(auth);
app.all("/api/auth{/*path}", (req, res) => {
  // Derive the rate-limit key from Express, with no client-supplied forwarding headers.
  req.headers["x-mq-client-ip"] = req.ip;
  return scaffoldAuthHandler(req, res);
});

app.use(express.json());
app.use("/api/v1/auth", productAuth);
app.use("/api/v1", catalogRouter, preferencesRouter, checkinRouter, rewardsRouter, discoveryRouter, passportRouter);

app.get("/health", (_req, res) => {
  res.status(200).json({ status: "ok" });
});

app.get("/api/v1/health", async (_req, res) => {
  res.set("Cache-Control", "no-store");
  try {
    await prisma.$queryRaw`SELECT 1`;
  } catch {
    sendError(res, 503, "SERVICE_UNAVAILABLE", "Database tidak tersedia.");
    return;
  }
  res.json({ status: "ok", db: "up", demoMode: env.DEMO_MODE });
});

app.get("/private", async (req, res) => {
  const session = await getActiveSession(fromNodeHeaders(req.headers));
  if (!session) {
    res.status(401).json({ message: "Authentication required" });
    return;
  }

  res.status(200).json({
    message: "This is private",
    user: { id: session.user.id, email: session.user.email, name: session.user.name },
  });
});

app.get("/openapi.json", (_req, res) => {
  res.status(200).json(createOpenApiDocument());
});
app.use("/docs", apiReference({ spec: { url: "/openapi.json" } }));

app.get("/", (_req, res) => {
  res.status(200).send("OK");
});

app.use("/api/v1", (_req, res) => {
  sendError(res, 404, "NOT_FOUND", "Endpoint tidak ditemukan.");
});
app.use(errorHandler);

schedulePhotoCleanup();
app.listen(env.PORT, env.HOST, () => {
  console.log(`Express listening at http://${env.HOST}:${env.PORT}`);
});
