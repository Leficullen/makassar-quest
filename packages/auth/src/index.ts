import prisma, { type Role } from "@makassar-quest/db";
import { env } from "@makassar-quest/env/server";
import { betterAuth } from "better-auth";
import { prismaAdapter } from "better-auth/adapters/prisma";
import { bearer } from "better-auth/plugins";
import { randomUUID } from "node:crypto";

export const auth = betterAuth({
  baseURL: env.BETTER_AUTH_URL,
  secret: env.BETTER_AUTH_SECRET,
  database: prismaAdapter(prisma, { provider: "postgresql" }),
  trustedOrigins: [env.CORS_ORIGIN],
  emailAndPassword: { enabled: true, minPasswordLength: 8, maxPasswordLength: 128 },
  rateLimit: {
    enabled: true,
    customRules: {
      "/sign-in/email": { window: 60, max: 15 },
      "/sign-up/email": { window: 60, max: 10 },
      "/sign-in/social": { window: 60, max: 15 },
    },
  },
  socialProviders: env.GOOGLE_CLIENT_ID && env.GOOGLE_CLIENT_SECRET
    ? { google: { clientId: env.GOOGLE_CLIENT_ID, clientSecret: env.GOOGLE_CLIENT_SECRET } }
    : undefined,
  account: { accountLinking: { enabled: false } },
  session: { disableSessionRefresh: true },
  advanced: {
    database: { generateId: () => randomUUID() },
    ipAddress: { ipAddressHeaders: ["x-mq-client-ip"] },
  },
  logger: {
    level: "error",
    log: () => console.error("Better Auth internal error"),
  },
  onAPIError: { onError: () => console.error("Better Auth request failed") },
  plugins: [bearer({ requireSignature: true })],
});

export type ActiveUser = {
  id: string;
  name: string;
  email: string;
  role: Role;
  merchantId: string | null;
  isDemo: boolean;
  active: boolean;
};

export async function loadSession(
  headers: Headers,
): Promise<{ session: typeof auth.$Infer.Session; user: ActiveUser } | null> {
  const session = await auth.api.getSession({ headers });
  if (!session) return null;

  const user = await prisma.user.findUnique({
    where: { id: session.user.id },
    select: { id: true, name: true, email: true, role: true, merchantId: true, isDemo: true, active: true },
  });
  return user ? { session, user } : null;
}

export async function getActiveSession(
  headers: Headers,
): ReturnType<typeof loadSession> {
  const session = await loadSession(headers);
  return session?.user.active ? session : null;
}
