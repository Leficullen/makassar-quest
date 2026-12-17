import dotenv from "dotenv";
import { fileURLToPath } from "node:url";
import { defineConfig } from "prisma/config";

dotenv.config({
  path: fileURLToPath(new URL("../../apps/server/.env", import.meta.url)),
  quiet: true,
});

export default defineConfig({
  schema: "prisma/schema",
  migrations: { path: "prisma/migrations" },
  datasource: process.env.DATABASE_URL ? { url: process.env.DATABASE_URL } : undefined,
});
