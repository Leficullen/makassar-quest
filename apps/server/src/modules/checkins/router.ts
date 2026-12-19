import { createHash } from "node:crypto";
import prisma from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import { Router } from "express";
import { z } from "zod";
import { ApiError } from "../../http";
import { productAccess } from "../../product-access";
import { rateLimit } from "../../rate-limit";
import { isResearchListing } from "../catalog/repository";

const checkin = z.strictObject({ experienceId: z.uuid(), code: z.string().trim().min(4).max(256) });
const visitFields = { id: true, experienceId: true, verifiedAt: true, isDemo: true } as const;
const limitVerification = rateLimit(12);

export const checkinRouter: Router = Router();

checkinRouter.get("/check-ins/me", productAccess("TOURIST", async (_req, res, user) => {
  const items = await prisma.verifiedVisit.findMany({
    select: visitFields,
    where: { userId: user.id, ...(!env.DEMO_MODE && { isDemo: false }) },
    orderBy: [{ verifiedAt: "desc" }, { id: "asc" }],
  });
  res.json({ items });
}));

checkinRouter.post("/check-ins/verify", productAccess("TOURIST", async (req, res, user) => {
  limitVerification(user.id);
  const { experienceId, code } = checkin.parse(req.body);
  if (isResearchListing(experienceId)) throw new ApiError(422, "INVALID_CODE", "Check-in belum tersedia untuk tempat ini.");
  const codeHash = createHash("sha256").update(code).digest("hex");
  const result = await prisma.$transaction(async (tx) => {
    const challenge = await tx.checkinChallenge.findUnique({
      where: { codeHash },
      include: { experience: { select: { active: true, isDemo: true } } },
    });
    if (!challenge?.active || !challenge.experience.active ||
        challenge.isDemo !== challenge.experience.isDemo || (challenge.isDemo && !env.DEMO_MODE)) {
      throw new ApiError(422, "INVALID_CODE", "Kode check-in tidak valid.");
    }
    if (challenge.experienceId !== experienceId) {
      throw new ApiError(422, "EXPERIENCE_MISMATCH", "Kode ini untuk pengalaman lain.");
    }
    const now = new Date();
    if (challenge.expiresAt <= now) throw new ApiError(410, "EXPIRED", "Kode check-in kedaluwarsa.");
    if (challenge.opensAt > now) throw new ApiError(422, "INVALID_CODE", "Kode check-in belum berlaku.");
    const { count } = await tx.verifiedVisit.createMany({
      data: { userId: user.id, experienceId, challengeId: challenge.id, verifiedAt: now, isDemo: challenge.isDemo },
      skipDuplicates: true,
    });
    const visit = await tx.verifiedVisit.findUniqueOrThrow({
      where: { userId_experienceId: { userId: user.id, experienceId } },
      select: visitFields,
    });
    return { visit, isNewVisit: count === 1 };
  });
  res.status(result.isNewVisit ? 201 : 200).json(result);
}));
