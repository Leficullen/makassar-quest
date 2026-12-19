import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { createDatabase } from "./client";

const args = new Set(process.argv.slice(2));
if ([...args].some((arg) => arg !== "--apply")) throw new Error("Usage: bun packages/db/src/import-sample-offers.ts [--apply]");
const url = process.env.DATABASE_URL;
if (!url || process.env.NODE_ENV === "production") throw new Error("An isolated local non-production database is required.");
const target = new URL(url);
if (!["postgres:", "postgresql:"].includes(target.protocol) || !["localhost", "127.0.0.1", "[::1]"].includes(target.hostname) || !/^\/makassar_quest_(dev|test|demo)(_[a-z0-9]+)*$/.test(target.pathname) || target.search || target.hash) throw new Error("Only isolated local makassar_quest_dev/test/demo databases are allowed.");
const data = new URL("../../../docs/catalog/v1/data/", import.meta.url);
type Merchant = { id: string; name: string; description: string };
type Campaign = { id: string; merchantId: string; title: string; requiredExperienceIds: string[]; discountPercent: number; minSpendIdr: number; quotaTotal: number; quotaRemaining: number; startsAtOffsetMinutes: number; endsAtOffsetMinutes: number; active: boolean; isDemo: boolean; operation: string };
const merchants = JSON.parse(await readFile(new URL("staging-merchant-display-overrides.json", data), "utf8")) as Merchant[];
const campaigns = JSON.parse(await readFile(new URL("staging-campaigns.json", data), "utf8")) as Campaign[];
function demoId(alias: string) {
  const bytes = createHash("sha1").update(Buffer.from("52b2b55fcc604ec48c6bc62f724faedb6", "hex")).update(alias).digest().subarray(0, 16);
  bytes[6] = (bytes[6]! & 15) | 0x50; bytes[8] = (bytes[8]! & 63) | 0x80;
  const h = bytes.toString("hex"); return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`;
}
const db = createDatabase(url);
try {
  const existingMerchants = await db.merchant.findMany({ where: { id: { in: merchants.map((m) => demoId(m.id)) } } });
  const existingCampaigns = await db.campaign.findMany({ where: { id: { in: campaigns.map((c) => demoId(c.id)) } } });
  const experienceIds = [...new Set(campaigns.flatMap((c) => c.requiredExperienceIds))].map(demoId);
  const experiences = await db.experience.findMany({ where: { id: { in: experienceIds } }, select: { id: true, isDemo: true } });
  if (existingMerchants.length !== merchants.length || existingMerchants.some((m) => !m.isDemo) || experiences.length !== experienceIds.length || experiences.some((e) => !e.isDemo)) throw new Error("Missing or non-synthetic seed merchant/experience; no changes made.");
  for (const c of campaigns) {
    const existing = existingCampaigns.find((row) => row.id === demoId(c.id));
    if ((c.operation === "DISPLAY_TITLE_ONLY" && !existing) || (existing && (!existing.isDemo || existing.merchantId !== demoId(c.merchantId)))) throw new Error(`Campaign requires manual review: ${c.id}`);
  }
  for (const m of merchants) {
    const old = existingMerchants.find((row) => row.id === demoId(m.id))!;
    console.log(`${old.name === m.name && old.description === m.description ? "SKIP" : "UPDATE"} merchant ${m.id}: ${old.name} -> ${m.name}`);
  }
  for (const c of campaigns) {
    const old = existingCampaigns.find((row) => row.id === demoId(c.id));
    console.log(`${!old ? "CREATE" : old.title === c.title || c.operation !== "DISPLAY_TITLE_ONLY" ? "SKIP" : "UPDATE"} campaign ${c.id}${old ? `: ${old.title} -> ${c.title}` : ""}`);
  }
  if (args.has("--apply")) await db.$transaction(async (tx) => {
    for (const m of merchants) {
      const old = existingMerchants.find((row) => row.id === demoId(m.id))!;
      if (old.name !== m.name || old.description !== m.description) await tx.merchant.update({ where: { id: demoId(m.id) }, data: { name: m.name, description: m.description } });
    }
    for (const c of campaigns) {
      const id = demoId(c.id);
      if (c.operation === "DISPLAY_TITLE_ONLY") {
        if (existingCampaigns.find((row) => row.id === id)?.title !== c.title) await tx.campaign.update({ where: { id }, data: { title: c.title } });
      }
      else if (c.operation === "OPTIONAL_NEW_STAGING_FIXTURE") {
        const now = Date.now();
        await tx.campaign.upsert({ where: { id }, update: {}, create: {
          id, merchantId: demoId(c.merchantId), title: c.title, discountPercent: c.discountPercent, minSpendIdr: c.minSpendIdr,
          quotaTotal: c.quotaTotal, quotaRemaining: c.quotaRemaining, active: c.active, isDemo: true,
          startsAt: new Date(now + c.startsAtOffsetMinutes * 60_000), endsAt: new Date(now + c.endsAtOffsetMinutes * 60_000),
          requirements: { create: c.requiredExperienceIds.map((alias) => ({ experienceId: demoId(alias) })) },
        } });
      } else throw new Error(`Unknown campaign operation: ${c.operation}`);
    }
  });
  console.log(args.has("--apply") ? "Sample offers applied locally." : "Dry run only; no changes made.");
} finally { await db.$disconnect(); }
