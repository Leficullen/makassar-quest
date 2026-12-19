import prisma, { type Prisma } from "@makassar-quest/db";
import { decryptToken } from "./tokens";

export const campaignInclude = {
  merchant: { select: { name: true, active: true, isDemo: true } },
  requirements: { select: { experienceId: true }, orderBy: { experienceId: "asc" } },
} as const;

export const voucherInclude = {
  campaign: { include: { merchant: { select: { name: true } } } },
} as const;

export async function readCampaign(id: string) {
  return prisma.campaign.findFirst({ where: { id, isDemo: true, requirements: { every: { experience: { isDemo: true } } } }, include: campaignInclude });
}

export async function readVoucher(id: string, userId: string): Promise<Voucher | null> {
  return prisma.voucher.findFirst({ where: { id, userId, campaign: { isDemo: true } }, include: voucherInclude });
}

type Campaign = NonNullable<Awaited<ReturnType<typeof readCampaign>>>;
export type Voucher = Prisma.VoucherGetPayload<{ include: typeof voucherInclude }>;
type OwnedVoucher = Pick<Voucher, "id" | "status" | "expiresAt">;
type LockedReason = "NOT_LOGGED_IN" | "VISIT_REQUIRED" | "NOT_STARTED" | "QUOTA_EXHAUSTED" | "INACTIVE";

export function campaignView(
  campaign: Campaign, signedIn: boolean, visits: ReadonlySet<string>, voucher: OwnedVoucher | undefined, now: Date,
) {
  const requiredExperienceIds = campaign.requirements.map(({ experienceId }) => experienceId);
  const missingExperienceIds = requiredExperienceIds.filter((id) => !visits.has(id));
  const lockedReasons: LockedReason[] = [];
  if (!signedIn) lockedReasons.push("NOT_LOGGED_IN");
  if (signedIn && missingExperienceIds.length) lockedReasons.push("VISIT_REQUIRED");
  if (campaign.startsAt > now) lockedReasons.push("NOT_STARTED");
  if (campaign.quotaRemaining <= 0) lockedReasons.push("QUOTA_EXHAUSTED");
  if (!campaign.active || !campaign.merchant.active || !campaign.merchant.isDemo || !requiredExperienceIds.length) {
    lockedReasons.push("INACTIVE");
  }

  const status = voucher?.status === "REDEEMED" ? "REDEEMED"
    : voucher ? (voucher.expiresAt <= now ? "EXPIRED" : "CLAIMED")
    : campaign.endsAt <= now ? "EXPIRED"
    : lockedReasons.length ? "LOCKED" : "ELIGIBLE";

  return {
    id: campaign.id, merchantId: campaign.merchantId, merchantName: campaign.merchant.name,
    title: campaign.title, discountPercent: campaign.discountPercent, minSpendIdr: campaign.minSpendIdr,
    quotaTotal: campaign.quotaTotal, quotaRemaining: campaign.quotaRemaining,
    startsAt: campaign.startsAt, endsAt: campaign.endsAt, requiredExperienceIds, status,
    lockedReasons: status === "LOCKED" ? lockedReasons : [],
    missingExperienceIds, voucherId: voucher?.id ?? null, isDemo: campaign.isDemo,
  };
}

export function voucherView(voucher: Voucher, now: Date) {
  const status = voucher.status === "REDEEMED" ? "REDEEMED" : voucher.expiresAt <= now ? "EXPIRED" : "CLAIMED";
  return {
    id: voucher.id, campaignId: voucher.campaignId, title: voucher.campaign.title,
    merchantName: voucher.campaign.merchant.name, status,
    token: status === "CLAIMED" ? decryptToken(voucher.tokenCiphertext) : null,
    claimedAt: voucher.claimedAt, expiresAt: voucher.expiresAt,
    redeemedAt: voucher.redeemedAt, isDemo: voucher.campaign.isDemo,
  };
}

export const redemptionInclude = { voucher: { select: { campaign: { select: { title: true, isDemo: true } } } } } as const;

export function redemptionView(row: {
  id: string; voucherId: string; redeemedAt: Date; voucher: { campaign: { title: string; isDemo: boolean } };
}) {
  return {
    id: row.id, voucherId: row.voucherId, title: row.voucher.campaign.title,
    redeemedAt: row.redeemedAt, status: "REDEEMED", isDemo: row.voucher.campaign.isDemo,
  };
}
