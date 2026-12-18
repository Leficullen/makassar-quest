import prisma from "@makassar-quest/db";
import { Router } from "express";
import { z } from "zod";
import { productAccess } from "../../product-access";
import { categoryCode } from "../catalog/repository";

export const preferenceSchema = z.strictObject({
  interests: z.array(categoryCode).max(8).refine((values) => new Set(values).size === values.length),
  durationMinutes: z.int().min(1).max(10_080).nullable(),
  budgetMaxIdr: z.int().min(0).max(2_147_483_647).nullable(),
  area: z.string().trim().max(100).nullable(),
  travelerType: z.enum(["FIRST_TIME", "RETURNING", "LOCAL"]).nullable(),
  partyType: z.enum(["SOLO", "COUPLE", "FAMILY", "FRIENDS"]).nullable(),
  travelStyle: z.enum(["SPONTANEOUS", "FLEXIBLE", "PLANNED"]).nullable(),
});

const fields = {
  interests: true, durationMinutes: true, budgetMaxIdr: true, area: true,
  travelerType: true, partyType: true, travelStyle: true,
} as const;

export const emptyPreferences = {
  interests: [], durationMinutes: null, budgetMaxIdr: null, area: null,
  travelerType: null, partyType: null, travelStyle: null,
};

export async function readPreferences(userId: string) {
  return await prisma.preference.findUnique({ where: { userId }, select: fields }) ?? emptyPreferences;
}

export const preferencesRouter: Router = Router();

preferencesRouter.get("/preferences", productAccess("TOURIST", async (_req, res, user) => {
  res.json(await readPreferences(user.id));
}));

preferencesRouter.put("/preferences", productAccess("TOURIST", async (req, res, user) => {
  const data = preferenceSchema.parse(req.body);
  res.json(await prisma.preference.upsert({
    where: { userId: user.id }, create: { userId: user.id, ...data }, update: data, select: fields,
  }));
}));
