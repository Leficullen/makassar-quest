import prisma from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import express, { Router, type Request, type Response } from "express";
import { z } from "zod";
import { ApiError } from "../../http";
import { productAccess } from "../../product-access";
import { rateLimit } from "../../rate-limit";
import { visibleExperience } from "../catalog/repository";
import { imageLimit, normalizePhoto, readPrivatePhoto } from "./media";
import { confirmRecognition, memoryView, stampInclude, stampView, startRecognition } from "./recognitions";

const limitRecognition = rateLimit(6);
const confirmation = z.strictObject({ experienceId: z.uuid() });
const rawUpload = express.raw({ type: "multipart/form-data", limit: imageLimit + 32 * 1024, inflate: false });

async function multipart(req: Request) {
  const contentType = req.get("content-type");
  if (!contentType || !Buffer.isBuffer(req.body)) {
    throw new ApiError(400, "INVALID_INPUT", "Unggah foto dan persetujuan sebagai multipart/form-data.");
  }
  const body = new Uint8Array(req.body);
  try {
    return await new Response(body, { headers: { "Content-Type": contentType } }).formData();
  } catch {
    throw new ApiError(400, "INVALID_INPUT", "Format unggahan tidak valid.");
  }
}

function idOrNotFound(value: unknown) {
  const id = z.uuid().safeParse(value);
  if (!id.success) throw new ApiError(404, "NOT_FOUND", "Data tidak ditemukan.");
  return id.data;
}

export const passportRouter: Router = Router();

function readUpload(req: Request, res: Response): Promise<void> {
  return new Promise((resolve, reject) => {
    rawUpload(req, res, (error?: { type?: string }) => {
      if (error?.type === "entity.too.large") {
        reject(new ApiError(413, "IMAGE_TOO_LARGE", "Ukuran foto maksimal 5 MB."));
      } else if (error) {
        reject(error);
      } else {
        resolve();
      }
    });
  });
}

passportRouter.post("/recognitions", productAccess("TOURIST", async (req, res, user) => {
  limitRecognition(user.id);
  await readUpload(req, res);
  const form = await multipart(req);
  const image = form.get("image");
  if (form.getAll("image").length !== 1 || form.getAll("consent").length !== 1 ||
      [...form.keys()].some((key) => key !== "image" && key !== "consent") ||
      form.get("consent") !== "true" || !(image instanceof File)) {
    throw new ApiError(400, "INVALID_INPUT", "Satu foto dan persetujuan diperlukan.");
  }
  res.status(201).json(await startRecognition(user.id, await normalizePhoto(image)));
}));

passportRouter.post("/recognitions/:id/confirm", productAccess("TOURIST", async (req, res, user) => {
  const { experienceId } = confirmation.parse(req.body);
  const id = idOrNotFound(req.params.id);
  const { created, ...result } = await confirmRecognition(user.id, id, experienceId, env.BETTER_AUTH_URL);
  res.status(created ? 201 : 200).json(result);
}));

passportRouter.get("/passport", productAccess("TOURIST", async (_req, res, user) => {
  const [stamps, totalCollectibles] = await Promise.all([
    prisma.passportStamp.findMany({
      where: { userId: user.id, ...(!env.DEMO_MODE && { collectible: { experience: { isDemo: false } } }) },
      include: stampInclude, orderBy: [{ collectedAt: "desc" }, { id: "asc" }],
    }),
    prisma.collectible.count({ where: { experience: visibleExperience } }),
  ]);
  res.json({ stamps: stamps.map(stampView), collectedCount: stamps.length, totalCollectibles });
}));

passportRouter.get("/passport/stamps/:id", productAccess("TOURIST", async (req, res, user) => {
  const id = idOrNotFound(req.params.id);
  const stamp = await prisma.passportStamp.findFirst({
    where: { id, userId: user.id, ...(!env.DEMO_MODE && { collectible: { experience: { isDemo: false } } }) },
    include: stampInclude,
  });
  if (!stamp) throw new ApiError(404, "NOT_FOUND", "Stamp tidak ditemukan.");
  const experienceId = stamp.collectible.experienceId;
  const [memories, visits] = await Promise.all([
    prisma.memory.findMany({ where: { userId: user.id, experienceId },
      orderBy: [{ capturedAt: "desc" }, { id: "asc" }] }),
    prisma.verifiedVisit.count({ where: { userId: user.id, experienceId } }),
  ]);
  res.json({
    stamp: stampView(stamp), memories: memories.map((memory) => memoryView(memory, env.BETTER_AUTH_URL)),
    isVerifiedVisit: visits > 0,
  });
}));

passportRouter.get("/memories/:id/media", productAccess("TOURIST", async (req, res, user) => {
  const id = idOrNotFound(req.params.id);
  const memory = await prisma.memory.findFirst({
    where: { id, userId: user.id, ...(!env.DEMO_MODE && { experience: { isDemo: false } }) },
    select: { privateMediaRef: true },
  });
  if (!memory) throw new ApiError(404, "NOT_FOUND", "Foto tidak ditemukan.");
  res.type("image/jpeg").send(await readPrivatePhoto(memory.privateMediaRef));
}));
