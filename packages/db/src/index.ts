import { env } from "@makassar-quest/env/server";
import { createDatabase } from "./client";

export type { Role } from "../prisma/generated/enums";
export type { Prisma } from "../prisma/generated/client";


export default createDatabase(env.DATABASE_URL);
