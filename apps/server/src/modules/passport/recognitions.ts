import { randomUUID } from "node:crypto";
import prisma from "@makassar-quest/db";
import { ApiError } from "../../http";
import { gemini } from "../../lib/gemini";
import { recognizePhoto } from "../ai/interpretation";
import { catalogDetail, catalogRows } from "../catalog/repository";
import { dropStagedPhoto, readStagedPhoto, savePrivatePhoto, stagePhoto, stagingLifetime } from "./media";

export const stampInclude = { collectible: true } as const;

export function stampView(stamp: {
  id: string; collectibleId: string; collectedAt: Date;
  collectible: { experienceId: string; name: string; collection: string; assetKey: string | null };
}) {
  const { experienceId, name, collection, assetKey } = stamp.collectible;
  return { id: stamp.id, collectibleId: stamp.collectibleId, experienceId, name, collection, assetKey, collectedAt: stamp.collectedAt };
}

export function memoryView(memory: {
  id: string; experienceId: string; source: string; capturedAt: Date;
}, origin: string) {
  return {
    id: memory.id, experienceId: memory.experienceId, source: memory.source, capturedAt: memory.capturedAt,
    mediaUrl: new URL(`/api/v1/memories/${memory.id}/media`, origin).toString(),
  };
}

export async function startRecognition(userId: string, photo: Buffer) {
  const catalog = await catalogRows();
  const id = randomUUID();
  const expiresAt = new Date(Date.now() + stagingLifetime);
  await stagePhoto(id, photo);
  let source: "AI" | "MANUAL" = "AI";
  let status: "READY" | "FAILED" = "READY";
  let candidateIds: string[] = [];
  let failureCode: string | null = null;
  try {
    candidateIds = await recognizePhoto(gemini, photo,
      catalog.map(({ id, name, recognitionHint }) => ({ id, name, recognitionHint })));
  } catch {
    source = "MANUAL";
    status = "FAILED";
    failureCode = "RECOGNITION_UNAVAILABLE";
  }
  try {
    await prisma.recognition.create({
      data: { id, userId, candidateIds, status, source, stagingRef: id, expiresAt, failureCode },
    });
  } catch (error) {
    await dropStagedPhoto(id).catch(() => console.error("Photo staging cleanup failed"));
    throw error;
  }

  const message = candidateIds.length ? "Konfirmasi pengalaman yang cocok." : "Pilih pengalaman secara manual.";
  return { id, status, source, candidateIds, expiresAt, message };
}

export async function confirmRecognition(userId: string, id: string, experienceId: string, origin: string) {
  const response = await prisma.$transaction(async (tx) => {
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${`mq:recognition:${id}`}::text, 0))`;
    const recognition = await tx.recognition.findFirst({ where: { id, userId }, include: { memory: true } });
    if (!recognition) throw new ApiError(404, "NOT_FOUND", "Hasil pengenalan tidak ditemukan.");
    if (recognition.memory) {
      if (recognition.memory.experienceId !== experienceId) {
        throw new ApiError(409, "ALREADY_CONFIRMED", "Foto telah dikonfirmasi untuk pengalaman lain.");
      }
      const stamp = await tx.passportStamp.findFirstOrThrow({
        where: { userId, collectible: { experienceId } }, include: stampInclude,
      });
      return {
        created: false,
        memory: memoryView(recognition.memory, origin),
        stamp: stampView(stamp),
        isNewStamp: stamp.firstMemoryId === recognition.memory.id,
      };
    }
    const now = new Date();
    if (!recognition.stagingRef || recognition.expiresAt <= now) {
      throw new ApiError(410, "EXPIRED", "Foto sementara kedaluwarsa. Unggah kembali.");
    }
    const experience = await catalogDetail(experienceId, tx);
    if (!experience?.collectible) throw new ApiError(422, "INVALID_INPUT", "Pengalaman tidak tersedia.");
    const photo = await readStagedPhoto(recognition.stagingRef);
    const privateMediaRef = await savePrivatePhoto(id, photo);
    const source = Array.isArray(recognition.candidateIds) && recognition.candidateIds.includes(experienceId) ? "AI" : "MANUAL";
    const memory = await tx.memory.create({
      data: { userId, experienceId, recognitionId: id, privateMediaRef, capturedAt: recognition.createdAt, source },
    });
    const collectibleId = experience.collectible.id;
    const { count } = await tx.passportStamp.createMany({
      data: { userId, collectibleId, firstMemoryId: memory.id, collectedAt: now }, skipDuplicates: true,
    });
    const stamp = await tx.passportStamp.findUniqueOrThrow({
      where: { userId_collectibleId: { userId, collectibleId } }, include: stampInclude,
    });
    await tx.recognition.update({
      where: { id }, data: { confirmedExperienceId: experienceId, status: "CONFIRMED", stagingRef: null },
    });
    return { created: true, memory: memoryView(memory, origin), stamp: stampView(stamp), isNewStamp: count === 1 };
  }, { timeout: 20_000 });

  await dropStagedPhoto(id).catch(() => console.error("Photo staging cleanup failed"));
  return response;
}
