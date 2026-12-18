import { createHash } from "node:crypto";
import { mkdir, readFile, readdir, rm, stat, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { env } from "@makassar-quest/env/server";
import sharp from "sharp";
import { S3Client, PutObjectCommand, GetObjectCommand } from "@aws-sdk/client-s3";
import { ApiError } from "../../http";
import { cloudinary, uploadFile } from "../../lib/storage";

export const imageLimit = 5 * 1024 * 1024;
export const stagingLifetime = 15 * 60 * 1000;

const databaseNamespace = createHash("sha256").update(env.DATABASE_URL).digest("hex").slice(0, 24);
const mediaRoot = resolve(process.env.MQ_MEDIA_DIRECTORY || join(tmpdir(), "makassar-quest", databaseNamespace));
const stagingDirectory = join(mediaRoot, "staging");
const localDirectory = join(mediaRoot, "private");
const r2Values = [process.env.R2_ENDPOINT, process.env.R2_BUCKET, process.env.R2_ACCESS_KEY_ID, process.env.R2_SECRET_ACCESS_KEY];
if (r2Values.some(Boolean) && !r2Values.every(Boolean)) {
  throw new Error("Set all R2_ENDPOINT, R2_BUCKET, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY values.");
}
const r2 = r2Values.every(Boolean) ? new S3Client({
  region: "auto",
  endpoint: process.env.R2_ENDPOINT,
  credentials: {
    accessKeyId: process.env.R2_ACCESS_KEY_ID!,
    secretAccessKey: process.env.R2_SECRET_ACCESS_KEY!,
  },
  requestHandler: { requestTimeout: 10_000 },
  maxAttempts: 2,
}) : null;
const hasCloudinary = Boolean(process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY && process.env.CLOUDINARY_API_SECRET);

async function storageDirectory(path: string) {
  await mkdir(path, { recursive: true, mode: 0o700 });
}

export async function normalizePhoto(photo: File) {
  if (photo.size > imageLimit) throw new ApiError(413, "IMAGE_TOO_LARGE", "Ukuran foto maksimal 5 MB.");
  const data = Buffer.from(await photo.arrayBuffer());
  try {
    const image = sharp(data, { limitInputPixels: 30_000_000, failOn: "error" });
    const { format } = await image.metadata();
    if (format !== "jpeg" && format !== "png" && format !== "webp") throw new Error("Unsupported image format");
    return await image.rotate().resize({ width: 1400, height: 1400, fit: "inside", withoutEnlargement: true }).jpeg({ quality: 84 }).toBuffer();
  } catch {
    throw new ApiError(422, "INVALID_IMAGE", "Pilih foto JPEG, PNG, atau WebP yang valid.");
  }
}

export async function stagePhoto(id: string, data: Buffer) {
  await storageDirectory(stagingDirectory);
  await writeFile(join(stagingDirectory, id), data, { mode: 0o600, flag: "wx" });
}

export async function dropStagedPhoto(id: string) {
  await rm(join(stagingDirectory, id), { force: true });
}

export async function readStagedPhoto(id: string) {
  try {
    return await readFile(join(stagingDirectory, id));
  } catch (error) {
    if ((error as NodeJS.ErrnoException).code !== "ENOENT") throw error;
    throw new ApiError(410, "EXPIRED", "Foto sementara sudah tidak tersedia. Unggah kembali.");
  }
}

async function cleanupExpiredPhotoBytes() {
  const files = await readdir(stagingDirectory).catch((error: NodeJS.ErrnoException) => {
    if (error.code === "ENOENT") return [];
    throw error;
  });
  const cutoff = Date.now() - stagingLifetime;
  await Promise.all(files.map(async (file) => {
    const details = await stat(join(stagingDirectory, file)).catch((error: NodeJS.ErrnoException) => {
      if (error.code === "ENOENT") return null;
      throw error;
    });
    if (details?.isFile() && details.mtimeMs <= cutoff) await dropStagedPhoto(file);
  }));
}

export function schedulePhotoCleanup() {
  const cleanup = () => void cleanupExpiredPhotoBytes().catch(() => console.error("Photo staging cleanup failed"));
  cleanup();
  setInterval(cleanup, 60_000).unref();
}

export async function savePrivatePhoto(id: string, photo: Buffer) {
  if (r2) {
    try {
      const key = `memories/${id}.jpg`;
      await r2.send(new PutObjectCommand({
        Bucket: process.env.R2_BUCKET!,
        Key: key,
        Body: photo,
        ContentType: "image/jpeg",
      }), { abortSignal: AbortSignal.timeout(10_000) });
      return `r2:${key}`;
    } catch {
      throw new ApiError(503, "SERVICE_UNAVAILABLE", "Foto belum dapat disimpan. Coba lagi.");
    }
  }
  if (hasCloudinary) {
    try {
      const result = await uploadFile(`data:image/jpeg;base64,${photo.toString("base64")}`, {
        type: "authenticated", resource_type: "image", public_id: `makassar-quest/${id}`,
        overwrite: false, timeout: 10_000,
      });
      return `cloud:${result.public_id}`;
    } catch {
      throw new ApiError(503, "SERVICE_UNAVAILABLE", "Foto belum dapat disimpan. Coba lagi.");
    }
  }
  if (!env.DEMO_MODE || env.NODE_ENV === "production") {
    throw new ApiError(503, "SERVICE_UNAVAILABLE", "Penyimpanan foto privat belum tersedia.");
  }
  await storageDirectory(localDirectory);
  await writeFile(join(localDirectory, id), photo, { mode: 0o600 });
  return `local:${id}`;
}

export async function readPrivatePhoto(reference: string): Promise<Buffer> {
  if (reference.startsWith("local:")) return readFile(join(localDirectory, reference.slice(6)));

  try {
    if (reference.startsWith("r2:")) {
      if (!r2) throw new Error("R2 not configured");
      const result = await r2.send(new GetObjectCommand({
        Bucket: process.env.R2_BUCKET!,
        Key: reference.slice(3),
      }), { abortSignal: AbortSignal.timeout(10_000) });
      if (!result.Body) throw new Error("Missing media body");
      return Buffer.from(await result.Body.transformToByteArray());
    }
    if (!reference.startsWith("cloud:") || !hasCloudinary) throw new Error("Unknown media reference");
    const url = cloudinary.utils.private_download_url(reference.slice(6), "jpg", {
      type: "authenticated", expires_at: Math.floor(Date.now() / 1000) + 60,
    });
    const result = await fetch(url, { signal: AbortSignal.timeout(10_000) });
    if (!result.ok) throw new Error("Media download failed");
    return Buffer.from(await result.arrayBuffer());
  } catch {
    throw new ApiError(503, "SERVICE_UNAVAILABLE", "Foto belum dapat dimuat. Coba lagi.");
  }
}
