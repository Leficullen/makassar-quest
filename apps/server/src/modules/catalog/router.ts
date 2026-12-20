import prisma from "@makassar-quest/db";
import { Router } from "express";
import { z } from "zod";
import { sendError } from "../../http";
import { rateLimit } from "../../rate-limit";
import { catalogDetail, catalogRows, categoryCode, experienceView } from "./repository";
import { fetchVerifiedPlacePhotos, verifiedPlaces } from "./places-photos";

const listQuery = z.strictObject({
  q: z.string().trim().max(100).optional(),
  category: categoryCode.optional(),
  area: z.string().trim().max(100).optional(),
  limit: z.string().regex(/^\d+$/).transform(Number).pipe(z.int().min(1).max(50)).optional(),
});

export const catalogRouter: Router = Router();
const limitPlacePhotos = rateLimit(8);
const limitTotalPlacePhotos = rateLimit(40);

function canShowPlacePhotos(id: string) {
  return Boolean(
    Object.hasOwn(verifiedPlaces, id) &&
    process.env.GOOGLE_PLACES_PHOTOS_ENABLED === "true" &&
    process.env.GOOGLE_PLACES_POLICY_REVIEWED === "true" &&
    process.env.GOOGLE_PLACES_SERVER_API_KEY,
  );
}

catalogRouter.get("/experiences/:id/place-photos", async (req, res) => {
  res.set("Cache-Control", "no-store, private");
  const id = z.uuid().safeParse(req.params.id);
  if (!id.success) return sendError(res, 404, "NOT_FOUND", "Pengalaman tidak ditemukan.");
  limitPlacePhotos(req.ip ?? "guest");
  const row = await catalogDetail(id.data);
  if (!row || row.isDemo) return sendError(res, 404, "NOT_FOUND", "Pengalaman tidak ditemukan.");
  if (!canShowPlacePhotos(id.data)) {
    res.json({ items: [] });
    return;
  }
  limitTotalPlacePhotos("places");
  const items = await fetchVerifiedPlacePhotos({
    experienceId: id.data,
    enabled: true,
    apiKey: process.env.GOOGLE_PLACES_SERVER_API_KEY,
  });
  res.json({ items });
});

catalogRouter.get("/categories", async (_req, res) => {
  const items = await prisma.category.findMany({
    select: { code: true, label: true, sortOrder: true },
    orderBy: [{ sortOrder: "asc" }, { code: "asc" }],
  });
  res.json({ items });
});

catalogRouter.get("/experiences", async (req, res) => {
  const query = listQuery.safeParse(req.query);
  if (!query.success) {
    sendError(res, 400, "INVALID_INPUT", "Filter katalog tidak valid.");
    return;
  }
  const rows = await catalogRows({ ...query.data, limit: query.data.limit ?? 30 });
  res.json({ items: rows.map(experienceView) });
});

catalogRouter.get("/experiences/:id", async (req, res) => {
  const id = z.uuid().safeParse(req.params.id);
  if (!id.success) {
    sendError(res, 404, "NOT_FOUND", "Pengalaman tidak ditemukan.");
    return;
  }
  const row = await catalogDetail(id.data);
  if (!row) {
    sendError(res, 404, "NOT_FOUND", "Pengalaman tidak ditemukan.");
    return;
  }
  res.json({ ...experienceView(row), placesPhotosAvailable: !row.isDemo && canShowPlacePhotos(id.data) });
});
