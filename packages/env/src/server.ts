import "dotenv/config";
import { createEnv } from "@t3-oss/env-core";
import { z } from "zod";

export const env = createEnv({
  server: {
    DATABASE_URL: z.url({ protocol: /^postgres(ql)?$/ }),
    BETTER_AUTH_SECRET: z.string().min(32),
    BETTER_AUTH_URL: z.url({ protocol: /^https?$/ }),
    CORS_ORIGIN: z.string().transform((value, ctx) => {
      const origins = value.split(",").map((origin) => origin.trim());
      for (const origin of origins) {
        try {
          const parsed = new URL(origin);
          if (!["http:", "https:"].includes(parsed.protocol) || parsed.origin !== origin) {
            throw new Error("Invalid origin");
          }
        } catch {
          ctx.addIssue({ code: "custom", message: "CORS_ORIGIN must contain comma-separated HTTP(S) origins without paths or trailing slashes." });
          return z.NEVER;
        }
      }
      return origins;
    }),
    HOST: z.string().default("127.0.0.1"),
    PORT: z.coerce.number().int().min(1).max(65_535).default(3000),
    NODE_ENV: z.enum(["development", "production", "test"]).default("development"),
    DEMO_MODE: z.enum(["true", "false"]).default("false").transform((value) => value === "true"),
    GOOGLE_CLIENT_ID: z.string().optional(),
    GOOGLE_CLIENT_SECRET: z.string().optional(),
  },
  runtimeEnv: process.env,
  emptyStringAsUndefined: true,
});

if (Boolean(env.GOOGLE_CLIENT_ID) !== Boolean(env.GOOGLE_CLIENT_SECRET)) {
  throw new Error("Set both GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET to enable Google sign-in.");
}
