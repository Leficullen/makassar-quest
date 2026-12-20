import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { createDatabase } from "./client";

const base = new URL("../../../docs/catalog/v1/data/", import.meta.url);
const load = async <T>(name: string): Promise<T> => JSON.parse(await readFile(new URL(name, base), "utf8")) as T;
type Item = { id: string; category: string; name: string; description: string; area: string | null; location: { latitude: number; longitude: number } | null; durationMinutes: number | null; priceMinIdr: number | null; priceMaxIdr: number | null; imageAsset: string | null; recognitionHint: string | null; collectibleId: string; active: boolean; isDemo: boolean };
type Collectible = { id: string; experienceId: string; name: string; collection: string; assetKey: string | null };
const uuid = (namespace: string, name: string) => {
  const bytes = createHash("sha1").update(Buffer.from(namespace.replaceAll("-", ""), "hex")).update(name).digest().subarray(0, 16);
  bytes[6] = (bytes[6]! & 15) | 0x50; bytes[8] = (bytes[8]! & 63) | 0x80;
  const h = bytes.toString("hex");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
};
const namespace = uuid("6ba7b811-9dad-11d1-80b4-00c04fd430c8", "urn:makassar-quest:catalog:v1");
const args = new Set(process.argv.slice(2));
if ([...args].some((arg) => !["--apply", "--all", "--zenbook"].includes(arg))) throw new Error("Usage: bun packages/db/src/import-catalog.ts [--all] [--apply] [--zenbook]");
const databaseUrl = process.env.DATABASE_URL;
const zenbook = args.has("--zenbook");
if (!databaseUrl || (process.env.NODE_ENV === "production" && !zenbook)) throw new Error("Use an explicit isolated local test/dev database and non-production NODE_ENV.");
const target = new URL(databaseUrl);
if (!["postgres:", "postgresql:"].includes(target.protocol) || !["localhost", "127.0.0.1", "[::1]"].includes(target.hostname) || !(zenbook ? target.pathname === "/makassar_quest_dev" : /^\/makassar_quest_(dev|test|demo)(_[a-z0-9]+)*$/.test(target.pathname)) || target.search || target.hash) {
  throw new Error("Only isolated local makassar_quest_dev/test/demo databases are allowed.");
}
if (zenbook && process.env.MQ_IMPORT_TARGET !== "ZENBOOK_MAKASSAR_QUEST_DEV") throw new Error("Set MQ_IMPORT_TARGET=ZENBOOK_MAKASSAR_QUEST_DEV after confirming the database target and backup.");
const [items, collectibles, priority, seed] = await Promise.all([
  load<Item[]>("experiences.json"), load<Collectible[]>("collectibles.json"), load<{ experienceIds: string[] }>("priority-import.json"),
  JSON.parse(await readFile(new URL("../../../docs/demo.seed.json", import.meta.url), "utf8")) as { categories: { code: string; label: string; sortOrder: number }[] },
]);
const selected = items.filter((item) => args.has("--all") || priority.experienceIds.includes(item.id));
const db = createDatabase(databaseUrl);
try {
  const plans = await Promise.all(selected.map(async (item) => {
    const collectible = collectibles.find((entry) => entry.id === item.collectibleId && entry.experienceId === item.id);
    if (!collectible || item.isDemo || !item.active || (item.location && (!Number.isFinite(item.location.latitude) || !Number.isFinite(item.location.longitude)))) throw new Error(`Invalid dataset entry: ${item.id}`);
    const id = uuid(namespace, item.id); const collectibleId = uuid(namespace, collectible.id);
    const [existing, existingCollectible, byExperience, sameName] = await Promise.all([
      db.experience.findUnique({ where: { id } }), db.collectible.findUnique({ where: { id: collectibleId } }),
      db.collectible.findUnique({ where: { experienceId: id } }),
      db.experience.findFirst({ where: { name: { equals: item.name, mode: "insensitive" }, NOT: { id } }, select: { id: true } }),
    ]);
    const desired = { categoryCode: item.category, name: item.name, description: item.description, area: item.area, latitude: item.location?.latitude ?? null, longitude: item.location?.longitude ?? null, durationMinutes: item.durationMinutes, priceMinIdr: item.priceMinIdr, priceMaxIdr: item.priceMaxIdr, imageAsset: item.imageAsset, recognitionHint: item.recognitionHint, active: item.active, isDemo: false };
    const collectibleFields = { experienceId: id, name: collectible.name, collection: collectible.collection, assetKey: collectible.assetKey };
    const diff = existing ? Object.keys(desired).filter((key) => existing[key as keyof typeof desired] !== desired[key as keyof typeof desired]) : [];
    const collectibleDiff = existingCollectible ? Object.keys(collectibleFields).filter((key) => existingCollectible[key as keyof typeof collectibleFields] !== collectibleFields[key as keyof typeof collectibleFields]) : [];
    const conflict = sameName || (byExperience && byExperience.id !== collectibleId) || (existingCollectible && existingCollectible.experienceId !== id) || (existing && existing.isDemo);
    const status = conflict || diff.length || collectibleDiff.length || Boolean(existing) !== Boolean(existingCollectible) ? "REVIEW" : existing ? "SKIP" : "CREATE";
    return { alias: item.id, id, collectibleId, desired, collectibleFields, status, diff, collectibleDiff };
  }));
  for (const p of plans) console.log(`${p.status} ${p.alias} ${p.id}${p.diff.length ? ` fields=${p.diff.join(",")}` : ""}${p.collectibleDiff.length ? ` collectible=${p.collectibleDiff.join(",")}` : ""}`);
  console.log(JSON.stringify({ mode: args.has("--apply") ? "apply" : "dry-run", create: plans.filter((p) => p.status === "CREATE").length, update: 0, skip: plans.filter((p) => p.status === "SKIP").length, review: plans.filter((p) => p.status === "REVIEW").length }));
  if (args.has("--apply")) {
    if (plans.some((p) => p.status === "REVIEW")) throw new Error("Conflicts require manual review; no records imported.");
    await db.$transaction(async (tx) => {
      for (const category of seed.categories) await tx.category.upsert({ where: { code: category.code }, create: category, update: {} });
      for (const p of plans.filter((plan) => plan.status === "CREATE")) {
        await tx.experience.create({ data: { id: p.id, ...p.desired } });
        await tx.collectible.create({ data: { id: p.collectibleId, ...p.collectibleFields } });
      }
    });
  }
} finally { await db.$disconnect(); }
