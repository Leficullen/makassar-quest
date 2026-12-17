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
  emailAndPassword: { enabled: true },
  socialProviders: env.GOOGLE_CLIENT_ID && env.GOOGLE_CLIENT_SECRET
    ? { google: { clientId: env.GOOGLE_CLIENT_ID, clientSecret: env.GOOGLE_CLIENT_SECRET } }
    : undefined,
  account: { accountLinking: { enabled: false } },
  session: { disableSessionRefresh: true },
  advanced: { database: { generateId: () => randomUUID() } },
  logger: {
    level: "error",
    log: () => console.error("Better Auth internal error"),
  },
  onAPIError: { onError: () => console.error("Better Auth request failed") },
  plugins: [bearer({ requireSignature: true })],
});

type ActiveUser = {
  id: string;
  name: string;
  email: string;
  role: Role;
  merchantId: string | null;
  isDemo: boolean;
  active: boolean;
};

export async function getActiveSession(
  headers: Headers,
): Promise<{ session: typeof auth.$Infer.Session; user: ActiveUser } | null> {
  const session = await auth.api.getSession({ headers });
  if (!session) return null;

  const user = await prisma.user.findUnique({
    where: { id: session.user.id },
    select: { id: true, name: true, email: true, role: true, merchantId: true, isDemo: true, active: true },
  });
  return user?.active ? { session, user } : null;
}
