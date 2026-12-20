import type { ActiveUser } from "@makassar-quest/auth";
import prisma from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import { Router, type Request, type Response } from "express";
import { z } from "zod";
import { gemini } from "../../lib/gemini";
import { productAccess } from "../../product-access";
import { rateLimit } from "../../rate-limit";
import { type DiscoveryContext, rankExperiences } from "../ai/discovery";
import { GeminiFailure } from "../ai/gemini";
import { composeQoqoReply, interpretIntent } from "../ai/interpretation";
import { catalogRows, categoryCode, experienceView } from "../catalog/repository";
import { emptyPreferences, preferenceSchema, readPreferences } from "../preferences/router";

const input = z.strictObject({
  preferences: preferenceSchema.optional(),
  location: z.strictObject({
    latitude: z.number().min(-90).max(90), longitude: z.number().min(-180).max(180),
  }).nullish(),
  prompt: z.string().trim().max(500).nullish(),
});

const limitDiscovery = rateLimit(20);

async function discovery(req: Request, res: Response, user: ActiveUser | null) {
  limitDiscovery(user?.id ?? req.ip ?? "guest");
  const { location, prompt, preferences } = input.parse(req.body ?? {});
  const now = new Date();
  const [rows, saved, memories, visits, upcoming] = await Promise.all([
    catalogRows(),
    user && !preferences ? readPreferences(user.id) : emptyPreferences,
    user ? prisma.memory.findMany({ where: { userId: user.id }, distinct: ["experienceId"], select: { experienceId: true } }) : [],
    user ? prisma.verifiedVisit.findMany({ where: { userId: user.id }, select: { experienceId: true } }) : [],
    env.DEMO_MODE && (env.NODE_ENV !== "production" || process.env.DEPLOYMENT_ENVIRONMENT === "staging") ? prisma.campaignRequirement.findMany({
      where: { campaign: {
        active: true, isDemo: true, quotaRemaining: { gt: 0 },
        startsAt: { lte: now }, endsAt: { gt: now }, merchant: { active: true, isDemo: true },
      } },
      select: { experienceId: true },
    }) : [],
  ]);
  const current: DiscoveryContext = preferences ?? saved;
  let fallbackReason: string | null = null;
  let reply: string | null = null;
  let source = "RULE";
  let context = current;
  if (prompt && rows.length) {
    try {
      const inferred = await interpretIntent(gemini, prompt, categoryCode.options,
        [...new Set(rows.flatMap(({ area }) => area ? [area] : []))]);
      context = {
        interests: inferred.interests.length ? inferred.interests : current.interests,
        durationMinutes: inferred.durationMinutes ?? current.durationMinutes,
        budgetMaxIdr: inferred.budgetMaxIdr ?? current.budgetMaxIdr,
        area: inferred.area || current.area,
      };
      source = "AI";
    } catch (error) {
      fallbackReason = error instanceof GeminiFailure ? error.code : "GEMINI_UNAVAILABLE";
    }
  }
  const explored = user ? new Set([...memories, ...visits].map(({ experienceId }) => experienceId)) : null;
  const rewarding = new Set(upcoming.map(({ experienceId }) => experienceId));
  const realRows = rows.some((row) => !row.isDemo) ? rows.filter((row) => !row.isDemo) : rows;
  const items = rankExperiences(realRows.map(experienceView), context, location ?? null, explored, rewarding);
  if (prompt && source === "AI") {
    try {
      reply = await composeQoqoReply(
        gemini,
        prompt,
        items.map(({ experience, distanceKm, reason }) => ({
          name: experience.name,
          category: experience.category,
          area: experience.area,
          description: experience.description,
          durationMinutes: experience.durationMinutes,
          priceMinIdr: experience.priceMinIdr,
          priceMaxIdr: experience.priceMaxIdr,
          distanceKm,
          reason,
        })),
      );
    } catch {
      const top = items[0];
      reply = top
        ? `Aku pilihkan ${top.experience.name}${top.experience.area ? ` di ${top.experience.area}` : ""} karena ${top.reason.toLowerCase()}. ${top.experience.description}`
        : "Aku belum menemukan tempat yang cocok dengan semua kriteriamu. Coba ubah kata kunci atau longgarkan preferensi, ya!";
    }
  }
  res.json({
    items, source, fallbackReason, reply,
    emptyReason: items.length ? null : rows.length ? "FILTERS_TOO_STRICT" : "NO_ACTIVE_EXPERIENCES",
  });
}

export const discoveryRouter: Router = Router();
discoveryRouter.post("/discovery", productAccess("guest-or-tourist", discovery));
discoveryRouter.post("/discovery/next", productAccess("TOURIST", discovery));
