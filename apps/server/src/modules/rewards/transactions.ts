import prisma from "@makassar-quest/db";
import { ApiError } from "../../http";
import { hash, issueToken } from "./tokens";
import { campaignInclude, campaignView, redemptionInclude, voucherInclude, type Voucher } from "./views";

type Transaction = Parameters<Parameters<typeof prisma.$transaction>[0]>[0];

export const rewardNotFound = () => new ApiError(404, "NOT_FOUND", "Reward tidak ditemukan.");
export const voucherNotFound = () => new ApiError(404, "NOT_FOUND", "Voucher tidak ditemukan.");

async function lock(tx: Transaction, key: string) {
  await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${key}::text, 0))`;
}

async function prepareAction(
  tx: Transaction, userId: string, action: "claim" | "redeem", key: string, value: string,
) {
  const scope = { userId, action, key };
  const requestHash = hash(value);
  await lock(tx, `mq:action:${action}:${userId}:${key}`);
  const previous = await tx.idempotency.findUnique({ where: { userId_action_key: scope } });
  if (previous && previous.requestHash !== requestHash) {
    throw new ApiError(409, "IDEMPOTENCY_CONFLICT", "Kunci permintaan telah dipakai untuk tindakan lain.");
  }
  return {
    resourceId: previous?.resourceId,
    remember: async (resourceId: string) => {
      await tx.idempotency.create({ data: { ...scope, requestHash, resourceId } });
    },
  };
}

export async function claimReward(userId: string, campaignId: string, key: string): Promise<{ voucher: Voucher; created: boolean }> {
  return prisma.$transaction(async (tx) => {
    const action = await prepareAction(tx, userId, "claim", key, campaignId);
    await lock(tx, `mq:campaign:${campaignId}`);

    const existing = await tx.voucher.findUnique({
      where: { userId_campaignId: { userId, campaignId } }, include: voucherInclude,
    });
    if (existing) {
      if (!existing.campaign.isDemo) throw rewardNotFound();
      if (!action.resourceId) await action.remember(existing.id);
      return { voucher: existing, created: false };
    }
    const campaign = await tx.campaign.findFirst({
      where: { id: campaignId, isDemo: true, requirements: { every: { experience: { isDemo: true } } } }, include: campaignInclude,
    });
    if (!campaign) throw rewardNotFound();
    const visits = await tx.verifiedVisit.findMany({
      where: { userId, isDemo: true, experienceId: { in: campaign.requirements.map((row) => row.experienceId) } },
      select: { experienceId: true },
    });
    const now = new Date();
    const state = campaignView(campaign, true, new Set(visits.map((row) => row.experienceId)), undefined, now);
    if (state.status === "EXPIRED") throw new ApiError(410, "EXPIRED", "Kampanye telah berakhir.");
    if (state.status !== "ELIGIBLE") {
      const reason = state.lockedReasons[0] ?? "INACTIVE";
      throw new ApiError(409, reason, "Syarat reward belum terpenuhi.", {
        missingExperienceIds: state.missingExperienceIds,
      });
    }
    const { count } = await tx.campaign.updateMany({
      where: { id: campaignId, active: true, quotaRemaining: { gt: 0 }, endsAt: { gt: now } },
      data: { quotaRemaining: { decrement: 1 } },
    });
    if (count !== 1) throw new ApiError(409, "QUOTA_EXHAUSTED", "Kuota reward sudah habis.");
    const voucher = await tx.voucher.create({
      data: { userId, campaignId, ...issueToken(), claimedAt: now, expiresAt: campaign.endsAt },
      include: voucherInclude,
    });
    await action.remember(voucher.id);
    return { voucher, created: true };
  });
}

export async function resolveVoucher(token: string, merchantId: string, db: Pick<Transaction, "voucher"> = prisma): Promise<Voucher> {
  const voucher = await db.voucher.findUnique({ where: { tokenHash: hash(token) }, include: voucherInclude });
  if (!voucher?.campaign.isDemo) throw voucherNotFound();
  if (voucher.campaign.merchantId !== merchantId) {
    throw new ApiError(403, "MERCHANT_MISMATCH", "Voucher ini untuk merchant lain.");
  }
  return voucher;
}

export function ensureRedeemable(voucher: Awaited<ReturnType<typeof resolveVoucher>>, now: Date) {
  if (voucher.status === "REDEEMED") throw new ApiError(409, "ALREADY_REDEEMED", "Voucher sudah digunakan.");
  if (voucher.expiresAt <= now) throw new ApiError(410, "EXPIRED", "Voucher kedaluwarsa.");
}

export async function redeemVoucher(userId: string, merchantId: string, token: string, key: string) {
  return prisma.$transaction(async (tx) => {
    const action = await prepareAction(tx, userId, "redeem", key, token);
    await lock(tx, `mq:voucher:${hash(token)}`);
    const voucher = await resolveVoucher(token, merchantId, tx);

    if (action.resourceId) {
      const redemption = await tx.redemption.findUniqueOrThrow({
        where: { id: action.resourceId }, include: redemptionInclude,
      });
      return { redemption, created: false };
    }

    const now = new Date();
    ensureRedeemable(voucher, now);
    await tx.voucher.update({ where: { id: voucher.id }, data: { status: "REDEEMED", redeemedAt: now } });
    const redemption = await tx.redemption.create({
      data: { voucherId: voucher.id, actorUserId: userId, redeemedAt: now },
      include: redemptionInclude,
    });
    await action.remember(redemption.id);
    return { redemption, created: true };
  });
}
