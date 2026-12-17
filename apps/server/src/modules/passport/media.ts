import { createHash } from "node:crypto";
import { mkdir, readFile, readdir, rm, stat, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { env } from "@makassar-quest/env/server";
import sharp from "sharp";
import { ApiError } from "../../http";
import { cloudinary, uploadFile } from "../../lib/storage";

export const imageLimit = 5 * 1024 * 1024;
export const stagingLifetime = 15 * 60 * 1000;

const databaseNamespace = createHash("sha256").update(env.DATABASE_URL).digest("hex").slice(0, 24);
const mediaRoot = resolve(process.env.MQ_MEDIA_DIRECTORY || join(tmpdir(), "makassar-quest", databaseNamespace));
const stagingDirectory = join(mediaRoot, "staging");
const localDirectory = join(mediaRoot, "private");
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
