import prisma from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import { Router } from "express";
import { z } from "zod";
import { ApiError } from "../../http";
import { productAccess } from "../../product-access";
import { rateLimit } from "../../rate-limit";
import { claimReward, ensureRedeemable, redeemVoucher, resolveVoucher, rewardNotFound, voucherNotFound } from "./transactions";
import { campaignInclude, campaignView, readCampaign, readVoucher, redemptionInclude, redemptionView, voucherInclude, voucherView } from "./views";

const requestKey = z.string().min(8).max(128);
const tokenBody = z.strictObject({ token: z.string().trim().min(1).max(512) });
const redemptionQuery = z.strictObject({
  limit: z.string().regex(/^\d+$/).transform(Number).pipe(z.int().min(1).max(50)).optional(),
});
const limitVoucherAction = rateLimit(30);
const newestRedemptions = [{ redeemedAt: "desc" }, { id: "asc" }] as const;

const sampleOffersEnabled = env.DEMO_MODE && (env.NODE_ENV !== "production" || process.env.DEPLOYMENT_ENVIRONMENT === "staging");

function demoOnly() {
  if (!sampleOffersEnabled) throw new ApiError(404, "NOT_FOUND", "Fitur simulasi tidak tersedia.");
}

function scopedRedemptions(merchantId: string) {
  return { voucher: { campaign: { merchantId, isDemo: true } } };
}

async function rewardContext(userId: string | undefined) {
  if (!userId) return { visits: new Set<string>(), vouchers: new Map() };
  const [visits, vouchers] = await Promise.all([
    prisma.verifiedVisit.findMany({ where: { userId, isDemo: true }, select: { experienceId: true } }),
    prisma.voucher.findMany({ where: { userId }, select: { id: true, status: true, expiresAt: true, campaignId: true } }),
  ]);
  return {
    visits: new Set(visits.map(({ experienceId }) => experienceId)),
    vouchers: new Map(vouchers.map((voucher) => [voucher.campaignId, voucher])),
  };
}

export const rewardsRouter: Router = Router();

rewardsRouter.get("/rewards", productAccess("guest-or-tourist", async (_req, res, user) => {
  const [campaigns, context] = await Promise.all([
    prisma.campaign.findMany({ where: { isDemo: true, active: true, merchant: { isDemo: true, active: true }, requirements: { every: { experience: { isDemo: true } } } },
      include: campaignInclude, orderBy: [{ title: "asc" }, { id: "asc" }] }),
    rewardContext(user?.id),
  ]);
  const now = new Date();
  res.json({ items: sampleOffersEnabled ? campaigns.map((campaign) =>
    campaignView(campaign, Boolean(user), context.visits, context.vouchers.get(campaign.id), now)) : [] });
}));

rewardsRouter.get("/rewards/:id", productAccess("guest-or-tourist", async (req, res, user) => {
  demoOnly();
  const id = z.uuid().safeParse(req.params.id);
  if (!id.success) throw rewardNotFound();
  const [campaign, context] = await Promise.all([readCampaign(id.data), rewardContext(user?.id)]);
  if (!campaign) throw rewardNotFound();
  res.json(campaignView(campaign, Boolean(user), context.visits, context.vouchers.get(campaign.id), new Date()));
}));

rewardsRouter.post("/rewards/:id/claim", productAccess("TOURIST", async (req, res, user) => {
  demoOnly();
  limitVoucherAction(user.id);
  const key = requestKey.parse(req.get("Idempotency-Key"));
  const id = z.uuid().safeParse(req.params.id);
  if (!id.success) throw rewardNotFound();
  const result = await claimReward(user.id, id.data, key);
  res.status(result.created ? 201 : 200).json(voucherView(result.voucher, new Date()));
}));

rewardsRouter.get("/vouchers", productAccess("TOURIST", async (_req, res, user) => {
  const rows = sampleOffersEnabled ? await prisma.voucher.findMany({
    where: { userId: user.id, campaign: { isDemo: true } }, include: voucherInclude,
    orderBy: [{ claimedAt: "desc" }, { id: "asc" }],
  }) : [];
  const now = new Date();
  res.json({ items: rows.map((row) => voucherView(row, now)) });
}));

rewardsRouter.get("/vouchers/:id", productAccess("TOURIST", async (req, res, user) => {
  demoOnly();
  const id = z.uuid().safeParse(req.params.id);
  if (!id.success) throw voucherNotFound();
  const voucher = await readVoucher(id.data, user.id);
  if (!voucher) throw voucherNotFound();
  res.json(voucherView(voucher, new Date()));
}));

rewardsRouter.get("/merchant/summary", productAccess("DEMO_MERCHANT", async (_req, res, user) => {
  demoOnly();
  const merchantId = user.merchantId!;
  const scope = scopedRedemptions(merchantId);
  const eightHours = 8 * 60 * 60 * 1000;
  const shifted = new Date(Date.now() + eightHours);
  shifted.setUTCHours(0, 0, 0, 0);
  const startOfToday = new Date(shifted.getTime() - eightHours);
  const [merchant, todayRedeemedCount, recent] = await Promise.all([
    prisma.merchant.findUniqueOrThrow({ where: { id: merchantId }, select: { name: true } }),
    prisma.redemption.count({ where: { ...scope, redeemedAt: { gte: startOfToday } } }),
    prisma.redemption.findMany({ where: scope, include: redemptionInclude, orderBy: [...newestRedemptions], take: 5 }),
  ]);
  res.json({ merchantName: merchant.name, todayRedeemedCount, recentRedemptions: recent.map(redemptionView), isDemo: true });
}));

rewardsRouter.get("/merchant/redemptions", productAccess("DEMO_MERCHANT", async (req, res, user) => {
  demoOnly();
  const { limit } = redemptionQuery.parse(req.query);
  const recent = await prisma.redemption.findMany({
    where: scopedRedemptions(user.merchantId!), include: redemptionInclude,
    orderBy: [...newestRedemptions], take: limit ?? 30,
  });
  res.json({ items: recent.map(redemptionView) });
}));

rewardsRouter.post("/merchant/vouchers/validate", productAccess("DEMO_MERCHANT", async (req, res, user) => {
  demoOnly();
  limitVoucherAction(user.id);
  const { token } = tokenBody.parse(req.body);
  const voucher = await resolveVoucher(token, user.merchantId!);
  ensureRedeemable(voucher, new Date());
  res.json({
    voucherId: voucher.id, title: voucher.campaign.title, status: "CLAIMED",
    merchantName: voucher.campaign.merchant.name, expiresAt: voucher.expiresAt, isDemo: true,
  });
}));

rewardsRouter.post("/merchant/vouchers/redeem", productAccess("DEMO_MERCHANT", async (req, res, user) => {
  demoOnly();
  limitVoucherAction(user.id);
  const { token } = tokenBody.parse(req.body);
  const key = requestKey.parse(req.get("Idempotency-Key"));
  const result = await redeemVoucher(user.id, user.merchantId!, token, key);
  res.status(result.created ? 201 : 200).json(redemptionView(result.redemption));
}));
