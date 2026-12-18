import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { hashPassword } from "better-auth/crypto";
import { createDatabase } from "./client";
import { demoChallengeCode } from "./seed-challenge";

const seed = JSON.parse(await readFile(new URL("../../../docs/demo.seed.json", import.meta.url), "utf8")) as typeof import("../../../docs/demo.seed.json");
const databaseUrl = process.env.DATABASE_URL;
if (process.env.DEMO_MODE !== "true" || process.env.NODE_ENV === "production" || !databaseUrl) {
  throw new Error("Seed requires DEMO_MODE=true and an explicit non-production DATABASE_URL.");
}

const target = new URL(databaseUrl);
if (!["postgresql:", "postgres:"].includes(target.protocol) ||
    !["localhost", "127.0.0.1", "[::1]"].includes(target.hostname) ||
    !/^\/makassar_quest_(dev|test|demo)(_[a-z0-9]+)*$/.test(target.pathname) ||
    target.search || target.hash) {
  throw new Error("Seed requires an isolated local makassar_quest_dev, test or demo database.");
}

if (seed.demoOnly !== true || !seed.users.every((user) => user.isDemo && user.email.endsWith("@example.invalid"))) {
  throw new Error("Only the synthetic demo fixture is supported.");
}
const challengeSecret = process.env.DEMO_CHALLENGE_SECRET;
if (!challengeSecret || challengeSecret.length < 32) {
  throw new Error("DEMO_CHALLENGE_SECRET must contain at least 32 characters.");
}

function demoId(alias: string): string {
  const namespace = Buffer.from("52b2b55fcc604ec48c6bc62f724faedb6", "hex");
  const bytes = createHash("sha1").update(namespace).update(alias).digest().subarray(0, 16);
  bytes[6] = (bytes.readUInt8(6) & 0x0f) | 0x50;
  bytes[8] = (bytes.readUInt8(8) & 0x3f) | 0x80;
  const hex = bytes.toString("hex");
  return [hex.slice(0, 8), hex.slice(8, 12), hex.slice(12, 16), hex.slice(16, 20), hex.slice(20)].join("-");
}

const accounts = await Promise.all(seed.users.map(async (user) => {
  const password = process.env[user.passwordEnv];
  if (!password || password.length < 12 || password.length > 128) {
    throw new Error(`${user.passwordEnv} must contain 12 to 128 characters.`);
  }
  const role = user.role === "DEMO_MERCHANT" ? "DEMO_MERCHANT" as const : "TOURIST" as const;
  return { ...user, role, passwordHash: await hashPassword(password) };
}));

const seededAt = Date.now();
const offset = (minutes: number) => new Date(seededAt + minutes * 60_000);
const db = createDatabase(databaseUrl);
try {
  await db.$transaction(async (tx) => {
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(7312026)`;
    for (const category of seed.categories) {
      await tx.category.upsert({ where: { code: category.code }, create: category, update: {} });
    }
    for (const item of seed.experiences) {
      const { id: alias, category, collectibleId: _collectible, location, ...fields } = item;
      const id = demoId(alias);
      await tx.experience.upsert({
        where: { id }, create: { id, categoryCode: category, ...fields, ...location }, update: {},
      });
    }
    for (const { id: alias, experienceId, ...fields } of seed.collectibles) {
      const id = demoId(alias);
      await tx.collectible.upsert({
        where: { id }, create: { id, experienceId: demoId(experienceId), ...fields }, update: {},
      });
    }
    for (const { id: alias, ...fields } of seed.merchants) {
      const id = demoId(alias);
      await tx.merchant.upsert({ where: { id }, create: { id, ...fields }, update: {} });
    }
    for (const item of seed.campaigns) {
      const { id: alias, merchantId, requiredExperienceIds, startsAtOffsetMinutes, endsAtOffsetMinutes, ...fields } = item;
      const id = demoId(alias);
      await tx.campaign.upsert({
        where: { id },
        create: {
          id, merchantId: demoId(merchantId), ...fields,
          startsAt: offset(startsAtOffsetMinutes), endsAt: offset(endsAtOffsetMinutes),
          requirements: { create: requiredExperienceIds.map((experienceId) => ({ experienceId: demoId(experienceId) })) },
        },
        update: {},
      });
    }
    for (const user of accounts) {
      const id = demoId(user.id);
      await tx.user.upsert({
        where: { id },
        create: {
          id, role: user.role, isDemo: true, email: user.email, name: user.displayName,
          merchantId: user.merchantId ? demoId(user.merchantId) : null,
          accounts: {
            create: { id: demoId(`credential:${user.id}`), providerId: "credential", accountId: id, password: user.passwordHash },
          },
        },
        update: {},
      });
    }
    for (const { userId: alias, ...fields } of seed.preferences) {
      const userId = demoId(alias);
      await tx.preference.upsert({ where: { userId }, create: { userId, ...fields }, update: {} });
    }
    for (const { id: alias, experienceId, opensAtOffsetMinutes, expiresAtOffsetMinutes, active } of seed.checkinChallenges) {
      const id = demoId(alias);
      const code = demoChallengeCode(challengeSecret, target.pathname, alias);
      const codeHash = createHash("sha256").update(code).digest("hex");
      const challenge = await tx.checkinChallenge.upsert({
        where: { id },
        create: {
          id, experienceId: demoId(experienceId), codeHash, active, isDemo: true,
          opensAt: offset(opensAtOffsetMinutes), expiresAt: offset(expiresAtOffsetMinutes),
        },
        update: {},
      });
      if (challenge.codeHash !== codeHash) {
        throw new Error("Challenge secret differs from the original seed. Use its original secret or a new isolated database.");
      }
    }
  });
  console.log("Synthetic demo data loaded. Existing rows and challenge windows preserved.");
} finally {
  await db.$disconnect();
}
