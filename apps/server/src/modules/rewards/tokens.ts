import { createCipheriv, createDecipheriv, createHash, hkdfSync, randomBytes } from "node:crypto";
import { env } from "@makassar-quest/env/server";

const key = Buffer.from(hkdfSync("sha256", env.BETTER_AUTH_SECRET, "", "makassar-quest/voucher/v1", 32));

export function hash(value: string) {
  return createHash("sha256").update(value).digest("hex");
}

export function issueToken() {
  const token = randomBytes(32).toString("base64url");
  const nonce = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", key, nonce);
  const ciphertext = Buffer.concat([cipher.update(token, "utf8"), cipher.final()]);
  return {
    tokenHash: hash(token),
    tokenCiphertext: Buffer.concat([nonce, cipher.getAuthTag(), ciphertext]).toString("base64url"),
  };
}

export function decryptToken(value: string) {
  const bytes = Buffer.from(value, "base64url");
  const decipher = createDecipheriv("aes-256-gcm", key, bytes.subarray(0, 12));
  decipher.setAuthTag(bytes.subarray(12, 28));
  return Buffer.concat([decipher.update(bytes.subarray(28)), decipher.final()]).toString("utf8");
}
