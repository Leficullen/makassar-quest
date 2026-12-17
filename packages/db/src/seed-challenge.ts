import { createHmac } from "node:crypto";

export function demoChallengeCode(secret: string, databasePath: string, alias: string): string {
  return createHmac("sha256", secret).update(`${databasePath}:${alias}`).digest("base64url").slice(0, 22);
}
