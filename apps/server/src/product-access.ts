import { loadSession, type ActiveUser } from "@makassar-quest/auth";
import prisma from "@makassar-quest/db";
import type { Request, RequestHandler, Response } from "express";
import { ApiError } from "./http";

export function bearerHeaders(req: Request): Headers | null {
  const value = req.get("authorization");
  if (!value || !/^Bearer [^\s,]+$/i.test(value)) return null;
  return new Headers({ authorization: value });
}

type Access = "guest-or-tourist" | "TOURIST" | "DEMO_MERCHANT";

export function productAccess(
  access: "guest-or-tourist", handler: (req: Request, res: Response, user: ActiveUser | null) => Promise<void>,
): RequestHandler;
export function productAccess(
  access: Exclude<Access, "guest-or-tourist">, handler: (req: Request, res: Response, user: ActiveUser) => Promise<void>,
): RequestHandler;
export function productAccess(
  access: Access,
  handler: ((req: Request, res: Response, user: ActiveUser | null) => Promise<void>) |
           ((req: Request, res: Response, user: ActiveUser) => Promise<void>),
): RequestHandler {
  return async (req, res) => {
    res.set("Cache-Control", "no-store");
    const given = req.get("authorization") !== undefined;
    const headers = bearerHeaders(req);
    const session = headers ? await loadSession(headers) : null;
    if (access === "guest-or-tourist" && !given) {
      await (handler as (req: Request, res: Response, user: null) => Promise<void>)(req, res, null);
      return;
    }
    if (!session) {
      throw given ? new ApiError(401, "SESSION_EXPIRED", "Sesi berakhir. Silakan masuk lagi.")
        : new ApiError(401, "AUTH_REQUIRED", "Silakan masuk terlebih dahulu.");
    }
    const { user } = session;
    const role = access === "guest-or-tourist" ? "TOURIST" : access;
    if (!user.active || user.role !== role) throw new ApiError(403, "FORBIDDEN", "Akses ditolak.");
    if (role === "DEMO_MERCHANT") {
      const merchant = user.merchantId ? await prisma.merchant.findFirst({
        where: { id: user.merchantId, active: true, isDemo: true },
        select: { id: true },
      }) : null;
      if (!merchant || !user.isDemo) throw new ApiError(403, "FORBIDDEN", "Merchant tidak aktif.");
    }
    await handler(req, res, user);
  };
}
